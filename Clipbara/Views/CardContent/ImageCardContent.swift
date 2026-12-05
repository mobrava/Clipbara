import SwiftUI
import AppKit

struct ImageCardContent: View {
    let item: ClipboardItem
    /// The picture is never drawn wider or taller than the card.
    let cardWidth: CGFloat
    @Environment(\.displayScale) private var displayScale
    @State private var cachedImage: NSImage?

    private var maxPixelSize: Int {
        Int((cardWidth * displayScale).rounded(.up))
    }

    var body: some View {
        Group {
            if let image = cachedImage {
                ZStack {
                    CheckerboardPattern()
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                }
            } else {
                Image(systemName: "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: "\(item.id.uuidString)-\(maxPixelSize)") {
            cachedImage = ThumbnailImageCache.image(for: item, maxPixelSize: maxPixelSize)
        }
    }
}

// MARK: - Checkerboard Pattern

/// Drawn by AppKit instead of a SwiftUI `Canvas`, which renders through Metal
/// and held about 190 MB of GPU buffers for a second on every redraw of an
/// image card, including while the panel was hidden.
private struct CheckerboardPattern: NSViewRepresentable {
    func makeNSView(context: Context) -> CheckerboardView {
        CheckerboardView()
    }

    func updateNSView(_ nsView: CheckerboardView, context: Context) {}
}

private final class CheckerboardView: NSView {
    private let cellSize = DesignTokens.Checkerboard.cellSize

    // Top-left origin, like the SwiftUI layout it replaces.
    override var isFlipped: Bool { true }

    override var isOpaque: Bool { true }

    // Clicks, hovers and drags belong to the card.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        let cols = Int(ceil(bounds.width / cellSize))
        let rows = Int(ceil(bounds.height / cellSize))

        // Fill with light color first
        NSColor(DesignTokens.Checkerboard.lightColor).setFill()
        bounds.fill()

        // Draw dark cells
        NSColor(DesignTokens.Checkerboard.darkColor).setFill()
        for row in 0..<rows {
            for col in 0..<cols where (row + col).isMultiple(of: 2) {
                NSRect(
                    x: CGFloat(col) * cellSize,
                    y: CGFloat(row) * cellSize,
                    width: cellSize,
                    height: cellSize
                ).fill()
            }
        }
    }
}
