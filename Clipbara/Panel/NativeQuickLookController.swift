import AppKit
import Quartz

/// Provides a real file URL to the system Quick Look panel for each clip.
@MainActor
final class NativeQuickLookController: NSObject, @preconcurrency QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    private let url: URL
    private let temporaryDirectory: URL?
    var onClose: (() -> Void)?
    var windowNumber: Int? { QLPreviewPanel.shared()?.windowNumber }

    init(item: ClipboardItem) throws {
        if item.contentType == .fileURL,
           let string = String(data: item.rawData, encoding: .utf8),
           let fileURL = URL(string: string), fileURL.isFileURL,
           FileManager.default.fileExists(atPath: fileURL.path) {
            url = fileURL
            temporaryDirectory = nil
        } else {
            if item.contentType == .fileURL { throw CocoaError(.fileNoSuchFile) }
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent("Clipbara-QuickLook-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let ext: String
            let data: Data
            switch item.contentType {
            case .image:
                // Clipboard image data can be TIFF or PNG; normalize for Quick Look.
                guard let image = NSImage(data: item.rawData),
                      let tiff = image.tiffRepresentation,
                      let bitmap = NSBitmapImageRep(data: tiff),
                      let png = bitmap.representation(using: .png, properties: [:]) else {
                    try? FileManager.default.removeItem(at: directory)
                    throw CocoaError(.fileReadCorruptFile)
                }
                ext = "png"
                data = png
            case .richText:
                ext = "rtf"
                data = item.rawData
            case .html:
                ext = "html"
                data = item.rawData
            default:
                ext = "txt"
                data = Data((item.textContent ?? String(data: item.rawData, encoding: .utf8) ?? "").utf8)
            }
            let file = directory.appendingPathComponent("Clipboard.\(ext)")
            do { try data.write(to: file, options: .atomic) }
            catch {
                try? FileManager.default.removeItem(at: directory)
                throw error
            }
            url = file
            temporaryDirectory = directory
        }
        super.init()
    }

    func show(from owner: ClipbaraPanel) {
        guard let panel = QLPreviewPanel.shared() else { return }
        owner.previewController = self
        panel.updateController()
        panel.makeKeyAndOrderFront(nil)
        panel.reloadData()
    }

    func close() {
        if let panel = QLPreviewPanel.shared(), panel.dataSource === self {
            panel.orderOut(nil)
            panel.dataSource = nil
            panel.delegate = nil
        }
        cleanup()
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { 1 }
    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! { url as NSURL }

    func windowWillClose(_ notification: Notification) {
        if let panel = notification.object as? QLPreviewPanel, panel.dataSource === self {
            panel.dataSource = nil
            panel.delegate = nil
        }
        cleanup()
        onClose?()
    }

    private func cleanup() {
        if let temporaryDirectory { try? FileManager.default.removeItem(at: temporaryDirectory) }
    }
}
