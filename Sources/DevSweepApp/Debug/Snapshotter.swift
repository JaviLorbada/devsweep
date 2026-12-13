#if DEBUG
import AppKit
import DevSweepKit
import SwiftUI

/// Development aid: with `DEVSWEEP_SNAPSHOT=/path/file.png` set, waits for the
/// scan to finish, draws the window's content into that file and quits.
/// `DEVSWEEP_SNAPSHOT_SCREEN` picks `overview`, `scanning`, `blocks`, `runtimes`,
/// `xcodes`, `about` (the About window's content), `menubar` (the menu bar
/// item over its panel), `remove-runtime` (shows the removal sheet, never confirms it),
/// `cleaned` (cleans what is marked first) or `putback` (then puts
/// the SwiftPM cache back). Cleaning must only ever run against a fake home,
/// with `DEVSWEEP_TRASH_FOLDER` set;
/// `DEVSWEEP_SNAPSHOT_APPEARANCE` picks `dark` or `light`;
/// `DEVSWEEP_SNAPSHOT_SELECT` picks an item id or runtime id to select;
/// `DEVSWEEP_SNAPSHOT_WIDTH` lays it out that wide instead of 1280, without
/// the inspector where the window would hide it.
///
/// The window itself can't be captured without screen recording permission,
/// so this draws the same content views with ImageRenderer, laid out like the
/// window. System controls that AppKit draws come out as placeholders.
enum Snapshotter {
    @MainActor
    static func runIfAsked(_ app: AppCoordinator) async {
        let environment = ProcessInfo.processInfo.environment
        guard let output = environment["DEVSWEEP_SNAPSHOT"] else {
            return
        }

        let dark = environment["DEVSWEEP_SNAPSHOT_APPEARANCE"] != "light"
        NSApplication.shared.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)

        while app.scan.isScanning || app.scan.isLoadingExtras || app.scan.isScanTaskRunning {
            try? await Task.sleep(for: .milliseconds(200))
        }
        await self.prepare(environment["DEVSWEEP_SNAPSHOT_SCREEN"], in: app)
        if let id = environment["DEVSWEEP_SNAPSHOT_SELECT"], !id.isEmpty {
            app.select(snapshotID: id)
        }
        if environment["DEVSWEEP_SNAPSHOT_SCREEN"] == "remove-runtime",
           let runtime = app.runtimes.current
        {
            app.runtimes.removal.ask(runtime)
        }
        // ImageRenderer draws the models as they are now, without animating:
        // nothing to wait for.

        let width = environment["DEVSWEEP_SNAPSHOT_WIDTH"].flatMap(Double.init) ?? 1280
        // `about` and `menubar` draw the About window's content and the menu
        // bar item's panel instead of the main window.
        let content = switch environment["DEVSWEEP_SNAPSHOT_SCREEN"] {
        case "about":
            AnyView(AboutView().background(Color(nsColor: .windowBackgroundColor)))
        case "menubar":
            AnyView(MenuBarSnapshot())
        default:
            AnyView(SnapshotLayout(width: width))
        }
        let renderer = ImageRenderer(
            content: content
                .environment(models: app)
                .environment(\.colorScheme, dark ? .dark : .light),
        )
        renderer.scale = 2
        // An image that draws itself, as the menu bar glyph with the update
        // dot does, picks its colors from the appearance it draws in.
        var image: CGImage?
        NSAppearance(named: dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance {
            image = renderer.cgImage
        }
        if let image {
            let rep = NSBitmapImageRep(cgImage: image)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: output))
        }
        // Not terminate(_:), which waits on an open sheet.
        exit(0)
    }

    /// Sets the models up for the screen `DEVSWEEP_SNAPSHOT_SCREEN` names.
    @MainActor
    private static func prepare(_ screen: String?, in app: AppCoordinator) async {
        switch screen {
        case "blocks":
            app.window.chartStyle = .blocks
        case "runtimes":
            app.window.screen = .simulatorRuntimes
        case "remove-runtime":
            // Shows the sheet only; nothing here presses Remove.
            app.window.screen = .simulatorRuntimes
        case "xcodes":
            app.window.screen = .xcodeVersions
        case "scanning":
            app.rewindScan(toMeasured: 5)
        case "cleaned",
             "putback":
            // The confirmed step directly: never the quit prompt, which would
            // ask the real Xcode to quit.
            await app.cleaning.confirmClean(PendingClean(
                items: app.marks.markedRows.map(\.item),
                stage: .confirm,
            ))
            app.cleaning.dismissCleanNotice()
            if screen == "putback" {
                await app.cleaning.putBack(.swiftpmCache)
                app.overview.select(.swiftpmCache)
            }
        default:
            break
        }
    }
}

/// The menu bar item over its panel, as the menu bar shows them while the
/// panel is open: the item highlighted at the bar's right end.
private struct MenuBarSnapshot: View {
    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            HStack {
                Spacer()
                MenuBarLabelView()
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.fill.secondary, in: Capsule())
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
            .background(.bar)
            MenuBarPanelView()
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                .padding([.horizontal, .bottom], 8)
        }
        .frame(width: 296)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

