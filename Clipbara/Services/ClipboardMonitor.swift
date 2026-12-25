import AppKit
import SwiftData
import CryptoKit
import ImageIO
import UniformTypeIdentifiers

@MainActor
@Observable
final class ClipboardMonitor {
    private var timer: Timer?
    private var lastChangeCount: Int = 0
    private let classifier = ContentTypeClassifier()
    private var modelContext: ModelContext?
    private var excludedBundleIds: Set<String> = []
    private var shouldSkipNextChange: Bool = false
    private var isPreparingImage = false

    var isMonitoring: Bool = false
    /// Called with every copy Clipbara records, including one that matched a
    /// clip copied moments earlier. The Clip Queue collects from here.
    @ObservationIgnored var onCapture: ((ClipboardItem, Int) -> Void)?
    var historyLimit: Int {
        get { UserDefaults.standard.object(forKey: "historyLimit") as? Int ?? 500 }
        set { UserDefaults.standard.set(newValue, forKey: "historyLimit") }
    }

    func start(modelContext: ModelContext) {
        self.modelContext = modelContext
        lastChangeCount = NSPasteboard.general.changeCount
        loadExcludedApps()
        HistoryRetention.deleteExpired(in: modelContext)
        isMonitoring = true

        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.poll()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        isMonitoring = false
    }

    func toggle() {
        if isMonitoring { stop() } else if let ctx = modelContext { start(modelContext: ctx) }
    }

    #if !APPSTORE
    /// Read the first copy promptly, before the next manual ⌘C. Use the
    /// normal classifier, exclusions and deduplication, not a second queue writer.
    func collectSelection(from app: NSRunningApplication) {
        guard isMonitoring, !excludedBundleIds.contains(app.bundleIdentifier ?? "") else { return }
        // Finish processing any previous write before issuing a new copy.
        poll()
        let count = NSPasteboard.general.changeCount
        guard DirectPaste.copySelection(from: app) else { return }
        Task { [weak self] in
            for _ in 0..<25 {
                try? await Task.sleep(for: .milliseconds(20))
                guard let self, self.isMonitoring, self.lastChangeCount <= count else { return }
                if NSPasteboard.general.changeCount != count && !self.isPreparingImage {
                    self.poll()
                    return
                }
            }
        }
    }
    #endif

    // A subsequent external copy may arrive before the next 500 ms poll.
    // Ignore just the queue's own write, not the next observed change.
    func didWriteQueueItem() {
        lastChangeCount = NSPasteboard.general.changeCount
        shouldSkipNextChange = false
    }

    private func poll() {
        // An image copy is still being prepared off the main thread. Later
        // changes wait for the next poll, so clips are stored in copy order.
        guard !isPreparingImage else { return }

        let pasteboard = NSPasteboard.general
        let currentCount = pasteboard.changeCount

        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        if shouldSkipNextChange {
            shouldSkipNextChange = false
            return
        }

        // Check excluded apps
        if let frontApp = NSWorkspace.shared.frontmostApplication,
           let bundleId = frontApp.bundleIdentifier,
           excludedBundleIds.contains(bundleId) {
            return
        }

        guard let content = classifier.classify(pasteboard) else { return }

        let sourceApp = NSWorkspace.shared.frontmostApplication
        let sourceAppName = sourceApp?.localizedName
        let sourceAppBundleId = sourceApp?.bundleIdentifier

        guard content.contentType == .image else {
            store(content, hash: Self.hash(of: content.rawData), thumbnail: nil,
                  sourceAppName: sourceAppName, sourceAppBundleId: sourceAppBundleId, change: currentCount)
            return
        }

        // Hashing a large image and scaling it down blocked the main thread for
        // tens of milliseconds.
        isPreparingImage = true
        Task {
            let prepared = await Task.detached(priority: .userInitiated) {
                (hash: Self.hash(of: content.rawData), thumbnail: Self.generateThumbnail(from: content.rawData))
            }.value
            isPreparingImage = false
            store(content, hash: prepared.hash, thumbnail: prepared.thumbnail,
                  sourceAppName: sourceAppName, sourceAppBundleId: sourceAppBundleId, change: currentCount)
        }
    }

