import Foundation
import SwiftData

/// The byte size of each image clip, for the "N KB" label on image cards.
///
/// Reading `rawData.count` for the label loaded the whole image into the main
/// context, where it stayed until the app quit. New clips record their size
/// when they are copied; older ones are read once on a background context.
/// The sizes are kept in a file next to the store rather than in the model,
/// so the store keeps the schema that every release can open.
@MainActor
@Observable
final class ImageByteCounts {
    static let shared = ImageByteCounts()

    private var counts: [UUID: Int] = [:]
    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private var fileURL: URL?
    /// Clips already measured or being measured in this session.
    @ObservationIgnored private var requested: Set<UUID> = []
    @ObservationIgnored private var pending: [UUID] = []
    @ObservationIgnored private var isMeasuring = false
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    /// Loads the saved sizes and drops those of clips that are gone.
    func start(container: ModelContainer) {
        self.container = container
        guard let storeURL = container.configurations.first?.url, storeURL.path != "/dev/null" else { return }
        let fileURL = storeURL.deletingLastPathComponent().appendingPathComponent("ImageSizes.plist")
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let saved = try? PropertyListDecoder().decode([String: Int].self, from: data) {
            for (key, value) in saved {
                if let id = UUID(uuidString: key) { counts[id] = value }
            }
        }
        removeDeletedClips()
    }

    /// The image's size in bytes, or nil until it has been read.
    func byteCount(of item: ClipboardItem) -> Int? {
        if let count = counts[item.id] { return count }
        if requested.insert(item.id).inserted {
            pending.append(item.id)
            if pending.count == 1 {
                // Cards ask while they render; measure them together afterwards.
                Task { measurePending() }
            }
        }
        return nil
    }

    func record(_ byteCount: Int, for id: UUID) {
        requested.insert(id)
        counts[id] = byteCount
        scheduleSave()
    }

    /// One batch at a time, so a single image is read at once.
    private func measurePending() {
        guard !isMeasuring, let container, !pending.isEmpty else { return }
        let ids = pending
        pending = []
        isMeasuring = true
        Task {
            let measured = await Task.detached(priority: .utility) {
                Self.byteCounts(of: ids, in: container)
            }.value
            isMeasuring = false
            if !measured.isEmpty {
                counts.merge(measured) { _, new in new }
                scheduleSave()
            }
            measurePending()
        }
    }

    private func removeDeletedClips() {
        guard let container, !counts.isEmpty else { return }
        let saved = Set(counts.keys)
        Task {
            guard let remaining = await Task.detached(priority: .background, operation: {
                Self.imageClipIDs(in: container)
            }).value else { return }
            let deleted = saved.subtracting(remaining)
            guard !deleted.isEmpty else { return }
            for id in deleted {
                counts[id] = nil
            }
            scheduleSave()
        }
    }

    private func scheduleSave() {
        guard fileURL != nil else { return }
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let fileURL else { return }
            let saved = counts.reduce(into: [String: Int]()) { $0[$1.key.uuidString] = $1.value }
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .binary
            if let data = try? encoder.encode(saved) {
                try? data.write(to: fileURL, options: .atomic)
            }
        }
    }

    /// Each clip is read in a context of its own, so its image is released
    /// before the next one is read.
    private nonisolated static func byteCounts(of ids: [UUID], in container: ModelContainer) -> [UUID: Int] {
        var result: [UUID: Int] = [:]
        for id in ids {
            autoreleasepool {
                let context = ModelContext(container)
                var descriptor = FetchDescriptor<ClipboardItem>(predicate: #Predicate { $0.id == id })
                descriptor.fetchLimit = 1
                if let item = try? context.fetch(descriptor).first {
                    result[id] = item.rawData.count
                }
            }
        }
        return result
    }

    private nonisolated static func imageClipIDs(in container: ModelContainer) -> Set<UUID>? {
        let context = ModelContext(container)
        let image = ContentType.image.rawValue
        var descriptor = FetchDescriptor<ClipboardItem>(predicate: #Predicate { $0.contentTypeRaw == image })
        descriptor.propertiesToFetch = [\.id]
        guard let items = try? context.fetch(descriptor) else { return nil }
        return Set(items.map(\.id))
    }
}
