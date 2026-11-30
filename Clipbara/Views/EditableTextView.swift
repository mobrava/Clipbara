import AppKit
import SwiftUI

/// Plain text editor for a clip's content in the preview (#54). Styled like
/// `SelectableTextView` so switching to edit mode doesn't move the text.
struct EditableTextView: NSViewRepresentable {
    @Binding var text: String
    var isMonospaced: Bool = false
    var fontSize: CGFloat = 14
    var lineSpacing: CGFloat = 5
    var paragraphSpacing: CGFloat = 0
    var contentInsets: NSEdgeInsets = NSEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSScrollView {
        // Built like SelectableTextView (TextKit 1, explicit container) so the
        // text sits in the same place in both modes. `scrollableTextView()`
        // starts its text view at a zero size, and with content insets the
        // TextKit 2 view it makes ended up offset and drew no text at all.
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.automaticallyAdjustsContentInsets = false

        let textContainer = NSTextContainer(
            size: NSSize(width: scrollView.contentSize.width, height: .greatestFiniteMagnitude)
        )
        textContainer.widthTracksTextView = true
        textContainer.heightTracksTextView = false
        textContainer.lineFragmentPadding = 0
        let layoutManager = NSLayoutManager()
        layoutManager.addTextContainer(textContainer)
        let textStorage = NSTextStorage()
        textStorage.addLayoutManager(layoutManager)

        let textView = NSTextView(frame: .zero, textContainer: textContainer)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        scrollView.documentView = textView
        scrollView.contentInsets = contentInsets

        textView.isEditable = true
        textView.isSelectable = true
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.textContainerInset = .zero
        textView.usesFindBar = true
        textView.usesFontPanel = false
        textView.smartInsertDeleteEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false

        // Same look as SelectableTextView, in the preview's light or dark appearance.
        let isDark = context.environment.colorScheme == .dark
        context.coordinator.isDark = isDark
        let attributes = textAttributes(isDark: isDark)
        textView.typingAttributes = attributes
        textView.insertionPointColor = Self.textColor(isDark: isDark)
        textView.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: attributes))
        textView.delegate = context.coordinator

        DispatchQueue.main.async {
            textView.window?.makeFirstResponder(textView)
            textView.setSelectedRange(NSRange(location: (textView.string as NSString).length, length: 0))
            textView.scrollRangeToVisible(textView.selectedRange())
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.text = $text
        scrollView.contentInsets = contentInsets
        guard let textView = scrollView.documentView as? NSTextView else { return }

        let isDark = context.environment.colorScheme == .dark
        if context.coordinator.isDark != isDark, let storage = textView.textStorage {
            // The appearance changed while editing: recolor without touching the text.
            context.coordinator.isDark = isDark
            let attributes = textAttributes(isDark: isDark)
            textView.typingAttributes = attributes
            textView.insertionPointColor = Self.textColor(isDark: isDark)
            storage.addAttribute(.foregroundColor, value: Self.textColor(isDark: isDark),
                                 range: NSRange(location: 0, length: storage.length))
        }

        guard textView.string != text, let storage = textView.textStorage else { return }
        // Text from outside (the clip's content arriving after the editor
        // opens): set it with the editor's attributes, not the defaults.
        storage.setAttributedString(NSAttributedString(string: text, attributes: textAttributes(isDark: isDark)))
    }

    static func textColor(isDark: Bool) -> NSColor {
        isDark ? NSColor(white: 0.92, alpha: 1) : NSColor(white: 0.18, alpha: 1)
    }

    private func textAttributes(isDark: Bool) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.paragraphSpacing = paragraphSpacing
        let font: NSFont = isMonospaced
            ? .monospacedSystemFont(ofSize: fontSize, weight: .regular)
            : .systemFont(ofSize: fontSize)
        return [
            .font: font,
            .foregroundColor: Self.textColor(isDark: isDark),
            .paragraphStyle: paragraph,
        ]
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var isDark = true
        init(text: Binding<String>) { self.text = text }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
        }
    }
}
