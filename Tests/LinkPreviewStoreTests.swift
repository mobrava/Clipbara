import SwiftData
import XCTest

@MainActor
final class LinkPreviewStoreTests: XCTestCase {
    private var directory: URL!
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private let link = URL(string: "https://example.com/a")!
    private let other = URL(string: "https://example.com/b")!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        container = try ModelContainer(
            for: ClipboardItem.self, Pinboard.self, PinboardEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        UserDefaults.standard.set(true, forKey: LinkPreviewPolicy.enabledDefaultsKey)
    }

    override func tearDown() async throws {
        UserDefaults.standard.removeObject(forKey: LinkPreviewPolicy.enabledDefaultsKey)
        try? FileManager.default.removeItem(at: directory)
    }

    private var cachedFileCount: Int {
        ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []).count
    }

    @discardableResult
    private func clip(_ text: String) -> ClipboardItem {
        let item = ClipboardItem(contentType: .url, rawData: Data(text.utf8), textContent: text, contentHash: text)
        context.insert(item)
        try? context.save()
        return item
    }

    /// Holds every fetch until the test lets it finish.
    @MainActor
    private final class Gate {
        var fetches = 0
        private var waiting: [CheckedContinuation<Void, Never>] = []

        func wait() async {
            fetches += 1
            await withCheckedContinuation { waiting.append($0) }
        }

        func open() {
            waiting.forEach { $0.resume() }
            waiting.removeAll()
        }
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<500 where !condition() {
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertTrue(condition())
    }

    func testTurningOffWhileLoadingDoesNotGiveUpOnTheLink() async {
        let gate = Gate()
        let store = LinkPreviewStore(directory: directory) { _ in
            await gate.wait()
            return LinkPreview(title: "Page")
        }
        let url = link
        let first = Task { await store.entry(for: url)?.title }
        await waitUntil { gate.fetches == 1 }

        // What the setting does when it is turned off. The card's task goes too.
        UserDefaults.standard.set(false, forKey: LinkPreviewPolicy.enabledDefaultsKey)
        store.removeAll()
        first.cancel()
        gate.open()
        let cancelled = await first.value
        XCTAssertNil(cancelled)
        XCTAssertEqual(cachedFileCount, 0)

        UserDefaults.standard.set(true, forKey: LinkPreviewPolicy.enabledDefaultsKey)
        let second = Task { await store.entry(for: url)?.title }
        await waitUntil { gate.fetches == 2 }
        gate.open()
        let loaded = await second.value
        XCTAssertEqual(loaded, "Page")
    }

    func testClearingHistoryWhileLoadingLoadsAgainForACardStillShown() async {
        let gate = Gate()
        let store = LinkPreviewStore(directory: directory) { _ in
            await gate.wait()
            return LinkPreview(title: "Page")
        }
        let url = link
        let card = Task { await store.entry(for: url)?.title }
        await waitUntil { gate.fetches == 1 }
        store.removeAll()
        gate.open()
        await waitUntil { gate.fetches == 2 }
        gate.open()
        let loaded = await card.value
        XCTAssertEqual(loaded, "Page")
    }

    func testALinkWithoutAPreviewIsNotTriedAgain() async {
        var fetches = 0
        let store = LinkPreviewStore(directory: directory) { _ in
            fetches += 1
            return nil
        }
        _ = await store.entry(for: link)
        _ = await store.entry(for: link)
        XCTAssertEqual(fetches, 1)
    }

    func testRemovesOnlyPreviewsNoClipUses() async {
        let store = LinkPreviewStore(directory: directory) { LinkPreview(title: $0.path) }
        let first = clip(link.absoluteString)
        let twin = clip(" \(link.absoluteString)\n")
        let kept = clip(other.absoluteString)
        _ = await store.entry(for: link)
        _ = await store.entry(for: other)
        XCTAssertEqual(cachedFileCount, 2)

        context.delete(first)
        try? context.save()
        await store.removeUnused(container: container)
        XCTAssertEqual(cachedFileCount, 2, "another clip still has the link")

        context.delete(twin)
        try? context.save()
        await store.removeUnused(container: container)
        XCTAssertEqual(cachedFileCount, 1)
        XCTAssertNil(store.cachedEntry(for: link))
        XCTAssertNotNil(store.cachedEntry(for: other))
        XCTAssertEqual(kept.textContent, other.absoluteString)
    }

    func testDeletingAClipSweepsByItself() async {
        let store = LinkPreviewStore(directory: directory) { LinkPreview(title: $0.path) }
        store.start(container: container)
        let item = clip(link.absoluteString)
        _ = await store.entry(for: link)
        XCTAssertEqual(cachedFileCount, 1)
        try? await Task.sleep(for: .seconds(2.5))
        XCTAssertEqual(cachedFileCount, 1, "the sweep at launch keeps a link in use")

        ClipUndoStack().deleteClip(item, in: context)
        await waitUntil { cachedFileCount == 0 }
    }
}
