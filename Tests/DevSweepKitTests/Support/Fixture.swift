import Foundation

/// A file from the test target's Fixtures folder, a package resource.
struct Fixture {
    let text: String

    init(_ name: String) {
        let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")!
        self.text = must { try String(contentsOf: url, encoding: .utf8) }
    }

    var data: Data {
        Data(self.text.utf8)
    }
}
