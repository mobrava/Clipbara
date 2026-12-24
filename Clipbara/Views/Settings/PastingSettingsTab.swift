import Combine
import SwiftUI

struct PastingSettingsTab: View {
    @AppStorage(ClipQueue.endAfterLastPasteKey) private var endAfterLastPaste = false
    @AppStorage(PasteService.alwaysPlainTextDefaultsKey) private var alwaysPastePlainText: Bool = false
    @AppStorage(DirectPaste.enabledDefaultsKey) private var pasteIntoActiveApp: Bool = false
    #if !APPSTORE
    @AppStorage(ClipQueue.enhancedDefaultsKey) private var enhancedClipQueue = false
    #endif
    @State private var hasPastePermission = DirectPaste.hasPermission
    /// Permission is granted in System Settings, outside the app, so poll while visible.
    private let permissionTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var needsPermission: Bool {
        #if APPSTORE
        pasteIntoActiveApp
        #else
        pasteIntoActiveApp || enhancedClipQueue
        #endif
    }

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $alwaysPastePlainText) {
                    Text("Always Paste as Plain Text")
                    Text("Removes fonts, colors, and links from rich text and HTML clips, pasting only the text.")
                        + Text(verbatim: " ")
                        + Text("Hold \u{21e7} while pasting to switch for a single paste.")
                }

                Toggle("End Clip Queue After the Last Paste", isOn: $endAfterLastPaste)

                Toggle(isOn: $pasteIntoActiveApp) {
                    Text("Paste into the Active App")
                    Text("Clicking a clip or pressing Return pastes it where you were typing. When off, the clip is only copied.")
                        + Text(verbatim: " ")
                        + Text("After the panel closes, Clipbara presses \u{2318}V for you. This needs Accessibility permission.")
                }
                .onChange(of: pasteIntoActiveApp) { _, isOn in
                    if isOn, !DirectPaste.hasPermission {
                        DirectPaste.requestPermission()
                    }
                    hasPastePermission = DirectPaste.hasPermission
                }

                #if !APPSTORE
                Toggle(isOn: $enhancedClipQueue) {
                    Text("Enhanced Clip Queue")
                    Text("Watch for ⌘V and ⌥⇧⌘V only while the queue is on. Try this if other apps read the clipboard and the queue repeats items. Requires Accessibility permission.")
                }
                .onChange(of: enhancedClipQueue) { _, isOn in
                    if isOn, !DirectPaste.hasPermission {
                        DirectPaste.requestPermission()
                    }
                    hasPastePermission = DirectPaste.hasPermission
                    AppState.shared.clipQueue.updateShortcutMonitoring()
                }
                #endif

                if needsPermission, !hasPastePermission {
                    LabeledContent {
                        Button("Open Accessibility Settings\u{2026}") {
                            DirectPaste.requestPermission()
                            DirectPaste.openAccessibilitySettings()
                        }
                    } label: {
                        if pasteIntoActiveApp {
                            Label("Accessibility permission is off, so clips are only copied.", systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                        #if !APPSTORE
                        if enhancedClipQueue {
                            Label("Without Accessibility permission, Clip Queue uses standard detection.", systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                        #endif
                        // App Store builds are sandboxed, and macOS neither prompts
                        // for nor lists a sandboxed app, so the user adds it.
                        Text("If Clipbara isn't in the list, add it with the + button.")
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onReceive(permissionTimer) { _ in
            let current = DirectPaste.hasPermission
            if current != hasPastePermission { hasPastePermission = current }
        }
    }
}
