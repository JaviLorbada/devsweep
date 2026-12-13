import AppKit
import PengkiKit
import SwiftUI

/// The Settings window: what to scan, how cleaning starts out, when
/// something counts as unused, and updates. The command line keeps its own
/// flags and environment variables.
struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettingsView() }
            Tab("Folders", systemImage: "folder") { FolderSettingsView() }
            Tab("Items", systemImage: "checklist") { ItemSettingsView() }
        }
        // A fixed ideal size, as the main window has, so no change in a tab
        // makes SwiftUI animate the window to a new one.
        .frame(
            minWidth: SettingsLayout.width,
            idealWidth: SettingsLayout.width,
            maxWidth: .infinity,
            minHeight: SettingsLayout.minimumHeight,
            idealHeight: SettingsLayout.idealHeight,
            maxHeight: .infinity,
        )
        // These sizes alone leave Settings' edges fixed.
        .background(ResizableWindow())
    }
}

private struct GeneralSettingsView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(CleaningModel.self) private var cleaning
    @Environment(UpdatesModel.self) private var updates
    @Environment(SettingsViewModel.self) private var settings
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        @Bindable var preferences = self.preferences
        let settings = self.settings
        Form {
            Section {
                Toggle("Scan when \(ProductInfo.name) opens", isOn: $preferences.scanOnLaunch)
                Picker("Cleaning", selection: $preferences.moveToTrash) {
                    Text("Moves to the Trash").tag(true)
                    Text("Deletes for good, after asking").tag(false)
                }
            } footer: {
                Text(
                    "Where cleaning starts out each time \(ProductInfo.name) opens; the window's checkbox changes it "
                        + "for one session.",
                )
                .settingsFooter()
            }
            Section {
                Stepper(value: $preferences.staleDays, in: Preferences.staleDaysRange, step: 1) {
                    LabeledContent(
                        "Flag as unused after",
                        value: preferences.staleDays == 1 ? "1 day" : "\(preferences.staleDays) days",
                    )
                }
            } footer: {
                Text(
                    "Runtimes, simulators, system images and emulators untouched this long are flagged. "
                        + "\(ProductInfo.name) never removes them on its own.",
                )
                .settingsFooter()
            }
            Section {
                Toggle("Show in menu bar", isOn: $preferences.showInMenuBar)
                Toggle("Show in Dock", isOn: $preferences.showInDockSwitch)
                    .disabled(!preferences.showInMenuBar)
                Toggle("Open at login", isOn: Binding(
                    get: { settings.opensAtLogin },
                    set: { opens in
                        settings.setOpensAtLogin(opens)
                    },
                ))
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(
                        "The free space at a glance, and a menu to scan or open \(ProductInfo.name). With it, "
                            + "\(ProductInfo.name) keeps running, and scanning daily, after its window closes, and "
                            + "can leave the Dock and the app switcher until you open it again from the menu bar. "
                            + "Open at login starts it, without its window, when you log in.",
                    )
                    .settingsFooter()
                    if let error = settings.loginItemError {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .font(.callout)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if settings.needsApproval {
                        Text("macOS opens \(ProductInfo.name) at login once you allow it in Login Items.")
                            .settingsFooter()
                        Button("Open Login Items") {
                            settings.openLoginItems()
                        }
                    }
                }
            }
            Section {
                Stepper(value: $preferences.derivedDataGrowthGigabytes, in: Preferences.growthRange, step: 1) {
                    LabeledContent(
                        "Notify when DerivedData grows by",
                        value: "\(preferences.derivedDataGrowthGigabytes) GB",
                    )
                }
            } footer: {
                Text(
                    "While \(ProductInfo.name) runs it scans again once a day, and says so when DerivedData grew by "
                        + "more than this since the scan before.",
                )
                .settingsFooter()
            }
            if self.updates.isAvailable {
                UpdateSettingsView(updates: self.updates)
            }
        }
        .formStyle(.grouped)
        .onChange(of: preferences.moveToTrash) { _, moveToTrash in self.cleaning.moveToTrash = moveToTrash }
        // macOS keeps the login item, and System Settings can change it
        // while Settings is in the back: read again on showing, and on
        // coming to the front.
        .onChange(of: self.appearsActive, initial: true) { settings.refresh() }
    }
}

private struct FolderSettingsView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ScanModel.self) private var scan
    @State private var selection: Set<String> = []

    var body: some View {
        let preferences = self.preferences
        Form {
            Section {
                List(selection: self.$selection) {
                    ForEach(preferences.projectFolders, id: \.self) { folder in
                        Label(folder, systemImage: "folder").tag(folder)
                    }
                }
                .frame(minHeight: 170)
                .accessibilityLabel("Project folders")
                HStack(spacing: 8) {
                    Button("Add Folder…", systemImage: "plus") {
                        self.addFolders()
                    }
                    Button("Remove", systemImage: "minus") {
                        preferences.projectFolders.removeAll(where: self.selection.contains)
                        self.selection = []
                    }
                    .disabled(self.selection.isEmpty)
                    Spacer()
                    Button("Use Defaults") {
                        preferences.restoreDefaultProjectFolders()
                    }
                    .disabled(preferences.usesDefaultProjectFolders)
                }
            } header: {
                Text("Project folders")
            } footer: {
                Text(self.footer).settingsFooter()
            }
        }
        .formStyle(.grouped)
    }

    private var footer: String {
        var text = "Searched for .build folders, Xcode build folders and Gradle build folders next to their projects, "
            + "and for git repositories, whose worktrees show wherever they live. A folder where a tool keeps its "
            + "worktrees works too. Changes apply from the next scan."
        if let variable = CommandName.product.variable("PROJECT_DIRS", setIn: ProcessInfo.processInfo.environment) {
            text += " \(variable) is set, so \(ProductInfo.name) searches those folders instead."
        }
        return text
    }

    private func addFolders() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = "Add"
        let home = self.scan.home ?? NSHomeDirectory()
        panel.directoryURL = URL(fileURLWithPath: home)
        guard panel.runModal() == .OK else {
            return
        }

        for url in panel.urls {
            self.preferences.addProjectFolder(url.path(percentEncoded: false).removingTrailingSlash, home: home)
        }
    }
}

private struct ItemSettingsView: View {
    @Environment(Preferences.self) private var preferences

    var body: some View {
        let preferences = self.preferences
        Form {
            ForEach(Family.allCases) { family in
                Section(family.name) {
                    ForEach(family.items) { item in
                        Toggle(item.name, isOn: Binding(
                            get: { !preferences.skippedItems.contains(item) },
                            set: { scanned in
                                if scanned {
                                    preferences.skippedItems.remove(item)
                                } else {
                                    preferences.skippedItems.insert(item)
                                }
                            },
                        ))
                        .help(item.whatHappens)
                    }
                }
            }
            Section {} footer: {
                Text(
                    "Items turned off are left out of the window's scans, from the next one. The command line has "
                        + "its own --skip.",
                )
                .settingsFooter()
            }
        }
        .formStyle(.grouped)
    }
}

extension String {
    fileprivate var removingTrailingSlash: String {
        count > 1 && hasSuffix("/") ? String(dropLast()) : self
    }
}
