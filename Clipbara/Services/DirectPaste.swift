import AppKit
#if !APPSTORE
import ApplicationServices
#endif

/// Optional "paste into the active app": after a clip is copied and the panel
/// closes, Clipbara presses ⌘V for the user. Off by default. Posting a key
/// event needs the user's permission, and without it the clip is only copied,
/// exactly as when the setting is off.
///
/// macOS lists that permission under Accessibility, but posting events is its
/// own TCC service (PostEvent), separate from the Accessibility API that reads
/// other apps' UI, and it works inside the App Sandbox. The App Store build
/// only uses the PostEvent calls and never touches the Accessibility API (Apple
/// DTS: developer.apple.com/forums/thread/820594). App Review rejected an
/// earlier build that checked the grant with `AXIsProcessTrusted` under
/// guideline 2.4.5.
@MainActor
enum DirectPaste {
    nonisolated static let enabledDefaultsKey = "pasteIntoActiveApp"

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: enabledDefaultsKey)
    }

    /// Whether Clipbara may post ⌘V.
    ///
    /// The DMG build reads the Accessibility grant live, because
    /// `CGPreflightPostEventAccess` kept answering true inside a running
    /// process after the grant was removed in System Settings. The App Store
    /// build accepts that: after a mid-session removal the warning shows only
    /// once Clipbara restarts, and until then ⌘V is dropped and the clip stays
    /// copied.
    static var hasPermission: Bool {
        #if APPSTORE
        CGPreflightPostEventAccess()
        #else
        AXIsProcessTrusted()
        #endif
    }

    /// Whether the next paste should be followed by ⌘V.
    static var isReady: Bool {
        isEnabled && hasPermission
    }

    /// Asks for the permission. A sandboxed build gets no prompt and is not
    /// added to the list (the request is only checked), so Settings tells the
    /// user to add Clipbara with the + button.
    @discardableResult
    static func requestPermission() -> Bool {
        #if APPSTORE
        CGRequestPostEventAccess()
        #else
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
        #endif
    }

    static func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    #if !APPSTORE
    /// Ask the original application to copy natively. Never use an old
    /// clipboard value as a substitute for a selection.
    static func copySelection(from app: NSRunningApplication) -> Bool {
        guard app.isActive, app != .current else { return false }
        guard hasPermission else {
            requestPermission()
            return false
        }
        let target = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(target, 0.12)
        var focused: CFTypeRef?
        if AXUIElementCopyAttributeValue(target, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
           let focused {
            let element = focused as! AXUIElement
            AXUIElementSetMessagingTimeout(element, 0.12)
            var range: CFTypeRef?
            var selection = CFRange()
            // Some code editors copy an entire line at an empty caret.
            if AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &range) == .success,
               let range, CFGetTypeID(range) == AXValueGetTypeID(),
               AXValueGetValue(range as! AXValue, .cfRange, &selection), selection.length == 0 {
                return false
            }
        }
        // Non-text selections (e.g. Finder) may have no AX text range.
        let key = PasteKeyCode.current(copying: true)
        guard app.isActive,
              let down = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: false) else { return false }
        for event in [down, up] {
            event.flags = CGEventFlags(rawValue: CGEventFlags.maskCommand.rawValue | 0x0000_0008)
            event.postToPid(app.processIdentifier)
        }
        return true
    }
    #endif

    /// Sends ⌘V to whichever app has keyboard focus. Call only after the
    /// panel is off screen, or the panel itself receives it.
    @discardableResult
    static func sendPasteShortcut() -> Bool {
        guard hasPermission else { return false }

        let keyCode = PasteKeyCode.current()
        let source = CGEventSource(stateID: .combinedSessionState)
        // Keep keys the user is still holding from mixing into the shortcut.
        source?.setLocalEventsFilterDuringSuppressionState(
            [.permitLocalMouseEvents, .permitSystemDefinedEvents],
            state: .eventSuppressionStateSuppressionInterval
        )

        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return false
        }
        // Include the left Command device bit; some apps ignore a Command flag
        // that no physical side key accounts for.
        let flags = CGEventFlags(rawValue: CGEventFlags.maskCommand.rawValue | 0x0000_0008)
        keyDown.flags = flags
        keyUp.flags = flags
        keyDown.post(tap: .cgSessionEventTap)
        keyUp.post(tap: .cgSessionEventTap)
        return true
    }
}
