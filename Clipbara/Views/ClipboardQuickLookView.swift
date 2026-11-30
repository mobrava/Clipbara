import SwiftUI
import AppKit

/// How PanelController tells the preview where the shelf is.
struct QuickLookAnchor {
    /// Added to a frame from `AppState.selectedCardFrame` (the panel's SwiftUI
    /// space) to get the overlay's.
    var offset: CGSize = .zero
    /// Pointer tip when no card frame is known: just above the shelf.
    var fallbackTipY: CGFloat
}

/// Space-bar preview of a clip. A bubble above the shelf that points at the
/// selected card and follows the panel's light or dark appearance: the clip
/// sits on a sheet colored like the cards, inside the shelf's own material.
struct ClipboardQuickLookView: View {
    let item: ClipboardItem
    @ObservedObject var zoom: ImageZoomController
    /// Size of the overlay, which covers the usable area of the screen.
    let overlaySize: CGSize
    let anchor: QuickLookAnchor
    let onClose: () -> Void
    let onPaste: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(AppState.self) private var appState
    @State private var draft = ""

    private let image: NSImage?
    private let imagePixels: (width: Int, height: Int)?
    private let charCount: Int
    private let isCodeLike: Bool
    /// Bubble size for text, links and files before it is capped to the
    /// room above the shelf.
    private let contentFit: CGSize

    private var isEditing: Bool { appState.editingClipID == item.id }

    init(
        item: ClipboardItem,
        zoom: ImageZoomController,
        overlaySize: CGSize,
        anchor: QuickLookAnchor,
        onClose: @escaping () -> Void,
        onPaste: @escaping () -> Void
    ) {
        self.item = item
        self.zoom = zoom
        self.overlaySize = overlaySize
        self.anchor = anchor
        self.onClose = onClose
        self.onPaste = onPaste

        // Everything the bubble's size depends on is worked out here, so the
        // first frame already has the final size instead of jumping.
        if item.contentType == .image {
            let decoded = NSImage(data: item.rawData)
            image = decoded
            imagePixels = decoded?.representations.first.map { ($0.pixelsWide, $0.pixelsHigh) }
            charCount = 0
            isCodeLike = false
            contentFit = .zero
        } else {
            let text = item.textContent ?? ""
            image = nil
            imagePixels = nil
            charCount = text.count
            isCodeLike = CodeTextDetector.looksLikeCode(text)
            switch item.contentType {
            case .plainText, .richText, .html, .unknown:
                contentFit = Self.fitText(text, isCode: isCodeLike, containerWidth: overlaySize.width)
            case .url:
                contentFit = Self.fitLink(
                    title: URL(string: text)?.host ?? text, titleLines: 1,
                    detail: text, detailFont: Self.linkDetailFont(monospaced: true),
                    containerWidth: overlaySize.width
                )
            case .fileURL:
                contentFit = Self.fitLink(
                    title: text.components(separatedBy: "/").last ?? text, titleLines: 2,
                    detail: text, detailFont: Self.linkDetailFont(monospaced: false),
                    containerWidth: overlaySize.width
                )
            case .image, .color:
                contentFit = .zero
            }
        }
    }

