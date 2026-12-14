import Foundation

/// A `key=value` file: the SDK's `source.properties` and an emulator's
/// `config.ini`. Empty when the file can't be read.
struct Properties {
    private let values: [String: String]

    init(_ path: String) {
        guard let data = FileManager.default.contents(atPath: path),
              let text = String(data: data, encoding: .utf8)
        else {
            self.values = [:]
            return
        }

        var values: [String: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            guard !line.hasPrefix("#"), let equals = line.firstIndex(of: "=") else {
                continue
            }

            let key = line[..<equals].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
            if !key.isEmpty, values[key] == nil {
                values[key] = value
            }
        }
        self.values = values
    }

    /// The key's first value.
    subscript(key: String) -> String? {
        self.values[key]
    }
}
