import DevSweepKit
import SwiftUI

// The simulator runtimes screen. Runtimes can be removed one at a time,
// through simctl, after a confirmation showing the exact command.

struct SimulatorRuntimesView: View {
    var body: some View {
        ScrollView { RuntimesContentView() }
    }
}

/// Runtimes, then the installed Xcodes, as on the Extras board.
struct RuntimesContentView: View {
    @Environment(RuntimesViewModel.self) private var runtimes
    @Environment(ScanModel.self) private var scan

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ExtrasCardView(
                title: "Runtimes",
                note: "flagged after \(self.runtimes.staleDays) days unused or with no simulators",
                rowCount: self.scan.extras?.runtimes.count ?? 0,
            ) {
                if let runtimes = scan.extras?.runtimes, !runtimes.isEmpty {
                    let largest = Double(runtimes.map(\.kilobytes).max() ?? 1)
                    ForEach(runtimes) { runtime in
                        Divider().opacity(0.6)
                        RuntimeRowView(runtime: runtime, largest: largest)
                    }
                } else {
                    EmptyExtrasRowView(
                        text: self.scan
                            .isLoadingExtras ? "Listing runtimes…" : "No simulator runtimes found.",
                    )
                }
            }
            XcodesCardView()
            ArchivesNoteView()
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }
}

private struct RuntimeRowView: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(RuntimesViewModel.self) private var runtimes
    @Environment(\.extrasColumns) private var columns
    let runtime: SimulatorRuntime
    let largest: Double

    var body: some View {
        let reason = self.runtime.flagReason(staleDays: self.runtimes.staleDays)
        let selected = self.window.screen == .simulatorRuntimes && self.runtimes.current?.id == self.runtime.id
        let tint: Color = reason == nil ? .secondary.opacity(0.6) : .orange
        HStack(spacing: 12) {
            DotView(color: tint)
            // Everything here can shrink: the badge or count gives way first,
            // then the title truncates.
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(self.runtime.title).fontWeight(.medium).lineLimit(1).layoutPriority(2)
                if let reason {
                    BadgeView(
                        text: RuntimeWords.badge(self.runtime, staleDays: self.runtimes.staleDays),
                        color: .orange,
                    )
                    .help(reason)
                } else {
                    Text(self.runtime.simulatorCount == 1 ? "1 simulator" : "\(self.runtime.simulatorCount) simulators")
                        .font(.caption)
                        .foregroundStyle(.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if self.columns.showsDate {
                Text(self.runtime.lastUsedDay.map { "used \($0)" } ?? "never used")
                    .font(.callout)
                    .foregroundStyle(.muted)
                    .lineLimit(1)
                    .frame(width: 120, alignment: .leading)
            }
            if self.columns.showsBar {
                ThinBarView(fraction: Double(self.runtime.kilobytes) / max(self.largest, 1), color: tint)
                    .frame(width: 100)
            }
            Text(SizeText.of(kilobytes: self.runtime.kilobytes))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 64, alignment: .trailing)
                .help(RuntimeWords.parts(self.runtime) ?? "")
            Group {
                if reason == nil {
                    Color.clear
                } else if self.columns == .compact {
                    Button("Remove Runtime", systemImage: "trash") {
                        self.runtimes.askToRemove(self.runtime)
                    }
                    .labelStyle(.iconOnly)
                    .help("Remove Runtime")
                } else {
                    Button("Remove Runtime") {
                        self.runtimes.askToRemove(self.runtime)
                    }
                }
            }
            .controlSize(.small)
            .rowControl()
            .frame(width: self.columns == .compact ? 28 : 118)
        }
        .selectableRow(
            selected: selected,
            label: "\(self.runtime.title), \(SizeText.of(kilobytes: self.runtime.kilobytes))"
                + (reason.map { ", \($0)" } ?? ""),
        ) {
            self.runtimes.select(self.runtime)
        }
    }
}

// MARK: The inspector

struct RuntimeInspectorView: View {
    @Environment(RuntimesViewModel.self) private var runtimes
    @Environment(ScanModel.self) private var scan

    var body: some View {
        if let runtime = runtimes.current {
            // Scrolls, so the column never asks the window for the height of
            // its text: at a small width that would be thousands of points.
            ScrollView {
                RuntimeDetailsView(runtime: runtime)
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .safeAreaBar(edge: .bottom) {
                Button("Remove Runtime") { self.runtimes.removal.ask(runtime) }
                    .buttonStyle(.prominentAction)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
                    .padding(18)
            }
        } else {
            ContentUnavailableView(
                "No runtime",
                systemImage: "iphone",
                description: Text(
                    self.scan
                        .isLoadingExtras ? "Listing runtimes…" : "No simulator runtimes found.",
                ),
            )
        }
    }
}

/// What the inspector says about one runtime.
struct RuntimeDetailsView: View {
    @Environment(RuntimesViewModel.self) private var runtimes
    let runtime: SimulatorRuntime

