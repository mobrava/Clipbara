import AppKit
import CryptoKit
import ImageIO
import LinkPresentation
import SwiftData
import UniformTypeIdentifiers

/// Title, image and site icon of a link, as stored in the disk cache.
struct LinkPreview: Codable, Sendable, Equatable {
    var title: String?
    var imageData: Data?
    var iconData: Data?

    var hasContent: Bool {
        !(title ?? "").isEmpty || imageData != nil
    }
}

/// Loads link previews with LinkPresentation and keeps them in memory and in
/// the app's Caches folder, so a link is fetched once, not every time the
/// panel opens. Fetching starts only when a link card is shown and the
/// setting is on.
@MainActor
final class LinkPreviewStore {
    static let shared = LinkPreviewStore(directory: defaultDirectory, fetch: { await fetch($0) })

    /// A preview ready to draw.
    final class Entry {
        let title: String?
        let image: NSImage?
        let icon: NSImage?

        init(_ preview: LinkPreview) {
            let title = preview.title?.trimmingCharacters(in: .whitespacesAndNewlines)
            self.title = (title?.isEmpty ?? true) ? nil : title
            self.image = preview.imageData.flatMap(NSImage.init(data:))
            self.icon = preview.iconData.flatMap(NSImage.init(data:))
        }

        var hasContent: Bool { title != nil || image != nil }
    }

    private let memory: NSCache<NSString, Entry> = {
        let cache = NSCache<NSString, Entry>()
        cache.countLimit = 120
        return cache
    }()
    /// Links that gave nothing this session. Tried again after a relaunch.
    private var misses: Set<String> = []
    private var inFlight: [String: Task<LinkPreview?, Never>] = [:]
    /// Goes up when everything is forgotten, so a load that was running then
    /// isn't taken for a link without a preview.
    private var generation = 0

    private let directory: URL?
    private let fetch: @MainActor (URL) async -> LinkPreview?
    private var saveObserver: NSObjectProtocol?
    private var pendingSweep: Task<Void, Never>?

    init(directory: URL?, fetch: @escaping @MainActor (URL) async -> LinkPreview?) {
        self.directory = directory
        self.fetch = fetch
    }

    func cachedEntry(for url: URL) -> Entry? {
        memory.object(forKey: Self.key(for: url) as NSString)
    }

    func entry(for url: URL) async -> Entry? {
        let key = Self.key(for: url)
        if let hit = memory.object(forKey: key as NSString) { return hit }
        if misses.contains(key) { return nil }

        let task: Task<LinkPreview?, Never>
        if let running = inFlight[key] {
            task = running
        } else {
            task = Task { await load(url, key: key) }
            inFlight[key] = task
        }
        let startedIn = generation
        let preview = await task.value
        guard startedIn == generation else {
            // Forgotten while loading. Load again if this card still wants it.
            guard LinkPreviewPolicy.isEnabled, !Task.isCancelled else { return nil }
            return await entry(for: url)
        }
        inFlight[key] = nil

        guard let preview, preview.hasContent else {
            misses.insert(key)
            return nil
        }
        let entry = Entry(preview)
        memory.setObject(entry, forKey: key as NSString)
        return entry
    }

    /// Forgets every preview, on disk too. Called when the setting is turned
    /// off and when history is cleared.
    func removeAll() {
        generation += 1
        memory.removeAllObjects()
        misses.removeAll()
        for task in inFlight.values { task.cancel() }
        inFlight.removeAll()
        if let directory {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    // MARK: - Deleted clips

    /// Removes the preview of a link once no clip has it any more. Watching
    /// saves covers every way a clip goes: deleting it, the history limits,
    /// and a deletion synced from another device.
    func start(container: ModelContainer) {
        guard saveObserver == nil else { return }
        saveObserver = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let deleted = note.userInfo?[ModelContext.NotificationKey.deletedIdentifiers.rawValue] as? [PersistentIdentifier] ?? []
            guard deleted.contains(where: { $0.entityName == "ClipboardItem" }) else { return }
            MainActor.assumeIsolated {
                self?.scheduleSweep(container: container)
            }
        }
        // Previews left behind by 1.5.8, or by quitting before a sweep.
        scheduleSweep(container: container)
    }

    /// Waits a moment, so deleting several clips in a row sweeps once.
    private func scheduleSweep(container: ModelContainer) {
        pendingSweep?.cancel()
        pendingSweep = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await self?.removeUnused(container: container)
        }
    }

    /// Deletes cached previews whose link is in no clip.
    func removeUnused(container: ModelContainer) async {
        guard let directory else { return }
        let removed = await Task.detached(priority: .utility) {
            Self.deleteUnusedFiles(in: directory, container: container)
        }.value
        for key in removed {
            memory.removeObject(forKey: key as NSString)
        }
    }

