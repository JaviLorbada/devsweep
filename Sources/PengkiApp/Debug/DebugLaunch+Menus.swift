#if DEBUG
import AppKit

/// Driving the menus for a debug launch: the menu bar item and its panel,
/// and the menu bar's menus and their items.
@MainActor
extension DebugLaunch {
    /// Opens the menu bar item's panel, captures it and quits; or, with
    /// `itemOnly`, captures the item in the menu bar.
    static func captureMenuBarPanel(itemOnly: Bool, to output: String?) async -> Never {
        let before = Set(NSApplication.shared.windows.map(ObjectIdentifier.init))
        let statusWindow = NSApplication.shared.windows.first { window in
            String(describing: type(of: window)).contains("StatusBar")
                && self.findStatusButton(in: window.contentView) != nil
        }
        if itemOnly {
            // The window server hands back nothing for a status item's window,
            // so its button draws itself instead, on a clear background, as a
            // light or dark menu bar would draw it when the capture asks for one.
            if let button = self.findStatusButton(in: statusWindow?.contentView),
               let rep = button.bitmapImageRepForCachingDisplay(in: button.bounds),
               let output
            {
                self.trace("menu bar appearance \(button.effectiveAppearance.name.rawValue)")
                switch ProcessInfo.processInfo.environment["DEVSWEEP_APPEARANCE"] {
                case "light":
                    button.appearance = NSAppearance(named: .vibrantLight)
                case "dark":
                    button.appearance = NSAppearance(named: .vibrantDark)
                default:
                    break
                }
                button.cacheDisplay(in: button.bounds, to: rep)
                let written = (try? rep.representation(using: .png, properties: [:])?
                    .write(to: URL(fileURLWithPath: output))) != nil
                self.trace(written ? "captured \(output)" : "capture failed")
            } else {
                self.trace("no status item")
            }
            exit(0)
        }
        // The panel is the window that wasn't there before the click.
        func openedPanel() -> NSWindow? {
            NSApplication.shared.windows.first { $0.isVisible && !before.contains(ObjectIdentifier($0)) }
        }
        let button = self.findStatusButton(in: statusWindow?.contentView)
        button?.performClick(nil)
        if button != nil {
            await self.wait { openedPanel() != nil }
        }
        let panel = openedPanel()
        self.trace(button == nil ? "no status item" : panel == nil ? "no panel" : "opened the menu bar panel")
        if let panel, let output {
            await self.waitForSteadyDrawing(of: panel)
            self.trace(self.capture(panel, to: output) ? "captured \(output)" : "capture failed")
        }
        exit(0)
    }

    /// Opens the menu bar's menu titled `title`, such as Help, near the
    /// window's top-left corner, captures it over the window and quits.
    /// The menu keeps macOS's appearance, light or dark, whatever the app's. Opened there, it
    /// holds the same items as it does under the menu bar.
    static func captureMenu(_ title: String, to output: String?) -> Never {
        guard let menu = self.menu(titled: title), let content = self.mainWindow?.contentView else {
            self.trace("no menu \(title)")
            exit(0)
        }

        // An open menu runs a loop of its own until it closes, so the capture
        // waits on a timer that runs in that loop too.
        let timer = Timer(timeInterval: 1, repeats: false) { _ in
            MainActor.assumeIsolated {
                if let output {
                    self.trace(self.captureOpenMenu(to: output) ? "captured \(output)" : "capture failed")
                }
                self.menu(titled: title)?.cancelTracking()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.trace("opening the \(title) menu")
        // Far enough in for the window to be all there is around it.
        let corner = NSPoint(x: 160, y: content.isFlipped ? 120 : content.bounds.height - 120)
        menu.popUp(positioning: nil, at: corner, in: content)
        exit(0)
    }

    /// The menu bar's menu with that title.
    static func menu(titled title: String) -> NSMenu? {
        NSApplication.shared.mainMenu?.items.first { $0.title == title }?.submenu
    }

    /// Captures the menu this app has open: its window at the menu level.
    static func captureOpenMenu(to path: String) -> Bool {
        let pid = ProcessInfo.processInfo.processIdentifier
        let level = Int(CGWindowLevelForKey(.popUpMenuWindow))
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        let menu = windows.first { window in
            window[kCGWindowOwnerPID as String] as? pid_t == pid && window[kCGWindowLayer as String] as? Int == level
        }
        guard let number = menu?[kCGWindowNumber as String] as? Int,
              let bounds = (menu?[kCGWindowBounds as String] as? [String: Any])
                  .flatMap({ CGRect(dictionaryRepresentation: $0 as CFDictionary) })
        else {
            return false
        }

        // The bounds hold its shadow, so the window shows around it.
        return self.capture(windowNumber: number, over: bounds, to: path)
    }

    static func findStatusButton(in view: NSView?) -> NSButton? {
        guard let view else {
            return nil
        }

        if let button = view as? NSButton {
            return button
        }
        return view.subviews.lazy.compactMap { self.findStatusButton(in: $0) }.first
    }

    /// A window a chosen menu item opened, such as About.
    static var opened: NSWindow?

    /// Chooses the menu item at `path`, its menu's title then its own, as
    /// the menu bar shows them.
    static func perform(menuPath path: String) -> Bool {
        let parts = path.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let menu = NSApplication.shared
                  .mainMenu?
                  .items
                  .first(where: { $0.title == parts[0] || $0.submenu?.title == parts[0] })?
                  .submenu,
              let index = menu.items.firstIndex(where: { $0.title == parts[1] }),
              menu.items[index].isEnabled
        else {
            return false
        }

        menu.performActionForItem(at: index)
        return true
    }
}
#endif
