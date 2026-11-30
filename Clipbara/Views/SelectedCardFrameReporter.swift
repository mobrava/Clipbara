import SwiftUI

extension View {
    /// Reports this card's frame to `AppState.selectedCardFrame` while
    /// `isActive`, so Quick Look can point at it and follow it as the row
    /// scrolls. Only the selected card of the visible grid should be active:
    /// the hidden history grid keeps its own selected card while a pinboard
    /// is shown.
    func reportsSelectedCardFrame(_ isActive: Bool) -> some View {
        modifier(SelectedCardFrameReporter(isActive: isActive))
    }
}

private struct SelectedCardFrameReporter: ViewModifier {
    let isActive: Bool
    @Environment(AppState.self) private var appState

    func body(content: Content) -> some View {
        content.background {
            if isActive {
                GeometryReader { geo in
                    // The hosting view's own space; PanelController maps it
                    // into the Quick Look overlay.
                    let frame = geo.frame(in: .global)
                    Color.clear
                        .onAppear { appState.selectedCardFrame = frame }
                        .onChange(of: frame) { _, newFrame in
                            appState.selectedCardFrame = newFrame
                        }
                }
            }
        }
    }
}
