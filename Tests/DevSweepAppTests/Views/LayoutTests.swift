import AppKit
import DevSweepKit
import SwiftUI
import Testing
@testable import DevSweepApp

// The window's columns must be able to hold every screen at their minimum
// sizes. When content asks for more, AppKit's split view either grows past
// the window or collapses a column in the middle of a layout pass, which
// raised "more Update Constraints in Window passes than there are views".

@MainActor
@Suite("Window layout")
struct LayoutTests {
    @Test
    func `the Xcode versions screen fits the narrowest center column`() {
        let home = TemporaryHome()
        let app = makeApp(home: home, extras: sampleExtras)
        app.window.screen = .xcodeVersions
        let size = minimumSize(of: XcodesContentView(), app: app)
        #expect(size.width <= WindowLayout.centerMinimumWidth, "needs \(size.width) points")
    }

    @Test
    func `the Xcode inspector never asks the window for more height`() {
        let home = TemporaryHome()
        let app = makeApp(home: home, extras: sampleExtras)
        app.window.screen = .xcodeVersions
        let size = minimumSize(of: XcodeInspectorView(), app: app)
        #expect(size.height <= WindowLayout.minimumHeight, "needs \(size.height) points")
    }
}

extension LayoutTests {
    @Test
    func `the Simulators screen fits the narrowest center column`() {
        let home = TemporaryHome()
        let app = makeApp(home: home, extras: sampleExtras)
        app.window.screen = .simulators
        let size = minimumSize(of: SimulatorsContentView(), app: app)
        #expect(size.width <= WindowLayout.centerMinimumWidth, "needs \(size.width) points")
    }

    @Test
    func `a simulator row takes only values, with no model in its environment`() {
        let row = SimulatorRowView(
            simulator: sampleSimulators[2],
            largest: Double(sampleSimulators[0].kilobytes),
            staleDays: 90,
            isSelected: true,
        ) {}
        #expect(NSHostingController(rootView: row).sizeThatFits(in: .zero).height == 40)
    }

    @Test
    func `the simulators' cards and inspector read only their view model`() {
        // Were they to read a model missing from their environment, SwiftUI
        // would stop the run as it draws them.
        let preferences = Preferences(storage: InMemoryPreferencesStore())
        let listed = SimulatorsViewModel(
            scan: FakeListings(extras: sampleExtras),
            preferences: preferences,
            apps: FakeRunningApps(),
        )
        let none = SimulatorsViewModel(scan: FakeListings(), preferences: preferences, apps: FakeRunningApps())
        for model in [listed, none] {
            let content = NSHostingController(rootView: SimulatorsContentView().environment(model))
            let inspector = NSHostingController(rootView: SimulatorInspectorView().environment(model))
            #expect(content.sizeThatFits(in: .zero).height > 0)
            #expect(inspector.sizeThatFits(in: CGSize(width: 300, height: 600)).height > 0)
        }
    }

    @Test
    func `the simulator inspector never asks the window for more height`() {
        let home = TemporaryHome()
        let app = makeApp(home: home, extras: sampleExtras)
        app.window.screen = .simulators
        app.simulators.select(sampleSimulators[3])
        let size = minimumSize(of: SimulatorInspectorView(), app: app)
        #expect(size.height <= WindowLayout.minimumHeight, "needs \(size.height) points")
    }
}

extension LayoutTests {
    @Test
    func `the Simulator runtimes screen fits the narrowest center column`() {
        let home = TemporaryHome()
        let app = makeApp(home: home, extras: sampleExtras)
        app.window.screen = .simulatorRuntimes
        let size = minimumSize(of: RuntimesContentView(), app: app)
        #expect(size.width <= WindowLayout.centerMinimumWidth, "needs \(size.width) points")
    }

    @Test
    func `the runtime inspector never asks the window for more height`() {
        let home = TemporaryHome()
        let app = makeApp(home: home, extras: sampleExtras)
        app.window.screen = .simulatorRuntimes
        app.runtimes.select(sampleExtras.runtimes[1])
        let size = minimumSize(of: RuntimeInspectorView(), app: app)
        #expect(size.height <= WindowLayout.minimumHeight, "needs \(size.height) points")
    }
}

extension LayoutTests {
    @Test
    func `the overview fits the narrowest center column`() {
        let home = TemporaryHome()
        let app = makeApp(home: home, extras: sampleExtras)
        app.showResults(sampleResults)
        for style in WindowViewModel.ChartStyle.allCases {
            app.window.chartStyle = style
            let size = minimumSize(of: OverviewContentView(), app: app)
            #expect(size.width <= WindowLayout.centerMinimumWidth, "\(style.rawValue) needs \(size.width) points")
        }
        let footer = minimumSize(of: OverviewFooterView().padding(.horizontal, 22), app: app)
        #expect(footer.width <= WindowLayout.centerMinimumWidth, "the footer needs \(footer.width) points")
    }

    @Test
    func `the item inspector never asks the window for more height`() {
        let home = TemporaryHome()
        let app = makeApp(home: home)
        app.showResults(sampleResults)
        app.overview.select(.derivedData)
        let size = minimumSize(of: ItemInspectorView(), app: app)
        #expect(size.height <= WindowLayout.minimumHeight, "needs \(size.height) points")
    }

