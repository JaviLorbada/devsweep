import Foundation

/// A simulator runtime's identifier, such as
/// "com.apple.CoreSimulator.SimRuntime.iOS-27-2", read for its platform and
/// its version.
struct RuntimeIdentifier {
    /// The identifier after its last "SimRuntime.", split at its dashes.
    private let words: [Substring]

    init(_ identifier: String) {
        var rest = Substring(identifier)
        if let marker = identifier.range(of: "SimRuntime.", options: .backwards) {
            rest = identifier[marker.upperBound...]
        }
        self.words = rest.split(separator: "-", omittingEmptySubsequences: false)
    }

    /// "iOS"
    var platform: String {
        String(self.words.first ?? "")
    }

    /// "iOS 27.2", also from "…iOS-27-2-iPhone19-4", a runtime made for one
    /// device.
    var name: String {
        let version = self.words.dropFirst().prefix { !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }
        return version.isEmpty ? self.platform : "\(self.platform) \(version.joined(separator: "."))"
    }
}
