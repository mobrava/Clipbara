import SwiftUI
import SwiftData

/// The history row. It holds a page of the newest clips that match the
/// search and filters, and asks the store for the next page as the selection
/// or the scroll nears its end, so it never loads the whole history.
struct CardGridView: View {
    /// The panel height selected in Appearance settings.
    let panelHeight: Double

    @State private var request = HistoryRequest()

    var body: some View {
        HistoryRow(panelHeight: panelHeight, request: $request)
    }
}

/// What the history row asks the store for.
private struct HistoryRequest: Equatable {
    static let pageSize = 100

    var text = ""
    var contentTypes: Set<ContentType> = []
    var dateFilter: SearchState.DateFilter = .all
    var limit = HistoryRequest.pageSize

    func hasSameFilters(as other: HistoryRequest) -> Bool {
        text == other.text && contentTypes == other.contentTypes && dateFilter == other.dateFilter
    }

    var descriptor: FetchDescriptor<ClipboardItem> {
        let newestFirst = [SortDescriptor(\ClipboardItem.copiedAt, order: .reverse)]
        var descriptor: FetchDescriptor<ClipboardItem>
        if text.isEmpty, contentTypes.isEmpty, dateFilter == .all {
            descriptor = FetchDescriptor(sortBy: newestFirst)
        } else {
            // The store matches what the row used to filter in memory. Text is
            // matched with `localizedStandardContains`, which also ignores
            // diacritics. Source app names are left out: the card doesn't show
            // the app name, so a clip matching only through it (a clip from
            // "Aside" for "a") looked like a wrong result.
            let text = text
            let anyText = text.isEmpty
            let types = contentTypes.map(\.rawValue)
            let anyType = types.isEmpty
            let start = dateFilter.startDate ?? .distantPast
            descriptor = FetchDescriptor(
                predicate: #Predicate<ClipboardItem> { item in
                    (anyText
                        || item.textContent?.localizedStandardContains(text) == true
                        || item.userTitle?.localizedStandardContains(text) == true)
                        && (anyType || types.contains(item.contentTypeRaw))
                        && item.copiedAt >= start
                },
                sortBy: newestFirst
            )
        }
        descriptor.fetchLimit = limit
        return descriptor
    }
}

private struct HistoryRow: View {
    @Environment(AppState.self) private var appState
    @Query private var items: [ClipboardItem]
    @Query(sort: \Pinboard.displayOrder)
    private var pinboards: [Pinboard]

    let panelHeight: Double
    @Binding var request: HistoryRequest

    @State private var filteredItems: [ClipboardItem] = []

    init(panelHeight: Double, request: Binding<HistoryRequest>) {
        self.panelHeight = panelHeight
        _request = request
        _items = Query(request.wrappedValue.descriptor)
    }