    @Test
    func `the inspector docks only while the center keeps its minimum, and nothing is ever clipped`() {
        let gap = WindowLayout.gap
        #expect(WindowLayout.detailWidthWithInspector >= gap + WindowLayout.centerMinimumWidth + gap + WindowLayout
            .inspectorWidth + gap)
        #expect(WindowLayout.inspectorHideBelow > WindowLayout.detailWidthWithInspector)
        #expect(WindowLayout.inspectorShowFrom > WindowLayout.inspectorHideBelow)
        #expect(WindowLayout.minimumWidth == WindowLayout.sidebar.min + WindowLayout.dividers + gap + WindowLayout
            .centerMinimumWidth + gap)
        #expect(WindowLayout.minimumWidth < 900, "900 points must still show the sidebar and the center")
        #expect(WindowLayout.sidebar.ideal + WindowLayout.inspectorShowFrom < 1100, "1100 points shows all three")
    }

    @Test
    func `the sidebar gives way to the center as the window narrows, within its own limits`() {
        // The sidebar's inset from the window's edge, then the center in its gaps.
        let rest = WindowLayout.gap + WindowLayout.gap + WindowLayout.centerMinimumWidth + WindowLayout.gap
        // The screenshot's window: 686 points, the sidebar dragged to 298.
        #expect(WindowLayout.sidebarMaximum(forWindowWidth: 686) + rest <= 686)
        #expect(WindowLayout.sidebarMaximum(forWindowWidth: WindowLayout.minimumWidth) >= WindowLayout.sidebar.min)
        #expect(WindowLayout.sidebarMaximum(forWindowWidth: 1280) == WindowLayout.sidebar.max)
        #expect(WindowLayout.sidebarMaximum(forWindowWidth: 300) == WindowLayout.sidebar.min)
    }

    @Test
    func `the header's controls have room above them, and the inspector's first line shares their line`() {
        // Centered on the traffic lights' line, 26 points from the window's
        // top, the controls came within 2 to 4 points of the panel's edge.
        #expect(WindowLayout.controlInset >= 14)
        #expect(CenterHeaderView.rowHeight >= ChartStylePickerView.height)
        #expect(WindowLayout.controlInset + CenterHeaderView.rowHeight / 2 == WindowLayout.topRowLine)
        // The eyebrow's line is about 13 points.
        #expect(WindowLayout.inspectorTopPadding + 13 / 2 == WindowLayout.topRowLine)
        // The inset, the row and the status under it fit the header.
        #expect(WindowLayout.controlInset + CenterHeaderView.rowHeight + 16
            <= CenterHeaderView.height(sidebarHidden: false))
    }

    @Test
    func `with the sidebar hidden the title goes under the window's controls, and the controls after them`() {
        // The traffic lights and the sidebar's plain toggle end 124 points in.
        let controlsStart = WindowLayout.gap + CenterHeaderView.horizontalPadding + CenterHeaderView.insetWithoutSidebar
        #expect(controlsStart >= 124 + 12)
        // The title's line starts below the row, which is below the traffic
        // lights, centered 26 points down and 14 tall.
        #expect(WindowLayout.gap + WindowLayout.controlInset + CenterHeaderView.rowHeight >= 26 + 7)
        #expect(CenterHeaderView.height(sidebarHidden: true)
            == CenterHeaderView.height(sidebarHidden: false) + CenterHeaderView.titleLineHeight)
        // The controls drop their words by what the inset takes: in the
        // screenshot's 686-point window, with the center 670 wide, the
        // progress drops its text and Ring and Blocks keep theirs.
        let fit = CenterHeaderView.Fit(width: 670 - CenterHeaderView.insetWithoutSidebar)
        #expect(!fit.capsuleText && fit.pickerText)
    }

    @Test
    func `the ring shrinks with its card, and the table drops its bar first`() {
        #expect(RingChartView.diameter(forWidth: 800) == 240)
        #expect(RingChartView.diameter(forWidth: 376) < 200)
        #expect(RingChartView.diameter(forWidth: 100) == 150)
        #expect(!ItemsCardView.showsBar(forWidth: WindowLayout.centerMinimumWidth))
        #expect(ItemsCardView.showsBar(forWidth: 900))
    }
}

extension LayoutTests {
    @Test
    func `the worktrees screen fits the narrowest center column`() {
        let home = TemporaryHome()
        let app = makeApp(home: home, extras: sampleExtras)
        app.window.screen = .worktrees
        let size = minimumSize(of: WorktreesContentView(), app: app)
        #expect(size.width <= WindowLayout.centerMinimumWidth, "needs \(size.width) points")
    }

    @Test
    func `the worktree inspector never asks the window for more height`() {
        let home = TemporaryHome()
        let app = makeApp(home: home, extras: sampleExtras)
        app.window.screen = .worktrees
        for worktree in sampleWorktrees {
            app.worktrees.select(worktree)
            let size = minimumSize(of: WorktreeInspectorView(), app: app)
            #expect(size.height <= WindowLayout.minimumHeight, "\(worktree.name) needs \(size.height) points")
        }
    }

    @Test
    func `the Android Studio screens fit the narrowest center column`() {
        let home = TemporaryHome()
        let app = makeApp(home: home)
        app.scan.showListings(extras: nil, android: sampleAndroid)
        for (screen, size) in [
            (Screen.androidStudios, minimumSize(of: AndroidStudiosContentView(), app: app)),
            (.androidSDK, minimumSize(of: AndroidSDKContentView(), app: app)),
            (.gradleCaches, minimumSize(of: GradleCachesContentView(), app: app)),
        ] {
            #expect(size.width <= WindowLayout.centerMinimumWidth, "\(screen) needs \(size.width) points")
        }
    }

    @Test
    func `the Android inspector never asks the window for more height`() {
        let home = TemporaryHome()
        let app = makeApp(home: home)
        app.scan.showListings(extras: nil, android: sampleAndroid)
        for screen in [Screen.androidStudios, .androidSDK, .gradleCaches] {
            app.window.screen = screen
            let size = minimumSize(of: AndroidInspectorView(), app: app)
            #expect(size.height <= WindowLayout.minimumHeight, "\(screen) needs \(size.height) points")
        }
    }
}
