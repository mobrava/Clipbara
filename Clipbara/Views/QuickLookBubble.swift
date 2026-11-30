import SwiftUI
import AppKit

/// Outline of the Quick Look bubble: a rounded rectangle with a pointer on
/// its bottom edge, drawn as one path so the pointer has no seam and the
/// border runs around it.
struct QuickLookBubbleShape: Shape, Equatable {
    var cornerRadius: CGFloat = QuickLookLayout.cornerRadius
    /// Center of the pointer, measured from the left edge.
    var pointerX: CGFloat
    var pointerSize: CGSize = QuickLookLayout.pointerSize

    func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, rect.width / 2, (rect.height - pointerSize.height) / 2)
        let half = pointerSize.width / 2
        let bodyBottom = rect.maxY - pointerSize.height
        let px = rect.minX + min(max(pointerX, r + half), rect.width - r - half)
        // A slightly rounded tip reads softer than a sharp triangle.
        let tipRound: CGFloat = 2.5

        var path = Path()
        path.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY),
                    tangent2End: CGPoint(x: rect.maxX, y: rect.minY + r), radius: r)
        path.addLine(to: CGPoint(x: rect.maxX, y: bodyBottom - r))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: bodyBottom),
                    tangent2End: CGPoint(x: rect.maxX - r, y: bodyBottom), radius: r)
        path.addLine(to: CGPoint(x: px + half, y: bodyBottom))
        path.addLine(to: CGPoint(x: px + tipRound, y: rect.maxY - tipRound * 0.9))
        path.addQuadCurve(to: CGPoint(x: px - tipRound, y: rect.maxY - tipRound * 0.9),
                          control: CGPoint(x: px, y: rect.maxY))
        path.addLine(to: CGPoint(x: px - half, y: bodyBottom))
        path.addLine(to: CGPoint(x: rect.minX + r, y: bodyBottom))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: bodyBottom),
                    tangent2End: CGPoint(x: rect.minX, y: bodyBottom - r), radius: r)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY),
                    tangent2End: CGPoint(x: rect.minX + r, y: rect.minY), radius: r)
        path.closeSubpath()
        return path
    }
}

/// The shelf's own material, cut to the bubble shape. The cut is made with
/// `maskImage` so the window server blurs only inside the bubble, and the
/// state stays active because the overlay never activates the app (SwiftUI
/// materials render flat gray in that state, which is what made the old
/// bubble look like a gray slab).
struct QuickLookBubbleMaterial: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let shape: QuickLookBubbleShape

    func makeNSView(context: Context) -> BubbleEffectView {
        let view = BubbleEffectView()
        view.blendingMode = .behindWindow
        view.state = .active
        view.material = material
        view.shape = shape
        return view
    }

    func updateNSView(_ view: BubbleEffectView, context: Context) {
        view.material = material
        view.shape = shape
    }

    final class BubbleEffectView: NSVisualEffectView {
        var shape: QuickLookBubbleShape? {
            didSet { if shape != oldValue { updateMask() } }
        }
        private var maskedSize: CGSize = .zero

        override func layout() {
            super.layout()
            if bounds.size != maskedSize { updateMask() }
        }

        private func updateMask() {
            guard let shape, bounds.width > 0, bounds.height > 0 else { return }
            let size = bounds.size
            maskedSize = size
            let path = shape.path(in: CGRect(origin: .zero, size: size))
            maskImage = NSImage(size: size, flipped: true) { _ in
                guard let context = NSGraphicsContext.current?.cgContext else { return false }
                context.setFillColor(NSColor.black.cgColor)
                context.addPath(path.cgPath)
                context.fillPath()
                return true
            }
        }
    }
}

/// A soft shadow drawn only outside the bubble, so it can't darken the
/// translucent material from underneath.
struct QuickLookBubbleShadow: View {
    let shape: QuickLookBubbleShape
    let isDark: Bool

    var body: some View {
        ZStack {
            shape
                .fill(Color.black.opacity(isDark ? 0.42 : 0.16))
                .blur(radius: 22)
                .offset(y: 10)
            shape
                .fill(Color.black.opacity(isDark ? 0.30 : 0.08))
                .blur(radius: 3)
                .offset(y: 1)
        }
        .mask {
            // Both layers report the bubble's size, so the cut-out lines up
            // with the bubble while the rectangle reaches past it for the blur.
            ZStack {
                Rectangle().padding(-60)
                shape.fill(Color.black).blendMode(.destinationOut)
            }
            .compositingGroup()
        }
        .allowsHitTesting(false)
    }
}
