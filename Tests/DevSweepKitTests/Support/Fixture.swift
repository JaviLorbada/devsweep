import Foundation

/// A file from the test target's Fixtures folder, a package resource.
struct Fixture {
    let data: Data

    init(_ name: String) {
        let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")!
        self.data = FileManager.default.contents(atPath: url.path(percentEncoded: false))!
    }

    var text: String {
        String(decoding: self.data, as: UTF8.self)
    }
}
