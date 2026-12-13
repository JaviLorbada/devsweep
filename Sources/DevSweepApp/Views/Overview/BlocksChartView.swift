import AppKit
import DevSweepKit
import SwiftUI

/// The live items as a squarified treemap, with the total and the families
/// beside it. Cells slide into place as items are measured and cleaned.
struct BlocksChartView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    let contrast: ChartContrast

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(SizeText.of(kilobytes: self.scan.tally.reclaimableKilobytes))
                        .font(.largeTitle.weight(.bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(
                        self.scan.isScanning
                            ? (self.scan.tally.showsPrevious ? "updating" : "found so far")
                            : "reclaimable",
                    )
                    .font(.callout)
                    .foregroundStyle(.muted)
                }
                // Read together: "307.2 GB, reclaimable".
                .accessibilityElement(children: .combine)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Family.allCases) { family in
                        Button {
                            self.overview.pick(family)
                        } label: {
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 2).fill(Palette.color(family)).frame(width: 8, height: 8)
                                Text(family.name).lineLimit(1).truncationMode(.tail)
                                Spacer(minLength: 4)
                                Text(
                                    self.scan
                                        .tally
                                        .measuredKilobytes(of: family)
                                        .map { SizeText.of(kilobytes: $0) } ?? "–",
                                )
                                .foregroundStyle(.muted)
                                .monospacedDigit()
                            }
                            .font(.callout)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(width: 150)

            GeometryReader { proxy in
                TreemapCellsView(size: proxy.size, contrast: self.contrast)
            }
        }
    }

    /// The gap around each cell.
    static let cellInset: CGFloat = 1.5
    /// The space between a cell's edge and its label.
    static let labelPadding = (horizontal: CGFloat(9), vertical: CGFloat(7))

    /// What a cell's label holds.
    enum CellLabel {
        /// The name over the size.
        case nameAndSize
        /// The name alone, in a cell too low for two lines.
        case name
    }

    /// The label a cell of `size` points has room for inside the padding,
    /// measured in the fonts the label uses: the name over the size, the name
    /// alone where two lines don't fit the height, or none. The name fits
    /// when its first four letters do (or all of a shorter one).
    static func label(for size: CGSize, name: String, sizeText: String) -> CellLabel? {
        let nameFont = NSFont.systemFont(
            ofSize: NSFont.preferredFont(forTextStyle: .callout).pointSize,
            weight: .semibold,
        )
        let sizeFont = NSFont.monospacedDigitSystemFont(
            ofSize: NSFont.preferredFont(forTextStyle: .caption1).pointSize,
            weight: .regular,
        )
        let shortest = name.count <= 4 ? name : name.prefix(4) + "…"
        let nameWidth = Self.width(of: shortest, in: nameFont)
        let width = size.width - 2 * self.labelPadding.horizontal
        let height = size.height - 2 * self.labelPadding.vertical
        let nameLine = Self.lineHeight(of: nameFont)
        if height >= nameLine + Self.lineHeight(of: sizeFont) {
            return width >= max(nameWidth, Self.width(of: sizeText, in: sizeFont)) ? .nameAndSize : nil
        }
        return height >= nameLine && width >= nameWidth ? .name : nil
    }

    private static func width(of text: String, in font: NSFont) -> CGFloat {
        ceil(NSAttributedString(string: text, attributes: [.font: font]).size().width)
    }

    private static func lineHeight(of font: NSFont) -> CGFloat {
        ceil(font.ascender - font.descender + font.leading)
    }

    /// The cells as drawn, each inset by the gap. A cell too thin to hold
    /// the gap has no frame to draw (inset, it would be CGRect.null and land
    /// far from the chart), so it is left out.
    static func drawnCells<ID>(_ cells: [Treemap.Cell<ID>]) -> [Treemap.Cell<ID>] {
        cells.compactMap { cell in
            var drawn = cell
            drawn.frame = cell.frame.insetBy(dx: Self.cellInset, dy: Self.cellInset)
            guard !drawn.frame.isNull, drawn.frame.width >= 1, drawn.frame.height >= 1 else {
                return nil
            }

            return drawn
        }
    }
}

private struct TreemapCellsView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    let size: CGSize
    let contrast: ChartContrast

    var body: some View {
        let rows = self.scan.tally.ordered.filter { row in
            row.isLive || row.isCounting || (row.showsPrevious && row.shownKilobytes > 0)
        }
        // Small items are drawn larger so they stay visible (`ChartScale`).
        let shares = ChartScale.shares(rows.map { Double($0.shownKilobytes) })
        let cells = Treemap.squarify(zip(rows, shares).map { (id: $0.item, weight: $1) }, in: self.size)
        ZStack(alignment: .topLeading) {
            if cells.isEmpty {
                RoundedRectangle(cornerRadius: 6)
                    .fill(self.contrast.placeholder)
                    .overlay {
                        Text(self.scan.isScanning ? "Measuring…" : "Nothing to clean")
                            .foregroundStyle(.muted)
                    }
            }
            ForEach(BlocksChartView.drawnCells(cells), id: \.id) { cell in
                if let row = scan.rows[cell.id] {
                    TreemapCellView(
                        row: row,
                        frame: cell.frame,
                        selected: self.overview.selection == cell.id,
                        contrast: self.contrast,
                    )
                }
            }
        }
        .frame(width: self.size.width, height: self.size.height, alignment: .topLeading)
        // One group VoiceOver can skip, its blocks read largest first rather
        // than by where the treemap puts them.
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Items by size")
        .animation(Motion.animation(.easeInOut(duration: 0.4)), value: cells.map(\.frame))
    }
}

private struct TreemapCellView: View {
    @Environment(OverviewViewModel.self) private var overview
    let row: ScanRow
    let frame: CGRect
    let selected: Bool
    let contrast: ChartContrast

    var body: some View {
        let color = Palette.color(self.row.item)
        let size = SizeText.of(kilobytes: self.row.shownKilobytes)
        let label = BlocksChartView.label(for: self.frame.size, name: self.row.item.shortName, sizeText: size)
        Button {
            self.overview.select(self.row.item)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                if label != nil {
                    Text(self.row.item.shortName)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                }
                if label == .nameAndSize {
                    Spacer(minLength: 0)
                    Text(size)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.muted)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, BlocksChartView.labelPadding.horizontal)
            .padding(.vertical, BlocksChartView.labelPadding.vertical)
            .frame(width: max(self.frame.width, 0), height: max(self.frame.height, 0), alignment: .topLeading)
            .background(color.opacity(self.selected ? 0.55 : 0.3), in: RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6).strokeBorder(
                    self.contrast.blockEdge(self.row.item, selected: self.selected),
                    lineWidth: self.contrast.blockEdgeWidth,
                ),
            )
            .opacity(self.row.isLive ? 1 : self.contrast.pending)
            .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .help(
            "\(self.row.item.name), "
                + "\(SizeText.of(kilobytes: self.row.shownKilobytes))\(self.row.showsPrevious ? ", last scan" : "")",
        )
        .accessibilityLabel(
            "\(self.row.item.name), "
                + "\(SizeText.of(kilobytes: self.row.shownKilobytes))\(self.row.showsPrevious ? ", last scan" : "")",
        )
        .accessibilityAddTraits(self.selected ? .isSelected : [])
        .accessibilitySortPriority(Double(self.row.shownKilobytes))
        .offset(x: self.frame.minX, y: self.frame.minY)
        .transition(.opacity.combined(with: .scale(scale: 0.9)))
    }
}