    private nonisolated static func deleteUnusedFiles(in directory: URL, container: ModelContainer) -> [String] {
        // List the files before the clips: a link copied in between is then
        // never mistaken for an unused one.
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        guard !files.isEmpty else { return [] }

        let linkType = ContentType.url.rawValue
        var descriptor = FetchDescriptor<ClipboardItem>(predicate: #Predicate { $0.contentTypeRaw == linkType })
        descriptor.propertiesToFetch = [\.textContent]
        // A failed fetch says nothing about what is in use, so delete nothing.
        guard let links = try? ModelContext(container).fetch(descriptor) else { return [] }
        let used = Set(links.compactMap { url(from: $0.textContent).map(key(for:)) })

        return files.compactMap { file in
            let key = file.deletingPathExtension().lastPathComponent
            guard !used.contains(key) else { return nil }
            try? FileManager.default.removeItem(at: file)
            return key
        }
    }

    /// The link a clip's text stands for.
    nonisolated static func url(from text: String?) -> URL? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return nil }
        return URL(string: text)
    }

    // MARK: - Loading

    private func load(_ url: URL, key: String) async -> LinkPreview? {
        if let stored = await Self.readDisk(key, in: directory) { return stored }
        guard LinkPreviewPolicy.isEnabled, LinkPreviewPolicy.shouldFetch(url) else { return nil }
        guard let preview = await fetch(url), !Task.isCancelled else { return nil }
        if preview.hasContent, LinkPreviewPolicy.isEnabled {
            await Self.writeDisk(preview, key: key, in: directory)
        }
        return preview
    }

    /// `LPLinkMetadata` is not `Sendable`; it is created on a LinkPresentation
    /// queue and only read on the main actor after this hand-off.
    private struct MetadataBox: @unchecked Sendable {
        let metadata: LPLinkMetadata
    }

    private static func fetch(_ url: URL) async -> LinkPreview? {
        async let postTitle = fetchPostTitle(url)
        let box: MetadataBox? = await withCheckedContinuation { continuation in
            let provider = LPMetadataProvider()
            provider.timeout = 12
            // @Sendable: LinkPresentation calls back on its own queue, not the main actor.
            provider.startFetchingMetadata(for: url) { @Sendable metadata, _ in
                continuation.resume(returning: metadata.map(MetadataBox.init))
            }
        }
        let metadata = box?.metadata
        let imageData = await loadImageData(metadata?.imageProvider)
        let iconData = await loadImageData(metadata?.iconProvider)

        async let image = shrink(imageData, maxPixelSize: 480)
        async let icon = shrink(iconData, maxPixelSize: 64)
        let title = await postTitle ?? metadata?.title
        guard metadata != nil || title != nil else { return nil }
        return LinkPreview(title: title, imageData: await image, iconData: await icon)
    }

    private nonisolated static let session = URLSession(configuration: .ephemeral)

    /// The text of an X post, from X's oEmbed endpoint. Nil for other links.
    private nonisolated static func fetchPostTitle(_ url: URL) async -> String? {
        guard XPostEmbed.isPost(url), let endpoint = XPostEmbed.endpoint(for: url) else { return nil }
        let request = URLRequest(url: endpoint, timeoutInterval: 10)
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return XPostEmbed.title(from: data)
    }

    private static func loadImageData(_ provider: NSItemProvider?) async -> Data? {
        guard let provider else { return nil }
        let type = provider.registeredTypeIdentifiers.first { identifier in
            UTType(identifier)?.conforms(to: .image) == true
        } ?? UTType.image.identifier
        return await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(forTypeIdentifier: type) { @Sendable data, _ in
                continuation.resume(returning: data)
            }
        }
    }

    /// Re-encodes to a small JPEG, or PNG when the image has transparency,
    /// so a cached preview stays in the tens of kilobytes.
    private nonisolated static func shrink(_ data: Data?, maxPixelSize: Int) async -> Data? {
        guard let data, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }

        let opaque: Bool = switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: true
        default: false
        }
        let type = opaque ? UTType.jpeg : UTType.png
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil) else { return nil }
        let properties: [CFString: Any] = opaque ? [kCGImageDestinationLossyCompressionQuality: 0.82] : [:]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    // MARK: - Disk

    /// `~/Library/Caches/<bundle id>/LinkPreviews`, inside the container for
    /// sandboxed builds.
    private nonisolated static var defaultDirectory: URL? {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let bundleID = Bundle.main.bundleIdentifier ?? "com.minsang.PasteClip"
        return caches
            .appendingPathComponent(bundleID, isDirectory: true)
            .appendingPathComponent("LinkPreviews", isDirectory: true)
    }

    private nonisolated static func key(for url: URL) -> String {
        SHA256.hash(data: Data(url.absoluteString.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    private nonisolated static func readDisk(_ key: String, in directory: URL?) async -> LinkPreview? {
        guard let file = directory?.appendingPathComponent(key + ".plist"),
              let data = try? Data(contentsOf: file) else { return nil }
        return try? PropertyListDecoder().decode(LinkPreview.self, from: data)
    }

    private nonisolated static func writeDisk(_ preview: LinkPreview, key: String, in directory: URL?) async {
        guard let directory else { return }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        guard let data = try? encoder.encode(preview) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: directory.appendingPathComponent(key + ".plist"), options: .atomic)
    }
}
