import AppKit
import XCTest

final class MenuBarIconClickTests: XCTestCase {
    private let statusWindow = MenuBarIconClick.statusBarWindowClassName

    /// A plain left click on the icon opens the history only when the setting asks for it.
    func testPlainClickFollowsSetting() {
        XCTAssertTrue(MenuBarIconClick.opensHistory(type: .leftMouseDown, modifiers: [], windowClassName: statusWindow, setting: .openHistory))
        XCTAssertFalse(MenuBarIconClick.opensHistory(type: .leftMouseDown, modifiers: [], windowClassName: statusWindow, setting: .showMenu))
    }

    /// Control-click and other modified clicks keep the menu so Settings and Quit stay reachable.
    func testModifiedClickKeepsMenu() {
        for modifier: NSEvent.ModifierFlags in [.control, .option, .command, .shift] {
            XCTAssertFalse(MenuBarIconClick.opensHistory(type: .leftMouseDown, modifiers: modifier, windowClassName: statusWindow, setting: .openHistory))
        }
        // Caps Lock and Fn don't count as a modifier click.
        XCTAssertTrue(MenuBarIconClick.opensHistory(type: .leftMouseDown, modifiers: [.capsLock, .function], windowClassName: statusWindow, setting: .openHistory))
    }

    /// Right-clicks and clicks in other windows, such as the panel or Settings, pass through.
    func testOtherEventsPassThrough() {
        XCTAssertFalse(MenuBarIconClick.opensHistory(type: .rightMouseDown, modifiers: [], windowClassName: statusWindow, setting: .openHistory))
        XCTAssertFalse(MenuBarIconClick.opensHistory(type: .leftMouseDown, modifiers: [], windowClassName: "ClipbaraPanel", setting: .openHistory))
        XCTAssertFalse(MenuBarIconClick.opensHistory(type: .leftMouseDown, modifiers: [], windowClassName: nil, setting: .openHistory))
    }

    /// The menu stays the default until the user changes it.
    func testDefaultsToMenu() {
        let defaults = UserDefaults.standard
        let saved = defaults.object(forKey: MenuBarIconClick.defaultsKey)
        defer { defaults.set(saved, forKey: MenuBarIconClick.defaultsKey) }
        defaults.removeObject(forKey: MenuBarIconClick.defaultsKey)
        XCTAssertEqual(MenuBarIconClick.current, .showMenu)
        defaults.set("bogus", forKey: MenuBarIconClick.defaultsKey)
        XCTAssertEqual(MenuBarIconClick.current, .showMenu)
    }
}
