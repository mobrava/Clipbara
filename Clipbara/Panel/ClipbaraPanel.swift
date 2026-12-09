import AppKit

@MainActor
final class ClipbaraPanel: NSPanel {

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )

        level = .floating
        // Moved onto the active Space each time it is shown. `.canJoinAllSpaces`
        // put the panel on every Space up front, but after a full screen app
        // closed, WindowServer left the panel on a single desktop, and the
        // hotkey opened it there, out of sight (#105). An open panel no longer
        // follows a Space switch by itself, so `PanelController` brings it
        // along when the user moves to another desktop.
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .stationary]
        isOpaque = false
        backgroundColor = .clear
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = false
        hasShadow = true

        minSize = NSSize(width: 100, height: 200)
        maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: 800)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// AppKit nudges ordinary windows back inside a screen's usable area. The
    /// panel is deliberately parked off the bottom edge while it animates, and
    /// the default behaviour both shifts that position and re-homes the panel
    /// to a neighbouring display. Place the panel exactly where asked.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}
