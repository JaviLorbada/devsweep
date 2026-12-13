import DevSweepKit
import SwiftUI

/// The eleven items, largest first: mark, color, name, a proportional bar,
/// size and what can be done with it.
struct ItemsCardView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    @Environment(MarksModel.self) private var marks
    @Environment(CleaningModel.self) private var cleaning
    @Environment(KeptFoldersViewModel.self) private var kept
    let contrast: ChartContrast

    /// The bar is the first column to go when the center column narrows.
    static func showsBar(forWidth width: CGFloat) -> Bool { width >= 600 }

    static let headerHeight: CGFloat = 34
    static let rowHeight: CGFloat = 33
    /// The line under a row that holds a kept folder.
    static let warningHeight: CGFloat = 20

    /// Sized from the width it is given (its height is fixed by its rows), so
    /// its minimum never follows the width it last had.
    var body: some View {
        let rows = self.scan.tally.ordered
        GeometryReader { proxy in
            self.table(rows: rows, showsBar: Self.showsBar(forWidth: proxy.size.width))
        }
        .frame(
            height: Self.headerHeight + CGFloat(rows.count) * Self.rowHeight
                + CGFloat(rows.count { self.kept.warning(for: $0.item) != nil }) * Self.warningHeight,
        )
        .card()
        // The last row's selection follows the card's corners.
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func table(rows: [ScanRow], showsBar: Bool) -> some View {
        let largest = Double(max(rows.map(\.shownKilobytes).max() ?? 1, 1))
        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("Items").fontWeight(.semibold).layoutPriority(1).accessibilityAddTraits(.isHeader)
                Text(self.note)
                    .font(.callout)
                    .foregroundStyle(.muted)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Button("Mark all") {
                    self.marks.markAll()
                }
                Button("Mark none") {
                    self.marks.markNone()
                }
            }
            .buttonStyle(.link)
            .font(.callout)
            .padding(.horizontal, 14)
            .frame(height: Self.headerHeight)

            ForEach(rows) { row in
                Divider().opacity(0.6)
                ItemRowView(
                    row: row,
                    largest: largest,
                    marked: row.isLive && self.marks.marked.contains(row.item),
                    canClean: row.isLive && !self.scan.isScanning && !self.scan.isCleaning,
                    contrast: self.contrast,
                    showsBar: showsBar,
                    clean: { self.clean(row.item) },
                )
            }
        }
    }

    /// What a row's Clean does: shows the item and asks to clean it.
    private func clean(_ item: Item) {
        self.overview.select(item)
        Task {
            await self.cleaning.requestClean([item])
        }
    }

    private var note: String {
        let count = self.scan.scanOrder.count
        return self.scan.isScanning
            ? "\(self.scan.tally.measuredCount) of \(count) measured, largest first"
            : "\(count), largest first"
    }
}