    var body: some View {
        let reason = self.runtime.flagReason(staleDays: self.runtimes.staleDays)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                DotView(color: reason == nil ? .secondary.opacity(0.6) : .orange)
                EyebrowView(text: "Simulator runtime")
            }
            Text(self.runtime.title).font(.title3.weight(.semibold))
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(SizeText.of(kilobytes: self.runtime.kilobytes))
                    .font(.largeTitle.weight(.bold))
                    .monospacedDigit()
                Text(reason == nil ? "in use" : "looks unused")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(reason == nil ? AnyShapeStyle(.muted) : AnyShapeStyle(.orange))
            }
            InspectorSectionView(reason == nil ? "Usage" : "Why it is flagged") {
                Text(RuntimeWords.usage(self.runtime, staleDays: self.runtimes.staleDays))
            }
            if let size = RuntimeWords.size(self.runtime) {
                InspectorSectionView("Size") { Text(size) }
            }
            InspectorSectionView("What happens") {
                Text(RuntimeWords.whatHappens(self.runtime))
            }
            InspectorSectionView("Runs") {
                Text(self.runtime.removalCommand)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, WindowLayout.inspectorTopPadding)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: Removing a runtime

/// The confirmation before removing a runtime, showing the exact command.
struct RemoveRuntimeSheetView: View {
    @Environment(RuntimesViewModel.self) private var runtimes
    @Environment(\.dismiss) private var dismiss
    let runtime: SimulatorRuntime

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Remove \(self.runtime.title)?")
                .font(.title3.weight(.semibold))
            Text(
                "This frees \(SizeText.of(kilobytes: self.runtime.kilobytes)). "
                    + "\(RuntimeWords.whatHappens(self.runtime))",
            )
            .foregroundStyle(.muted)
            .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 5) {
                EyebrowView(text: "Runs")
                Text(self.runtime.removalCommand)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 8))
            }
            if let error = runtimes.removal.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if self.runtimes.removal.isRemoving {
                    ProgressView().controlSize(.small)
                    Text("Removing…").foregroundStyle(.muted)
                }
                Spacer()
                Button("Cancel", role: .cancel) {
                    self.runtimes.removal.clearError()
                    self.dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Remove Runtime", role: .destructive) {
                    Task {
                        await self.runtimes.remove(self.runtime)
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(self.runtimes.removal.isRemoving)
            }
        }
        .padding(20)
        .frame(width: 460)
        .interactiveDismissDisabled(self.runtimes.removal.isRemoving)
    }
}

enum RuntimeWords {
    /// "144 days unused, no simulators": the flag, short enough for a badge.
    static func badge(_ runtime: SimulatorRuntime, staleDays: Int) -> String {
        var parts: [String] = []
        if let days = runtime.daysSinceUsed, days >= staleDays {
            parts.append("\(days) days unused")
        }
        if runtime.simulatorCount == 0 {
            parts.append("no simulators")
        }
        return parts.joined(separator: ", ")
    }

    /// Why it is flagged, or how it is used.
    static func usage(_ runtime: SimulatorRuntime, staleDays: Int) -> String {
        var sentence: String
        if let day = runtime.lastUsedDay {
            sentence = "Last used on \(day)"
            if let days = runtime.daysSinceUsed, days > 0 {
                sentence += days == 1 ? ", 1 day ago" : ", \(days) days ago"
            }
        } else {
            sentence = "Never used"
        }
        switch runtime.simulatorCount {
        case 0:
            sentence += ", and no simulator uses it any more."
        case 1:
            sentence += ". 1 simulator uses it."
        default:
            sentence += ". \(runtime.simulatorCount) simulators use it."
        }
        return sentence
    }

    /// "8.2 GB runtime and 9.1 GB download", for a runtime with a download of
    /// its own; nil for one without.
    static func parts(_ runtime: SimulatorRuntime) -> String? {
        guard let download = runtime.downloadKilobytes else {
            return nil
        }

        return "\(SizeText.of(kilobytes: runtime.kilobytes - download)) runtime and "
            + "\(SizeText.of(kilobytes: download)) download"
    }

    /// What its size is made of, for a runtime with a download of its own;
    /// nil for one without.
    static func size(_ runtime: SimulatorRuntime) -> String? {
        guard let download = runtime.downloadKilobytes else {
            return nil
        }

        return "\(SizeText.of(kilobytes: runtime.kilobytes - download)) is the runtime, and "
            + "\(SizeText.of(kilobytes: download)) a download macOS keeps for it in /System/Library/AssetsV2, "
            + "which simctl leaves out of its size. Removing the runtime removes both."
    }

    static func whatHappens(_ runtime: SimulatorRuntime) -> String {
        var text = "The runtime is removed through Xcode's own tool, after you confirm. "
            + "Any simulator for \(runtime.platform) \(runtime.version) you create later downloads it again from "
            + "Xcode, Settings, Components."
        if runtime.simulatorCount > 0 {
            text += runtime.simulatorCount == 1
                ? " The simulator that uses it stops working until then."
                : " The \(runtime.simulatorCount) simulators that use it stop working until then."
        }
        return text
    }
}