/// The window's three columns, drawn without the views AppKit backs.
private struct SnapshotLayout: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(OverviewViewModel.self) private var overview
    @Environment(RuntimesViewModel.self) private var runtimes
    @Environment(ScanModel.self) private var scan
    let width: CGFloat

    var body: some View {
        let showsInspector = self.width >= WindowLayout.sidebar.ideal + WindowLayout.dividers + WindowLayout
            .inspectorShowFrom
        HStack(spacing: 0) {
            SnapshotSidebar()
                .frame(width: 232)
                .background(.fill.quaternary)
            Divider()
            VStack(spacing: 0) {
                SnapshotHeader()
                switch self.window.screen {
                case .overview:
                    OverviewContentView()
                    Spacer(minLength: 0)
                    OverviewFooterView()
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                case .simulatorRuntimes:
                    RuntimesContentView()
                    Spacer(minLength: 0)
                case .simulators:
                    SimulatorsContentView()
                    Spacer(minLength: 0)
                case .xcodeVersions:
                    XcodesContentView()
                    Spacer(minLength: 0)
                case .worktrees:
                    WorktreesContentView()
                    Spacer(minLength: 0)
                case .androidStudios,
                     .androidSDK,
                     .gradleCaches:
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity)
            if showsInspector {
                Divider()
                self.inspector
            }
        }
        .frame(width: self.width, height: 860)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay {
            if let runtime = runtimes.removal.pending {
                ZStack {
                    Color.black.opacity(0.35)
                    RemoveRuntimeSheetView(runtime: runtime)
                        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
                        .shadow(radius: 20)
                }
            }
        }
    }

    private var inspector: some View {
        Group {
            switch self.window.screen {
            case .overview:
                if let item = overview.selection, let row = scan.rows[item] {
                    VStack(spacing: 0) {
                        ItemDetailsView(row: row)
                        Spacer(minLength: 0)
                        InspectorActionView(row: row).padding(18)
                    }
                }
            case .simulatorRuntimes:
                RuntimeInspectorView()
            case .simulators:
                SimulatorInspectorView()
            case .xcodeVersions:
                XcodeInspectorView()
            case .androidStudios,
                 .androidSDK,
                 .gradleCaches:
                AndroidInspectorView()
            case .worktrees:
                WorktreeInspectorView()
            }
        }
        .frame(width: 300)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.fill.quinary)
    }
}

private struct SnapshotHeader: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(OverviewViewModel.self) private var overview
    @Environment(XcodesViewModel.self) private var xcodes
    @Environment(RuntimesViewModel.self) private var runtimes

    /// The title of the screen drawn.
    private var title: String {
        switch self.window.screen {
        case .overview:
            "Overview"
        case .xcodeVersions:
            "Xcode versions"
        default:
            "Simulator runtimes"
        }
    }

    /// What the screen drawn says under its title.
    private var subtitle: String {
        switch self.window.screen {
        case .xcodeVersions:
            self.xcodes.subtitle
        case .simulatorRuntimes:
            self.runtimes.subtitle
        default:
            self.overview.subtitle
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(self.title)
                    .font(.title2.weight(.semibold))
                Text(self.subtitle).font(.callout).foregroundStyle(.muted)
            }
            Spacer()
            if self.window.screen == .overview {
                HStack(spacing: 0) {
                    ForEach(WindowViewModel.ChartStyle.allCases) { style in
                        Text(style.rawValue)
                            .font(.callout.weight(style == self.window.chartStyle ? .semibold : .regular))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(
                                style == self.window.chartStyle ? Color.primary.opacity(0.14) : .clear,
                                in: RoundedRectangle(cornerRadius: 6),
                            )
                    }
                }
                .padding(2)
                .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 8))
            }
            Text("Scan Again")
                .font(.callout.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(.fill.tertiary, in: Capsule())
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
    }
}

private struct SnapshotSidebar: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(ScanModel.self) private var scan

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            self.row(highlighted: self.window.screen == .overview) {
                Label("Overview", systemImage: "chart.pie").fontWeight(.medium)
            }
            self.heading("Caches")
            ForEach(Family.allCases) { family in
                self.row {
                    DotView(color: Palette.color(family))
                    Text(family.name)
                    Spacer()
                    Text(self.scan.tally.measuredKilobytes(of: family).map { SizeText.of(kilobytes: $0) } ?? "–")
                        .foregroundStyle(.muted)
                        .monospacedDigit()
                }
            }
            self.heading("Also worth a look")
            self.row(highlighted: self.window.screen == .xcodeVersions) {
                Text("Xcode versions")
                Spacer()
                Text((self.scan.extras?.xcodesKilobytes).map { SizeText.of(kilobytes: $0) } ?? "–")
                    .foregroundStyle(.muted)
                    .monospacedDigit()
            }
            self.row(highlighted: self.window.screen == .simulatorRuntimes) {
                Text("Simulator runtimes")
                Spacer()
                Text((self.scan.extras?.runtimesKilobytes).map { SizeText.of(kilobytes: $0) } ?? "–")
                    .foregroundStyle(.muted)
                    .monospacedDigit()
            }
            Spacer()
            DiskMeterView().padding(.horizontal, 6)
        }
        .padding(.horizontal, 10)
        .padding(.top, 44)
        .padding(.bottom, 16)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.muted)
            .padding(.horizontal, 10)
            .padding(.top, 16)
            .padding(
                .bottom,
                4,
            )
    }

    private func row(highlighted: Bool = false, @ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 9) { content() }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(highlighted ? Color.primary.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 7))
    }
}

extension AppCoordinator {
    /// Selects an item, an Xcode by its folder's name, or a runtime by id,
    /// for snapshots.
    func select(snapshotID id: String) {
        let extras = self.scan.extras
        if let item = Item(rawValue: id) {
            self.overview.select(item)
        } else if let xcode = extras?.xcodes.first(where: { URL(fileURLWithPath: $0.path).lastPathComponent == id }) {
            self.xcodes.select(xcode)
        } else if let worktree = extras?.worktrees.first(where: { $0.name == id }) {
            self.worktrees.select(worktree)
        } else if let runtime = self.runtimes.runtimes.first(where: { $0.id == id }) {
            self.runtimes.select(runtime)
        }
    }
}
#endif