/// One item: its mark, name, bar, size and action. For the keyboard it is
/// one stop, as a table row is: focusing it selects it, and Space marks it.
struct ItemRowView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(MarksModel.self) private var marks
    @Environment(KeptFoldersViewModel.self) private var kept
    @Environment(\.appearsActive) private var appearsActive
    @FocusState private var focused: Bool
    let row: ScanRow
    let largest: Double
    /// Whether it is ticked; never while it has nothing to clean.
    let marked: Bool
    let canClean: Bool
    let contrast: ChartContrast
    var showsBar = true
    let clean: () -> Void

    var body: some View {
        let selected = self.overview.selection == self.row.item
        // On the selection color, marks turn white like a table's icons, or a
        // dark blue item would vanish on it.
        let emphasized = selected && self.appearsActive
        let warning = self.kept.warning(for: self.row.item)
        let spoken = SpokenRow(self.row, marked: self.marked, warning: warning)
        VStack(alignment: .leading, spacing: 0) {
            self.columns(emphasized: emphasized)
                .frame(height: 32)
            if let warning {
                self.warningLine(warning, emphasized: emphasized)
            }
        }
        .padding(.horizontal, 14)
        .tableRowSelection(selected)
        .contentShape(Rectangle())
        .onTapGesture { self.overview.select(self.row.item) }
        .keyboardStop { self.marks.toggle(self.row.item) }
        // As in a table, the selected row's highlight shows the focus, so no
        // ring, which a click would draw too.
        .focusEffectDisabled()
        .focused(self.$focused)
        .onChange(of: self.focused) { _, focused in
            if focused {
                self.overview.select(self.row.item)
            }
        }
        // For VoiceOver too it is one element, as a table row is: pressing
        // it selects it, and marking and cleaning are its actions.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken.label)
        .accessibilityValue(spoken.value)
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityAction {
            self.overview.select(self.row.item)
        }
        // VoiceOver lists the last first: Mark, then Clean.
        .accessibilityActions {
            if self.canClean {
                Button("Clean", action: self.clean)
            }
            if self.row.isLive {
                Button(self.marked ? "Unmark" : "Mark") {
                    self.marks.toggle(self.row.item)
                }
            }
        }
        .animation(Motion.animation(.easeInOut(duration: 0.4)), value: self.row.kilobytes)
    }

    /// The mark, the color, the name, the bar, the size and what can be done.
    private func columns(emphasized: Bool) -> some View {
        HStack(spacing: 12) {
            Toggle("Mark \(self.row.item.name) for cleaning", isOn: Binding(
                get: { self.marked },
                set: { self.marks.setMarked(self.row.item, $0) },
            ))
            .toggleStyle(.checkbox)
            .labelsHidden()
            .disabled(!self.row.isLive)
            // The row is the stop, and Space ticks it.
            .focusable(false)

            DotView(color: emphasized ? .white : Palette.color(self.row.item))

            Button {
                self.overview.select(self.row.item)
            } label: {
                HStack(spacing: 0) {
                    // The family shows whole or not at all: cut down beside a
                    // long name in a narrow window, it was a stray letter.
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            self.name
                            Text(self.row.item.family.name)
                                .font(.caption)
                                .foregroundStyle(.muted)
                                .lineLimit(1)
                        }
                        self.name
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // The row is the stop, and focusing it selects it.
            .focusable(false)

            if self.showsBar {
                ThinBarView(
                    fraction: Double(self.row.state == .cleaning ? self.row.leftKilobytes : self.row.shownKilobytes)
                        / self.largest,
                    color: emphasized ? .white : self.barColor,
                )
                .frame(width: 120)
            }

            Text(self.sizeText)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(self.row.isLive ? AnyShapeStyle(.primary) : AnyShapeStyle(.muted))
                .help(self.row.showsPrevious ? "From the last scan" : "")
                .lineLimit(1)
                .frame(width: 64, alignment: .trailing)
                .contentTransition(.numericText())

            RowActionView(row: self.row, canClean: self.canClean, clean: self.clean)
                .frame(width: 84)
        }
    }

    /// Under the name, in yellow: a folder of it holds a git repository.
    private func warningLine(_ warning: String, emphasized: Bool) -> some View {
        HStack(spacing: 6) {
            // A dark mark on the yellow, as a caution sign, in either appearance.
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.black, .yellow)
                .accessibilityHidden(true)
            Text(warning)
                .foregroundStyle(emphasized ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(.caption)
        // Under the name: past the mark, the color and their gaps.
        .padding(.leading, 48)
        .frame(height: ItemsCardView.warningHeight, alignment: .top)
    }

    private var name: some View {
        Text(self.row.result?.label ?? self.row.item.name)
            .fontWeight(.medium)
            .lineLimit(1)
    }

    private var barColor: Color {
        switch self.row.state {
        case .cleaned,
             .cleaning:
            self.contrast.cleaned
        case .measuring:
            Palette.color(self.row.item).opacity(self.contrast.measuring)
        case .waiting,
             .notMeasured:
            Palette.color(self.row.item).opacity(self.contrast.lastScan)
        case .measured:
            Palette.color(self.row.item)
        }
    }

    private var sizeText: String {
        switch self.row.state {
        case .waiting:
            self.row.showsPrevious && self.row.shownKilobytes > 0
                ? SizeText.of(kilobytes: self.row.shownKilobytes)
                : ""
        case .notMeasured:
            ""
        case .measuring:
            self.row.progressBytes > 0 ? SizeText.of(bytes: self.row.progressBytes) : ""
        case .cleaning:
            SizeText.of(kilobytes: self.row.leftKilobytes)
        case .cleaned:
            SizeText.of(kilobytes: self.row.kilobytes)
        case .measured:
            if !self.row.sizeKnown, self.row.kilobytes == 0 {
                "Unknown"
            } else if self.row.result?.isEmpty ?? true {
                "none"
            } else {
                SizeText.of(kilobytes: self.row.kilobytes)
            }
        }
    }
}

/// The trailing cell of a row: what can be done now, or what is happening.
struct RowActionView: View {
    let row: ScanRow
    let canClean: Bool
    let clean: () -> Void

    var body: some View {
        switch self.row.state {
        case .waiting:
            Text("Waiting").font(.caption).foregroundStyle(.muted)
        case .measuring:
            PulsingView { Text("Measuring").font(.caption).foregroundStyle(.muted) }
        case .notMeasured:
            Text("Not measured").font(.caption).foregroundStyle(.muted)
        case .cleaning:
            if let progress = self.row.cleaningProgress {
                ProgressView(value: progress).progressViewStyle(.circular).controlSize(.small)
            } else {
                ProgressView().controlSize(.small)
            }
        case .cleaned:
            Text(self.row.canPutBack ? "In Trash" : "Deleted")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.green)
        case .measured:
            if self.row.isLive {
                Button("Clean", action: self.clean)
                    .controlSize(.small)
                    .rowControl()
                    .disabled(!self.canClean)
                    // The row is the stop: mark it and press Return, or use
                    // the inspector's Clean.
                    .focusable(false)
            }
        }
    }
}

/// Fades its content in and out while it is shown.
struct PulsingView<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder let content: Content

    var body: some View {
        if self.reduceMotion {
            self.content
        } else {
            PhaseAnimator([0.35, 1.0]) { opacity in
                self.content.opacity(opacity)
            } animation: { _ in
                .easeInOut(duration: 0.6)
            }
        }
    }
}