    var body: some View {
        Group {
            if filteredItems.isEmpty {
                PanelEmptyState(
                    title: appState.searchState.isActive ? "No Results" : "Copy anything",
                    systemImage: appState.searchState.isActive ? "magnifyingglass" : "clipboard",
                    message: appState.searchState.isActive
                        ? "Try a different search or filter"
                        : "Your clipboard history will appear here"
                )
            } else {
                GeometryReader { geo in
                    // History and pinboards use the same dimensions at every slider stop.
                    let cardSize = PanelCardSize.cardSize(rowHeight: geo.size.height, panelHeight: panelHeight)
                    // The single horizontal row is exactly one card tall.
                    let rows = [GridItem(.fixed(cardSize.height), spacing: 10)]

                    ScrollViewReader { proxy in
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHGrid(rows: rows, spacing: 8) {
                                ForEach(filteredItems.indices, id: \.self) { index in
                                    let item = filteredItems[index]
                                    ClipboardCardView(
                                        item: item,
                                        isSelected: appState.searchState.selectedIndex == index,
                                        searchText: appState.searchState.debouncedSearchText,
                                        cardWidth: cardSize.width,
                                        cardHeight: cardSize.height,
                                        pinboards: pinboards,
                                        onSelect: { _ in
                                            appState.searchState.selectedIndex = index
                                        },
                                        onPaste: { selected in
                                            appState.paste(selected)
                                        },
                                        onDelete: {
                                            restoreSelectionAfterDeletingItem(at: index)
                                        }
                                    )
                                    .reportsSelectedCardFrame(
                                        appState.selectedTab == .history
                                            && appState.searchState.selectedIndex == index
                                    )
                                    .id(item.id)
                                    .onAppear { loadMoreIfNeeded(near: index) }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                        }
                        .onChange(of: appState.searchState.selectedIndex) { _, newIndex in
                            if let idx = newIndex, idx < filteredItems.count {
                                loadMoreIfNeeded(near: idx)
                                withAnimation(.easeOut(duration: 0.15)) {
                                    proxy.scrollTo(filteredItems[idx].id, anchor: .center)
                                }
                            }
                        }
                    }
                }
            }
        }
        .onChange(of: items) { _, newItems in
            if appState.selectedTab == .history {
                updateFilteredItems(from: newItems)
            }
        }
        .onChange(of: appState.selectedTab) { _, newTab in
            if newTab == .history {
                requestCurrentSearch()
                updateFilteredItems(from: items)
            }
        }
        .onChange(of: appState.panelPresentationID) { _, _ in
            if appState.selectedTab == .history {
                updateFilteredItems(from: items)
            }
        }
        .onChange(of: appState.searchState.debouncedSearchText) { _, _ in
            if appState.selectedTab == .history {
                requestCurrentSearch()
            }
        }
        .onChange(of: appState.searchState.selectedContentTypes) { _, _ in
            if appState.selectedTab == .history {
                requestCurrentSearch()
            }
        }
        .onChange(of: appState.searchState.dateFilter) { _, _ in
            if appState.selectedTab == .history {
                requestCurrentSearch()
            }
        }
        // Results can be the same for a new search; the selection still resets.
        .onChange(of: request) { _, _ in
            if appState.selectedTab == .history {
                updateFilteredItems(from: items)
            }
        }
        // A closed panel goes back to one page.
        .onChange(of: appState.panelController.isVisible) { _, isVisible in
            if !isVisible, request.limit != HistoryRequest.pageSize {
                request.limit = HistoryRequest.pageSize
            }
        }
        .onAppear {
            updateFilteredItems(from: items)
        }
    }

    private func updateFilteredItems(from sourceItems: [ClipboardItem]) {
        filteredItems = sourceItems
        appState.currentFilteredItems = sourceItems
        appState.searchState.ensureSelection(itemCount: sourceItems.count)
    }

    /// Starts over at the first page when the search or a filter changed.
    private func requestCurrentSearch() {
        let search = appState.searchState
        let current = HistoryRequest(
            text: search.debouncedSearchText,
            contentTypes: search.selectedContentTypes,
            dateFilter: search.dateFilter
        )
        if !request.hasSameFilters(as: current) {
            request = current
        }
    }

    /// Asks for the next page once a card within half a page of the end is
    /// selected or scrolled into view.
    private func loadMoreIfNeeded(near index: Int) {
        guard appState.selectedTab == .history,
              filteredItems.count >= request.limit,
              index >= filteredItems.count - HistoryRequest.pageSize / 2 else { return }
        request.limit = filteredItems.count + HistoryRequest.pageSize
    }

    private func restoreSelectionAfterDeletingItem(at deletedIndex: Int) {
        // A full page is topped up from the store, so it keeps its length.
        let remainingCount = filteredItems.count >= request.limit
            ? filteredItems.count
            : max(filteredItems.count - 1, 0)
        guard remainingCount > 0 else {
            appState.searchState.selectedIndex = nil
            return
        }

        appState.searchState.selectedIndex = min(deletedIndex, remainingCount - 1)
    }
}

struct PanelEmptyState: View {
    let title: LocalizedStringKey
    let systemImage: String
    let message: LocalizedStringKey

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(.tertiary)

            VStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.78))

                Text(message)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
