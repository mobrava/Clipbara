import CoreGraphics

/// Where the Quick Look bubble sits above the shelf and where its pointer
/// points. Kept free of views so the placement rules can be unit tested.
///
/// Coordinates are the overlay's: origin at the top left of the usable screen
/// area, y growing downward, like SwiftUI.
enum QuickLookLayout {
    /// Gap kept between the bubble and the edges of the screen.
    static let screenMargin: CGFloat = 12
    /// Gap kept above the bubble when it has to shrink to fit.
    static let topMargin: CGFloat = 16
    static let cornerRadius: CGFloat = 16
    static let pointerSize = CGSize(width: 26, height: 12)
    /// The pointer tip stops just short of the card it points at.
    static let tipGap: CGFloat = 3

    struct Placement: Equatable {
        /// The bubble without its pointer.
        var bubble: CGRect
        /// Center of the pointer, measured from the bubble's left edge.
        var pointerX: CGFloat
    }

    /// Centers the bubble over the card, slides it back inside the screen when
    /// the card is near an edge, and moves the pointer so it still points at
    /// the card.
    ///
    /// - Parameters:
    ///   - size: Bubble size without the pointer.
    ///   - anchorX: Horizontal center of the selected card, or nil to center
    ///     the bubble on the screen.
    ///   - tipY: Where the pointer tip ends.
    ///   - container: Size of the overlay.
    static func place(size: CGSize, anchorX: CGFloat?, tipY: CGFloat, in container: CGSize) -> Placement {
        let target = anchorX ?? container.width / 2
        let minX = screenMargin
        let maxX = max(minX, container.width - screenMargin - size.width)
        let x = min(max(target - size.width / 2, minX), maxX)
        let y = tipY - pointerSize.height - size.height

        // Keep the pointer off the rounded corners.
        let inset = cornerRadius + pointerSize.width / 2
        let pointerX = min(max(target - x, inset), max(inset, size.width - inset))

        return Placement(
            bubble: CGRect(x: x, y: y, width: size.width, height: size.height),
            pointerX: pointerX
        )
    }

    /// Tallest bubble that still fits between the top of the screen and the
    /// pointer, capped so a long clip doesn't fill the whole screen.
    static func maxBubbleHeight(tipY: CGFloat, cap: CGFloat = 640) -> CGFloat {
        max(0, min(cap, tipY - pointerSize.height - topMargin))
    }

    /// Bubble width for text: the widest line plus padding, between `minWidth`
    /// and `maxWidth`, and never wider than the screen allows.
    static func textBubbleWidth(widestLine: CGFloat, horizontalPadding: CGFloat,
                                minWidth: CGFloat = 400, maxWidth: CGFloat = 620,
                                containerWidth: CGFloat) -> CGFloat {
        let available = max(0, containerWidth - screenMargin * 2)
        let fitted = (widestLine + horizontalPadding).rounded(.up)
        return min(min(max(fitted, minWidth), maxWidth), available)
    }

    /// Bubble height for text: the measured text plus the toolbar, footer and
    /// padding, at least `minHeight` and at most `maxHeight`.
    static func textBubbleHeight(textHeight: CGFloat, chrome: CGFloat,
                                 minHeight: CGFloat = 180, maxHeight: CGFloat) -> CGFloat {
        let fitted = (textHeight + chrome).rounded(.up)
        return min(max(fitted, min(minHeight, maxHeight)), maxHeight)
    }
}
