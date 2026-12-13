import Foundation

/// A file from the test target's Fixtures folder, a package resource.
struct Fixture {
    let data: Data

    init(_ name: String) {
        guard let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures"),
              let data = FileManager.default.contents(atPath: url.path(percentEncoded: false))
        else {
            preconditionFailure("no fixture named \(name) in Fixtures")
        }

        self.data = data
    }

    var text: String {
        String(decoding: self.data, as: UTF8.self)
    }
}
