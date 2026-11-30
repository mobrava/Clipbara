import SwiftUI
import AppKit

struct SelectableTextView: NSViewRepresentable {
    let text: String
    var isMonospaced: Bool = false
    var fontSize: CGFloat = 14
    var lineSpacing: CGFloat = 5
    var paragraphSpacing: CGFloat = 0
    var contentInsets: NSEdgeInsets = NSEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        // Without this the scroll view manages its own insets and ignores
        // `contentInsets`, which left preview text flush against the edges.
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        scrollView.scrollerStyle = .overlay

        let contentSize = scrollView.contentSize
        let textContainer = NSTextContainer(
            size: NSSize(width: contentSize.width, height: .greatestFiniteMagnitude)
        )
        textContainer.widthTracksTextView = true
        textContainer.heightTracksTextView = false
        textContainer.lineFragmentPadding = 0

        let layoutManager = NSLayoutManager()
        layoutManager.addTextContainer(textContainer)

        let textStorage = NSTextStorage()
        textStorage.addLayoutManager(layoutManager)

        let textView = NSTextView(frame: .zero, textContainer: textContainer)
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.isRichText = false
        textView.allowsUndo = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 0, height: 0)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.usesFindBar = false
        textView.usesFontPanel = false
        textView.smartInsertDeleteEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false

        scrollView.documentView = textView
        scrollView.contentInsets = contentInsets

        applyText(to: textView, colorScheme: context.environment.colorScheme, coordinator: context.coordinator)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        scrollView.contentInsets = contentInsets
        applyText(to: textView, colorScheme: context.environment.colorScheme, coordinator: context.coordinator)
    }

    /// What the text view was last filled with. The preview redraws while it
    /// follows a scrolling card; resetting the same text each time would cost
    /// a full layout and drop the user's selection.
    struct Style: Equatable {
        var text: String
        var isMonospaced: Bool
        var fontSize: CGFloat
        var lineSpacing: CGFloat
        var paragraphSpacing: CGFloat
        var isDark: Bool
    }

    @MainActor
    final class Coordinator {
        var applied: Style?
    }

    private func applyText(to textView: NSTextView, colorScheme: ColorScheme, coordinator: Coordinator) {
        let style = Style(text: text, isMonospaced: isMonospaced, fontSize: fontSize,
                          lineSpacing: lineSpacing, paragraphSpacing: paragraphSpacing,
                          isDark: colorScheme == .dark)
        guard coordinator.applied != style else { return }
        coordinator.applied = style

        let font: NSFont = isMonospaced
            ? NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
            : NSFont.systemFont(ofSize: fontSize)

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.paragraphSpacing = paragraphSpacing

        let textColor: NSColor = colorScheme == .dark
            ? NSColor(white: 0.92, alpha: 1.0)
            : NSColor(white: 0.18, alpha: 1.0)

        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: textColor,
            .paragraphStyle: paragraph
        ]

        let attributed = NSAttributedString(string: text, attributes: attributes)
        textView.textStorage?.setAttributedString(attributed)
    }
}