    var body: some View {
        let tipY = pointerTipY
        let size = bubbleSize(maxHeight: QuickLookLayout.maxBubbleHeight(tipY: tipY))
        let placement = QuickLookLayout.place(size: size, anchorX: cardFrame?.midX, tipY: tipY, in: overlaySize)

        ZStack(alignment: .topLeading) {
            // Catches clicks around the bubble so they close it, without
            // dimming the shelf. A fully clear area of the window would let
            // the click through to the app underneath.
            Color.black.opacity(0.01)
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)

            bubble(size: size, pointerX: placement.pointerX)
                .offset(x: placement.bubble.minX, y: placement.bubble.minY)
        }
        .frame(width: overlaySize.width, height: overlaySize.height, alignment: .topLeading)
    }

    // MARK: - Placement

    private enum Metrics {
        static let toolbarHeight: CGFloat = 44
        static let footerHeight: CGFloat = 30
        static let footerFontSize: CGFloat = 11.5
        static let footerPadding: CGFloat = 16
        static let sheetInset: CGFloat = 8
        static let sheetCornerRadius: CGFloat = 10
        static var chromeHeight: CGFloat { toolbarHeight + footerHeight }
    }

    /// The selected card in the overlay's coordinates.
    private var cardFrame: CGRect? {
        guard let frame = appState.selectedCardFrame else { return nil }
        let mapped = frame.offsetBy(dx: anchor.offset.width, dy: anchor.offset.height)
        // A frame outside the screen is stale; fall back to the shelf.
        guard mapped.minY > 0, mapped.minY < overlaySize.height else { return nil }
        return mapped
    }

    private var pointerTipY: CGFloat {
        cardFrame.map { $0.minY - QuickLookLayout.tipGap } ?? anchor.fallbackTipY
    }

    private func bubbleSize(maxHeight: CGFloat) -> CGSize {
        let maxWidth = max(0, overlaySize.width - QuickLookLayout.screenMargin * 2)

        switch item.contentType {
        case .plainText, .richText, .html, .unknown:
            var width = contentFit.width
            var height = QuickLookLayout.textBubbleHeight(
                textHeight: contentFit.height, chrome: Metrics.chromeHeight, maxHeight: maxHeight
            )
            if isEditing {
                // Room to keep typing, and for the whole hint in the footer
                // at full size: the Spanish one is about 560 pt wide.
                width = min(max(width, 520, Self.editingHintWidth + Metrics.footerPadding * 2), maxWidth)
                height = max(height, min(360, maxHeight))
            }
            return CGSize(width: width, height: height)
        case .image:
            return imageBubbleSize(maxWidth: min(overlaySize.width * 0.72, 1080, maxWidth), maxHeight: maxHeight)
        case .url, .fileURL:
            return CGSize(width: min(contentFit.width, maxWidth), height: min(contentFit.height, maxHeight))
        case .color:
            return CGSize(width: min(440, maxWidth), height: min(260, maxHeight))
        }
    }

    /// Images get a bubble shaped like the image at its fitted size, so there
    /// is no dead checkerboard around it.
    private func imageBubbleSize(maxWidth: CGFloat, maxHeight: CGFloat) -> CGSize {
        guard let image, image.size.width > 0, image.size.height > 0 else {
            return CGSize(width: min(520, maxWidth), height: min(320, maxHeight))
        }
        let chromeWidth = Metrics.sheetInset * 2
        let margin = ZoomingImageScrollView.fitMargin * 2
        let maxContent = CGSize(
            width: maxWidth - chromeWidth - margin,
            height: maxHeight - Metrics.chromeHeight - margin
        )
        let scale = min(1, maxContent.width / image.size.width, maxContent.height / image.size.height)
        let width = image.size.width * scale + margin + chromeWidth
        let height = image.size.height * scale + margin + Metrics.chromeHeight
        return CGSize(
            width: min(max(width, 440), maxWidth),
            height: min(max(height, 260), maxHeight)
        )
    }

    private static let editingHint = String(
        localized: "Editing. \u{2318}S saves, Esc cancels. The change shows everywhere this clip is pinned."
    )

    /// Width of the editing hint in the current language, measured once.
    private static let editingHintWidth: CGFloat = {
        let font = NSFont.systemFont(ofSize: Metrics.footerFontSize, weight: .medium)
        return (editingHint as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
    }()

    private enum LinkMetrics {
        static let width: CGFloat = 520
        static let padding: CGFloat = 18
        static let iconSize: CGFloat = 52
        static let iconSpacing: CGFloat = 14
        static let titleFontSize: CGFloat = 17
        static let detailFontSize: CGFloat = 12.5
        static let detailMaxLines = 5
    }

    private static func linkDetailFont(monospaced: Bool) -> NSFont {
        monospaced
            ? .monospacedSystemFont(ofSize: LinkMetrics.detailFontSize, weight: .regular)
            : .systemFont(ofSize: LinkMetrics.detailFontSize)
    }

    /// Links and files: an icon beside a title and the full address. The
    /// bubble is only as tall as those lines.
    private static func fitLink(title: String, titleLines: Int, detail: String, detailFont: NSFont,
                                containerWidth: CGFloat) -> CGSize {
        let width = min(LinkMetrics.width, max(0, containerWidth - QuickLookLayout.screenMargin * 2))
        let textWidth = max(1, width - Metrics.sheetInset * 2 - LinkMetrics.padding * 2
            - LinkMetrics.iconSize - LinkMetrics.iconSpacing)
        let options: NSString.DrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        let bound = CGSize(width: textWidth, height: CGFloat.greatestFiniteMagnitude)

        let titleFont = NSFont.systemFont(ofSize: LinkMetrics.titleFontSize, weight: .semibold)
        let titleLineHeight = ceil(titleFont.ascender - titleFont.descender + titleFont.leading)
        let titleHeight = min(
            NSAttributedString(string: title, attributes: [.font: titleFont]).boundingRect(with: bound, options: options).height,
            titleLineHeight * CGFloat(titleLines)
        )
        let detailLineHeight = ceil(detailFont.ascender - detailFont.descender + detailFont.leading)
        let detailHeight = min(
            NSAttributedString(string: detail, attributes: [.font: detailFont]).boundingRect(with: bound, options: options).height,
            detailLineHeight * CGFloat(LinkMetrics.detailMaxLines)
        )
        let content = max(LinkMetrics.iconSize, titleHeight.rounded(.up) + 5 + detailHeight.rounded(.up))
        return CGSize(width: width, height: Metrics.chromeHeight + LinkMetrics.padding * 2 + content + 4)
    }

    /// Width from the clip's widest line, height from its wrapped text, both
    /// measured with the font the text view uses.
    private static func fitText(_ text: String, isCode: Bool, containerWidth: CGFloat) -> CGSize {
        let insets = QuickLookTextStyle.insets
        let horizontalPadding = Metrics.sheetInset * 2 + insets.left + insets.right
        // Long clips fill the tallest bubble anyway; measuring all of a huge
        // clip would only delay the preview.
        let limit = 4000
        let isLong = text.count > limit
        let sample = isLong ? String(text.prefix(limit)) : (text.isEmpty ? " " : text)
        let attributed = NSAttributedString(string: sample, attributes: QuickLookTextStyle.attributes(isCode: isCode))
        let options: NSString.DrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]

        let widest = attributed.boundingRect(
            with: CGSize(width: 10_000, height: CGFloat.greatestFiniteMagnitude), options: options
        ).width
        let width = QuickLookLayout.textBubbleWidth(
            widestLine: widest, horizontalPadding: horizontalPadding, containerWidth: containerWidth
        )
        guard !isLong else { return CGSize(width: width, height: 100_000) }

        let textHeight = attributed.boundingRect(
            with: CGSize(width: max(1, width - horizontalPadding), height: CGFloat.greatestFiniteMagnitude),
            options: options
        ).height
        // A few points of slack: the text view's layout can run a little
        // taller than this measurement, and a short clip shouldn't scroll.
        return CGSize(width: width, height: textHeight.rounded(.up) + insets.top + insets.bottom + 6)
    }

    // MARK: - Bubble

    private func bubble(size: CGSize, pointerX: CGFloat) -> some View {
        let shape = QuickLookBubbleShape(pointerX: pointerX)
        let isDark = colorScheme == .dark

        return VStack(spacing: 0) {
            toolbar
            sheet
            footer
        }
        .frame(width: size.width, height: size.height)
        .padding(.bottom, QuickLookLayout.pointerSize.height)
        .background {
            QuickLookBubbleMaterial(material: isDark ? .hudWindow : .popover, shape: shape)
        }
        .overlay {
            shape.stroke(isDark ? Color.white.opacity(0.13) : Color.black.opacity(0.10), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .background { QuickLookBubbleShadow(shape: shape, isDark: isDark) }
        .contentShape(shape)
        // Clicks inside the bubble must not reach the backdrop and close it.
        .onTapGesture { }
    }

    private var sheet: some View {
        let corner = RoundedRectangle(cornerRadius: Metrics.sheetCornerRadius, style: .continuous)
        return content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DesignTokens.Card.backgroundColor(for: colorScheme))
            .clipShape(corner)
            .overlay(corner.strokeBorder(DesignTokens.Card.borderColor(for: colorScheme), lineWidth: 0.5))
            .padding(.horizontal, Metrics.sheetInset)
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack(spacing: 8) {
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Close")

            typeBadge
                .layoutPriority(1)

            if let appName = item.sourceAppName {
                HStack(spacing: 5) {
                    if let bundleId = item.sourceAppBundleId {
                        Image(nsImage: AppIconProvider.icon(for: bundleId, size: 32))
                            .resizable()
                            .frame(width: 16, height: 16)
                    }
                    Text(appName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if item.contentType == .image, image != nil {
                zoomControls
            }

            if isEditing {
                editButtons
            } else {
                if AppState.canEdit(item) {
                    Button {
                        appState.editingClipID = item.id
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 26, height: 26)
                            .background(toolbarButtonBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Edit Text (\u{2318}E)")
                }

                Button(action: onPaste) {
                    Text("Paste")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .frame(height: 26)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .frame(height: Metrics.toolbarHeight)
    }

    /// The same badge the card shows, so the preview reads as that card.
    private var typeBadge: some View {
        let tint = DesignTokens.typeTint(for: item.contentType, itemColor: item.textContent)

        return HStack(spacing: 5) {
            Image(systemName: item.contentType.systemImage)
                .font(.system(size: 10, weight: .semibold))
            Text(item.userTitle ?? item.contentType.displayName)
                .font(DesignTokens.Header.titleFont)
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.vertical, DesignTokens.Header.badgeVerticalPadding)
        .padding(.horizontal, DesignTokens.Header.badgeHorizontalPadding)
        .background(tint.opacity(colorScheme == .dark ? 0.18 : 0.16))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Header.badgeCornerRadius, style: .continuous))
    }

    private var toolbarButtonBackground: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.07)
    }

    private var zoomControls: some View {
        HStack(spacing: 0) {
            zoomButton(systemImage: "minus", help: "Zoom Out (⌘-)", enabled: zoom.canZoomOut) {
                zoom.perform(.zoomOut)
            }

            Button {
                zoom.toggleFitAndActualSize()
            } label: {
                // Grows for longer words, like Traditional Chinese's 6 characters.
                Text(zoom.isFitted ? String(localized: "Fit") : "\(Int((zoom.magnification * 100).rounded()))%")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .frame(minWidth: 44, minHeight: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help(zoom.isFitted
                ? String(localized: "Actual Size (double-click image)")
                : String(localized: "Fit to Window (⌘0)"))

            zoomButton(systemImage: "plus", help: "Zoom In (⌘+)", enabled: zoom.canZoomIn) {
                zoom.perform(.zoomIn)
            }
        }
        .background(toolbarButtonBackground)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func zoomButton(systemImage: String, help: LocalizedStringKey, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .opacity(enabled ? 1 : 0.35)
        .disabled(!enabled)
        .help(help)
    }

    private var canSave: Bool {
        draft != (item.textContent ?? "") && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @ViewBuilder
    private var editButtons: some View {
        Button("Cancel") { appState.cancelEdit() }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .frame(height: 26)

        Button {
            appState.saveEdit(item, text: draft)
        } label: {
            Text("Save")
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 14)
                .frame(height: 26)
                .background(Color.accentColor.opacity(canSave ? 1 : 0.35),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .foregroundStyle(.white.opacity(canSave ? 1 : 0.7))
        }
        .buttonStyle(.plain)
        .disabled(!canSave)
        .keyboardShortcut("s", modifiers: .command)
        .help("Save (\u{2318}S)")
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch item.contentType {
        case .plainText, .richText, .html, .unknown:
            textContent
        case .image:
            imageContent
        case .url:
            urlContent
        case .fileURL:
            fileContent
        case .color:
            colorContent
        }
    }

    @ViewBuilder
    private var textContent: some View {
        Group {
            if isEditing {
                EditableTextView(
                    text: $draft,
                    isMonospaced: isCodeLike,
                    fontSize: QuickLookTextStyle.fontSize(isCode: isCodeLike),
                    lineSpacing: QuickLookTextStyle.lineSpacing(isCode: isCodeLike),
                    paragraphSpacing: QuickLookTextStyle.paragraphSpacing(isCode: isCodeLike),
                    contentInsets: QuickLookTextStyle.insets
                )
            } else {
                SelectableTextView(
                    text: item.textContent ?? "...",
                    isMonospaced: isCodeLike,
                    fontSize: QuickLookTextStyle.fontSize(isCode: isCodeLike),
                    lineSpacing: QuickLookTextStyle.lineSpacing(isCode: isCodeLike),
                    paragraphSpacing: QuickLookTextStyle.paragraphSpacing(isCode: isCodeLike),
                    contentInsets: QuickLookTextStyle.insets
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: isEditing) {
            if isEditing { draft = item.textContent ?? "" }
        }
    }

    private var imageContent: some View {
        Group {
            if let image {
                ZoomableImageView(image: image, controller: zoom)
            } else {
                placeholder(systemImage: "photo", text: "Unable to load image")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    private var urlContent: some View {
        let urlString = item.textContent ?? ""
        let domain = URL(string: urlString)?.host ?? urlString

        return HStack(alignment: .top, spacing: LinkMetrics.iconSpacing) {
            iconTile(systemImage: "globe", tint: DesignTokens.typeTint(for: .url))

            VStack(alignment: .leading, spacing: 5) {
                Text(domain)
                    .font(.system(size: LinkMetrics.titleFontSize, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(urlString)
                    .font(.system(size: LinkMetrics.detailFontSize, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(LinkMetrics.detailMaxLines)
                    .textSelection(.enabled)
            }
        }
        .padding(LinkMetrics.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var fileContent: some View {
        let fileIcon: NSImage = {
            if let urlString = String(data: item.rawData, encoding: .utf8),
               let url = URL(string: urlString) {
                return NSWorkspace.shared.icon(forFile: url.path)
            }
            return NSWorkspace.shared.icon(for: .data)
        }()
        let fileName = item.textContent?.components(separatedBy: "/").last ?? String(localized: "File")

        return HStack(alignment: .top, spacing: LinkMetrics.iconSpacing) {
            Image(nsImage: fileIcon)
                .resizable()
                .frame(width: LinkMetrics.iconSize, height: LinkMetrics.iconSize)

            VStack(alignment: .leading, spacing: 5) {
                Text(fileName)
                    .font(.system(size: LinkMetrics.titleFontSize, weight: .semibold))
                    .lineLimit(2)

                Text(item.textContent ?? "")
                    .font(.system(size: LinkMetrics.detailFontSize))
                    .foregroundStyle(.secondary)
                    .lineLimit(LinkMetrics.detailMaxLines)
                    .textSelection(.enabled)
            }
        }
        .padding(LinkMetrics.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var colorContent: some View {
        let color = Color(hex: item.textContent ?? "") ?? .gray

        return VStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(color)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(DesignTokens.Card.borderColor(for: colorScheme), lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text(item.textContent ?? String(localized: "Color"))
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .textSelection(.enabled)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 6) {
            if isEditing {
                Text(Self.editingHint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            } else {
                Text(primaryMetadata)
                Text("·")
                    .foregroundStyle(.tertiary)
                Text(RelativeTimeFormatter.string(for: item.copiedAt))
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: Metrics.footerFontSize, weight: .medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, Metrics.footerPadding)
        .frame(height: Metrics.footerHeight)
    }

    private func placeholder(systemImage: String, text: LocalizedStringKey) -> some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 34))
                .foregroundStyle(.tertiary)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
        }
    }

    private func iconTile(systemImage: String, tint: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(0.12))
                .frame(width: LinkMetrics.iconSize, height: LinkMetrics.iconSize)
            Image(systemName: systemImage)
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(tint)
        }
    }

    private var primaryMetadata: String {
        switch item.contentType {
        case .plainText, .richText, .html, .unknown:
            return String(localized: "\(charCount) chars")
        case .image:
            if let imagePixels {
                return "\(imagePixels.width) x \(imagePixels.height) · \(fileSizeText)"
            }
            return fileSizeText
        case .url:
            return String(localized: "URL")
        case .fileURL:
            return String(localized: "File")
        case .color:
            return item.textContent ?? String(localized: "Color")
        }
    }

    private var fileSizeText: String {
        let kb = item.rawData.count / 1024
        if kb >= 1024 {
            return "\(String(format: "%.1f", Double(kb) / 1024))MB"
        }
        return "\(kb)KB"
    }
}

/// Font and spacing of text in the preview. The text views and the size
/// measurement read the same values, so the bubble fits the text it shows.
enum QuickLookTextStyle {
    static var insets: NSEdgeInsets { NSEdgeInsets(top: 14, left: 18, bottom: 14, right: 18) }

    static func fontSize(isCode: Bool) -> CGFloat { isCode ? 13 : 15 }
    static func lineSpacing(isCode: Bool) -> CGFloat { isCode ? 3 : 4 }
    static func paragraphSpacing(isCode: Bool) -> CGFloat { isCode ? 0 : 3 }

    static func attributes(isCode: Bool) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing(isCode: isCode)
        paragraph.paragraphSpacing = paragraphSpacing(isCode: isCode)
        let font: NSFont = isCode
            ? .monospacedSystemFont(ofSize: fontSize(isCode: true), weight: .regular)
            : .systemFont(ofSize: fontSize(isCode: false))
        return [.font: font, .paragraphStyle: paragraph]
    }
}
