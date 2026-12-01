import DevSweepKit
import SwiftUI

/// What the inspector says about one simulator.
struct SimulatorDetailsView: View {
    let simulator: Simulator
    let staleDays: Int

    var body: some View {
        let flagged = self.simulator.badge(staleDays: self.staleDays) != nil
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                DotView(color: flagged ? .orange : .secondary.opacity(0.6))
                EyebrowView(text: self.simulator.deviceSet.kind)
            }
            Text(self.simulator.name).font(.title3.weight(.semibold))
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(SizeText.of(kilobytes: self.simulator.kilobytes))
                    .font(.largeTitle.weight(.bold))
                    .monospacedDigit()
                Text(self.simulator.status(staleDays: self.staleDays))
                    .font(.callout.weight(.medium))
                    .foregroundStyle(flagged ? AnyShapeStyle(.orange) : AnyShapeStyle(.muted))
            }
            InspectorSectionView("Runtime") { Text(self.simulator.runtime) }
            if !self.simulator.isAvailable {
                InspectorSectionView("What happens") { Text(self.simulator.deviceSet.whatHappensWithoutRuntime) }
            }
            InspectorSectionView(self.simulator.usageHeading(staleDays: self.staleDays)) {
                Text(self.simulator.usage)
            }
            InspectorSectionView("Size") { Text(self.simulator.sizeExplanation) }
            InspectorSectionView("Where it comes from") { Text(self.simulator.deviceSet.origin) }
            InspectorSectionView("UDID") {
                Text(self.simulator.id)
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
