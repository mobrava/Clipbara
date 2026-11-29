import AppKit

/// Settings > General > Click Menu Bar Icon. The icon is a SwiftUI menu bar
/// extra, which always opens its menu, so "Open History" catches the click
/// before it reaches the menu. A right-click or a click with a modifier key
/// still opens the menu, which keeps Settings and Quit one click away.
enum MenuBarIconClick: String, CaseIterable, Identifiable {
    case showMenu
    case openHistory

    /// UserDefaults key shared by Settings and the click monitor. Missing means `showMenu`.
    static let defaultsKey = "menuBarIconClick"

    /// AppKit's window class for menu bar status items.
    static let statusBarWindowClassName = "NSStatusBarWindow"

    var id: Self { self }

    static var current: Self {
        UserDefaults.standard.string(forKey: defaultsKey).flatMap(Self.init(rawValue:)) ?? .showMenu
    }

    var title: String {
        switch self {
        case .showMenu: String(localized: "Show Menu")
        case .openHistory: String(localized: "Open History")
        }
    }

    /// Whether a mouse-down should open the history panel instead of the menu.
    /// - Parameters:
    ///   - type: The event type.
    ///   - modifiers: Modifier keys held during the click.
    ///   - windowClassName: Class name of the window that received the click.
    ///   - setting: The Click Menu Bar Icon setting.
    static func opensHistory(type: NSEvent.EventType, modifiers: NSEvent.ModifierFlags,
                             windowClassName: String?, setting: Self) -> Bool {
        setting == .openHistory
            && type == .leftMouseDown
            && modifiers.intersection([.control, .option, .command, .shift]).isEmpty
            && windowClassName == statusBarWindowClassName
    }
}
