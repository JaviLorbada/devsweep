import DevSweepKit

/// What the Simulators screen says under its title: what the simulators
/// take, and what the ones flagged after `staleDays` among them hold.
struct SimulatorsSubtitle {
    /// Nil until a scan lists them.
    let simulators: [Simulator]?
    let staleDays: Int
    let isLoading: Bool

    var text: String {
        guard let simulators = self.simulators else {
            return self.isLoading ? "Listing simulators" : ""
        }

        let count = simulators.count == 1 ? "1 simulator" : "\(simulators.count) simulators"
        let total = SizeText.of(kilobytes: simulators.reduce(0) { $0 + $1.kilobytes })
        let stale = simulators.filter { $0.flagReason(staleDays: self.staleDays) != nil }
        let staleSize = SizeText.of(kilobytes: stale.reduce(0) { $0 + $1.kilobytes })
        let unused = "unused for \(self.staleDays) days"
        let held = switch stale.count {
        case 0:
            ""
        case 1:
            "; the one \(unused) holds \(staleSize)"
        default:
            "; the \(stale.count) \(unused) hold \(staleSize)"
        }
        return "\(total) in \(count)\(held). \(ProductInfo.name) never removes these on its own."
    }
}
