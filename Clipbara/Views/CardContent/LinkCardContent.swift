import SwiftUI

struct LinkCardContent: View {
    let item: ClipboardItem
    var searchText: String = ""
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(LinkPreviewPolicy.enabledDefaultsKey) private var showsPreviews = false
    @State private var preview: LinkPreviewStore.Entry?

    init(item: ClipboardItem, searchText: String = "") {
        self.item = item
        self.searchText = searchText
        // Start with a preview already in memory so reopening the panel
        // doesn't flash the plain card first.
        if LinkPreviewPolicy.isEnabled, let url = Self.url(from: item.textContent) {
            _preview = State(initialValue: LinkPreviewStore.shared.cachedEntry(for: url))
        }
    }

    private var urlString: String {
        item.textContent ?? ""
    }

    private var domain: String {
        guard let url = URL(string: urlString) else { return urlString }
        return url.host ?? urlString
    }

    private static func url(from text: String?) -> URL? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return nil }
        return URL(string: text)
    }

    private var textColor: Color {
        DesignTokens.Body.textColor(for: colorScheme)
    }

    var body: some View {
        Group {
            if showsPreviews, let preview, preview.hasContent {
                previewBody(preview)
            } else {
                plainBody
            }
        }
        .task(id: "\(showsPreviews)|\(urlString)") {
            await loadPreview()
        }
    }

    private func loadPreview() async {
        guard showsPreviews,
              let url = Self.url(from: urlString),
              LinkPreviewPolicy.shouldFetch(url) else {
            preview = nil
            return
        }
        if let hit = LinkPreviewStore.shared.cachedEntry(for: url) {
            preview = hit
            return
        }
        let loaded = await LinkPreviewStore.shared.entry(for: url)
        guard !Task.isCancelled else { return }
        preview = loaded
    }

    // MARK: - Plain

    private var plainBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            domainRow(icon: nil, weight: .semibold, size: 12, opacity: 0.95)

            Text(TextHighlighter.highlight(urlString, query: searchText))
                .font(.system(size: 10))
                .lineLimit(3)
                .foregroundStyle(textColor.opacity(0.58))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Preview

    private func previewBody(_ preview: LinkPreviewStore.Entry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let image = preview.image {
                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(DesignTokens.Card.borderColor(for: colorScheme), lineWidth: 0.5)
                    )
            }

            if let title = preview.title {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(titleLineLimit(hasImage: preview.image != nil))
                    .foregroundStyle(textColor.opacity(0.95))
                    .fixedSize(horizontal: false, vertical: true)
            }

            domainRow(icon: preview.icon, weight: .regular, size: 10, opacity: 0.62)

            if preview.image == nil {
                Text(TextHighlighter.highlight(urlString, query: searchText))
                    .font(.system(size: 10))
                    .lineLimit(2)
                    .foregroundStyle(textColor.opacity(0.5))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// An X post's title is its text, so it gets a third line under the image.
    private func titleLineLimit(hasImage: Bool) -> Int {
        guard hasImage else { return 4 }
        if let url = Self.url(from: urlString), XPostEmbed.isPost(url) { return 3 }
        return 2
    }

    private func domainRow(icon: NSImage?, weight: Font.Weight, size: CGFloat, opacity: Double) -> some View {
        HStack(spacing: 5) {
            if let icon {
                Image(nsImage: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size + 2, height: size + 2)
                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            } else {
                Image(systemName: "globe")
                    .font(.system(size: size + 2, weight: .medium))
                    .foregroundStyle(.blue.opacity(0.8))
            }

            Text(TextHighlighter.highlight(domain, query: searchText))
                .font(.system(size: size, weight: weight))
                .lineLimit(1)
                .foregroundStyle(textColor.opacity(opacity))
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
