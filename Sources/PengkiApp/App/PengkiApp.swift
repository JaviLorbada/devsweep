import AppIntents
import AppKit
import PengkiKit
import SwiftUI

@main
struct PengkiApp: App {
    @NSApplicationDelegateAdaptor
    private var delegate: AppDelegate // swiftlint:disable:this unused_declaration - SwiftUI installs it
    @State private var app: AppCoordinator
    @Environment(\.openWindow) private var openWindow

    /// Development runs, with or without a fake home, never ask to notify.
    private static var notifier: any NotificationPoster {
        self.isDevelopmentRun ? SilentNotificationPoster() : UserNotificationPoster()
    }

    /// Sparkle, in a build with a feed. Development runs show the update
    /// controls without checking anything.
    private static var updater: (any AppUpdating)? {
        #if DEBUG
        if self.isDevelopmentRun {
            return StandInUpdater()
        }
        #endif
        return SparkleUpdater.forThisBuild()
    }

    /// A development run that captures, probes or skips items, on a fake
    /// home or the real one.
    private static var isDevelopmentRun: Bool {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        return DebugLaunch.isRequested || environment["PENGKI_SNAPSHOT"] != nil
            || environment["PENGKI_SKIP"] != nil
        #else
        return false
        #endif
    }

    init() {
        // A one-window utility has no session worth restoring, and restored
        // state can say the window was closed, after which the app launched
        // with no window at all. Registered before AppKit reads it.
        UserDefaults.standard.register(defaults: ["ApplePersistenceIgnoreState": true])
        let app = AppCoordinator(notifier: Self.notifier, updater: Self.updater)
        self.app = app
        // What the App Intents reach the app through, before one can run:
        // the system may launch the app just to perform one. Here and not in
        // the coordinator, which tests build many of at once. The registry
        // is App Intents' own `shared`, which the SDK declares
        // `nonisolated(unsafe)`: the compiler can't check it for data races,
        // so strict memory safety asks for `unsafe`. Only this adds to it, on
        // the main actor, before any intent reads it.
        let scan: any Scanning = app.scan
        let results: any ScanResults = app.scan
        let navigation: any Navigation = app.window
        unsafe AppDependencyManager.shared.add(dependency: scan)
        unsafe AppDependencyManager.shared.add(dependency: results)
        unsafe AppDependencyManager.shared.add(dependency: navigation)
    }

    var body: some Scene {
        Window(ProductInfo.name, id: "main") {
            ContentView()
                .environment(models: self.app)
                .task { await self.app.windowAppeared() }
                .onAppear { self.app.dock.opened(.main) }
                .onDisappear { self.app.dock.closed(.main) }
                .containerBackground(Palette.backdrop, for: .window)
                // A fixed ideal size: SwiftUI animates the window to the
                // content's ideal size whenever an animated change alters it,
                // and with flexible content that size followed every scan event.
                .frame(
                    minWidth: WindowLayout.minimumWidth,
                    idealWidth: 1280,
                    maxWidth: .infinity,
                    minHeight: WindowLayout.minimumHeight,
                    idealHeight: 860,
                    maxHeight: .infinity,
                )
        }
        .defaultSize(width: 1280, height: 860)
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(self.app.opensWindowAtLaunch ? .presented : .suppressed)
        .commands {
            AppCommands(scan: self.app.scan, window: self.app.window, updates: self.app.updates)
            HelpCommands(links: self.app.links)
        }
        // The window, asked for from outside it, as Scan from Shortcuts does.
        // The scene is there while its window is closed and the menu bar item
        // is off, when no view of the app is.
        .onChange(of: self.app.window.openRequests) {
            self.openWindow(id: "main")
            self.app.menuBar.bringToFront()
        }

        Window("About \(BuildIdentity.current.appName)", id: "about") {
            AboutView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        // The app menu opens it; it needs no item in the Window menu.
        .commandsRemoved()

        Settings {
            SettingsView()
                .environment(models: self.app)
                .onAppear { self.app.dock.opened(.settings) }
                .onDisappear { self.app.dock.closed(.settings) }
        }
        // Settings opens at this size each launch. Without it SwiftUI opens
        // it 900 by 450, whatever the content's ideal size.
        .defaultSize(width: SettingsLayout.width, height: SettingsLayout.windowHeight)
        .windowResizability(.contentMinSize)

        MenuBarExtra(isInserted: Binding(
            get: { self.app.preferences.showInMenuBar },
            set: { self.app.preferences.showInMenuBar = $0 },
        )) {
            MenuBarPanelView()
                .environment(models: self.app)
        } label: {
            MenuBarLabelView()
                .environment(models: self.app)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if DebugLaunch.isRequested {
            let state = "hidden \(NSApplication.shared.isHidden), windows "
                + "\(NSApplication.shared.windows.map { "\($0.isVisible)/\($0.isMiniaturized)" })"
            FileHandle.standardError.write(Data("debug launch: launched, \(state)\n".utf8))
        }
        #endif
        // The coordinator brings the app to the front and into the Dock, or
        // leaves it in the background at login: `AppCoordinator.launched(atLogin:)`.
    }

    /// The menu bar item keeps the app, and its daily scan, running when the
    /// window closes; the item's Open Pengki brings the window back.
    /// Without the item, closing the window quits, as a utility does.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !(UserDefaults.standard.object(forKey: Preferences.Key.showInMenuBar) as? Bool ?? true)
    }
}
