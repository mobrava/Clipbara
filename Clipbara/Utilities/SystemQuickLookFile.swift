import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Keeps a temporary clipboard snapshot alive while Quick Look uses it.
final class SystemQuickLookFile {
    let url: URL
    private let temporaryDirectory: URL?

    init(item: ClipboardItem) throws {
        if item.contentType == .fileURL {
            guard let value = String(data: item.rawData, encoding: .utf8),
                  let url = URL(string: value), url.isFileURL,
                  FileManager.default.isReadableFile(atPath: url.path) else {
                throw CocoaError(.fileReadNoSuchFile)
            }
            self.url = url
            temporaryDirectory = nil
            return
        }

        let data: Data
        let fileExtension: String
        switch item.contentType {
        case .image:
            data = item.rawData
            guard let image = CGImageSourceCreateWithData(data as CFData, nil),
                  let identifier = CGImageSourceGetType(image),
                  let extensionForType = UTType(identifier as String)?.preferredFilenameExtension else {
                throw CocoaError(.fileReadCorruptFile)
            }
            fileExtension = extensionForType
        case .richText:
            data = item.rawData
            fileExtension = "rtf"
        case .html:
            data = item.rawData
            fileExtension = "html"
        default:
            data = item.textContent.map { Data($0.utf8) } ?? item.rawData
            fileExtension = "txt"
        }

        let fileManager = FileManager.default
        let directory = fileManager.temporaryDirectory
            .appendingPathComponent("Clipbara-QuickLook-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: false,
                                        attributes: [.posixPermissions: 0o700])
        let file = directory.appendingPathComponent("Clipboard").appendingPathExtension(fileExtension)
        do {
            try data.write(to: file, options: .atomic)
        } catch {
            try? fileManager.removeItem(at: directory)
            throw error
        }
        url = file
        temporaryDirectory = directory
    }

    deinit {
        if let temporaryDirectory {
            try? FileManager.default.removeItem(at: temporaryDirectory)
        }
    }
}
