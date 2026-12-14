import DevSweepKit
import SwiftUI

struct OverviewView: View {
    @Environment(WindowViewModel.self) private var window

    var body: some View {
        // The footer is a bar the items scroll under, softened by the scroll
        // edge effect, like the header above.
        ScrollView {
            OverviewContentView()
        }
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .safeAreaBar(edge: .bottom) {
            OverviewFooterView()
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, WindowLayout.controlInset)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    self.window.overviewFooterMeasured(height)
                }
        }
        .animation(Motion.animation(.easeInOut(duration: 0.4)), value: self.window.chartStyle)
    }
}

/// The chart card, the items and any notes from the scan.
struct OverviewContentView: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(ScanModel.self) private var scan
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    var body: some View {
        let contrast = ChartContrast(self.colorSchemeContrast)
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Group {
                    switch self.window.chartStyle {
                    case .ring:
                        RingChartView(contrast: contrast)
                    case .blocks:
                        BlocksChartView(contrast: contrast)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, minHeight: 280, maxHeight: 280)
                .card()

                Text("Small items are drawn larger so they stay visible.")
                    .font(.caption)
                    .foregroundStyle(.muted)
                    .padding(.horizontal, 4)
            }

            ItemsCardView(contrast: contrast)

            if !self.scan.warnings.isEmpty {
                WarningsNoteView(warnings: self.scan.warnings)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }
}

/// Things the scan skipped and why, in the script's words, in yellow so
/// they aren't missed.
struct WarningsNoteView: View {
    let warnings: [String]
    @State private var expanded = false // swiftlint:disable:this unused_declaration - used as $expanded

    var body: some View {
        DisclosureGroup(isExpanded: self.$expanded) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(self.warnings.enumerated()), id: \.offset) { _, warning in
                    Text(warning).font(.caption).textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        } label: {
            Label {
                Text(self.warnings.count == 1 ? "1 note from the scan" : "\(self.warnings.count) notes from the scan")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.black, .yellow)
            }
            .font(.callout)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.yellow.opacity(0.5)))
    }
}

/// The Trash toggle, what is marked, and the button that cleans it.
struct OverviewFooterView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    @Environment(MarksModel.self) private var marks
    @Environment(CleaningModel.self) private var cleaning

    var body: some View {
        GeometryReader { proxy in
            self.bar(wide: proxy.size.width >= 640)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(height: 32)
    }

    private func bar(wide: Bool) -> some View {
        @Bindable var cleaning = self.cleaning
        return HStack(spacing: 14) {
            Toggle(wide ? "Move to Trash, so anything can be put back" : "Move to Trash", isOn: $cleaning.moveToTrash)
                .toggleStyle(.checkbox)
                .font(.callout)
                .foregroundStyle(.muted)
                .lineLimit(1)
                .help("Off deletes for good, after asking")
            Spacer(minLength: 0)
            Text(
                self.marks.markedRows.isEmpty
                    ? "Nothing marked"
                    : "\(self.marks.markedRows.count) marked, \(SizeText.of(kilobytes: self.marks.markedKilobytes))",
            )
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(.muted)
            .lineLimit(1)
            .contentTransition(.numericText())
            Button(
                self.marks.markedRows.isEmpty
                    ? "Clean marked"
                    : "Clean \(SizeText.of(kilobytes: self.marks.markedKilobytes))",
            ) {
                Task {
                    await self.overview.clean(self.marks.markedRows.map(\.item))
                }
            }
            .buttonStyle(.prominentAction)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(self.marks.markedRows.isEmpty || self.scan.isScanning || self.scan.isCleaning)
            .layoutPriority(1)
        }
    }
}