    private func store(
        _ content: ContentTypeClassifier.ClassifiedContent,
        hash: String,
        thumbnail: Data?,
        sourceAppName: String?,
        sourceAppBundleId: String?,
        change: Int
    ) {
        // Duplicate check within last 10 seconds
        if let recent = recentDuplicate(hash: hash) {
            onCapture?(recent, change)
            return
        }

        let item = ClipboardItem(
            contentType: content.contentType,
            rawData: content.rawData,
            textContent: content.textContent,
            thumbnailData: thumbnail,
            sourceAppName: sourceAppName,
            sourceAppBundleId: sourceAppBundleId,
            contentHash: hash
        )

        modelContext?.insert(item)
        try? modelContext?.save()
        if content.contentType == .image {
            ImageByteCounts.shared.record(content.rawData.count, for: item.id)
        }
        cleanupOldItems()
        if let modelContext {
            HistoryRetention.deleteExpired(in: modelContext)
        }
        onCapture?(item, change)
    }

    private nonisolated static func hash(of data: Data) -> String {
        SHA256.hash(data: data)
            .compactMap { String(format: "%02x", $0) }
            .joined()
    }

    /// 히스토리 제한 초과 시 오래된 아이템 삭제 (isPinned 아이템 보존)
    private func cleanupOldItems() {
        guard let modelContext, historyLimit > 0 else { return }

        let countDescriptor = FetchDescriptor<ClipboardItem>(
            predicate: #Predicate { !$0.isPinned }
        )
        let unpinnedCount = (try? modelContext.fetchCount(countDescriptor)) ?? 0

        guard unpinnedCount > historyLimit else { return }

        let deleteCount = unpinnedCount - historyLimit
        var fetchDescriptor = FetchDescriptor<ClipboardItem>(
            predicate: #Predicate { !$0.isPinned },
            sortBy: [SortDescriptor(\.copiedAt, order: .forward)]
        )
        fetchDescriptor.fetchLimit = deleteCount

        guard let itemsToDelete = try? modelContext.fetch(fetchDescriptor) else { return }

        for item in itemsToDelete {
            // 연관 PinboardEntry 제거
            let itemId = item.id
            let entryDescriptor = FetchDescriptor<PinboardEntry>(
                predicate: #Predicate { $0.clipboardItem?.id == itemId }
            )
            if let entries = try? modelContext.fetch(entryDescriptor) {
                for entry in entries {
                    modelContext.delete(entry)
                }
            }
            modelContext.delete(item)
        }
        try? modelContext.save()
    }

    private func recentDuplicate(hash: String) -> ClipboardItem? {
        guard let modelContext else { return nil }
        let tenSecondsAgo = Date().addingTimeInterval(-10)
        let predicate = #Predicate<ClipboardItem> { item in
            item.contentHash == hash && item.copiedAt > tenSecondsAgo
        }
        var descriptor = FetchDescriptor<ClipboardItem>(predicate: predicate)
        descriptor.fetchLimit = 1
        return try? modelContext.fetch(descriptor).first
    }

    /// Scales the image while decoding it, so the full-size bitmap is never
    /// built. The old code drew the image at 320 points on its long side,
    /// 640 pixels on a Retina display; new thumbnails keep that size.
    private nonisolated static func generateThumbnail(from data: Data) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 640,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, thumbnail, nil)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }

    func skipNextChange() {
        shouldSkipNextChange = true
    }

    func loadExcludedApps() {
        guard let modelContext else { return }
        let descriptor = FetchDescriptor<ExcludedApp>()
        let apps = (try? modelContext.fetch(descriptor)) ?? []
        excludedBundleIds = Set(apps.map(\.bundleId))
    }
}
