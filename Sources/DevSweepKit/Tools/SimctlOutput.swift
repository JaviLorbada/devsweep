import Foundation

// What simctl prints as JSON, decoded once into typed values. Read leniently,
// as the bash script's JavaScript reads it: a runtime that isn't an object is
// left out, and a field of another type counts as missing.

/// `simctl runtime list -j`: each runtime with its id, in the order the JSON
/// lists them.
struct SimctlRuntimeList: Sendable {
    struct Runtime: Decodable, Sendable, SimctlUsage {
        let runtimeIdentifier: String?
        /// As JavaScript's `value || '?'` would print it, nil when it would
        /// print `?`.
        let version: String?
        let build: String?
        let sizeBytes: Double?
        let lastUsedAt: String?
        /// The image simctl mounts.
        let path: String?
        /// The download macOS keeps apart for a runtime it copied elsewhere.
        let parentImagePath: String?

        private enum Field: String, CodingKey {
            case runtimeIdentifier
            case version
            case build
            case sizeBytes
            case lastUsedAt
            case path
            case parentImagePath
        }

        init(from decoder: any Decoder) throws {
            let fields = try decoder.container(keyedBy: Field.self)
            self.runtimeIdentifier = fields.value(String.self, .runtimeIdentifier)
            self.version = fields.text(.version)
            self.build = fields.text(.build)
            self.sizeBytes = fields.value(Double.self, .sizeBytes)
            self.lastUsedAt = fields.value(String.self, .lastUsedAt)
            self.path = fields.value(String.self, .path)
            self.parentImagePath = fields.value(String.self, .parentImagePath)
        }
    }

    let runtimes: [(id: String, runtime: Runtime)]

    /// Empty when the JSON isn't an object of runtimes.
    init(_ data: Data) {
        guard let decoded = try? JSONDecoder().decode([String: Lossy<Runtime>].self, from: data) else {
            self.runtimes = []
            return
        }

        let order = JSONKeyOrder(data).topLevelKeys
        let ids = order.filter { decoded[$0] != nil } + decoded.keys.filter { !order.contains($0) }.sortedBytewise()
        self.runtimes = ids.compactMap { id in decoded[id]?.value.map { (id, $0) } }
    }
}

/// `simctl list devices -j`: the simulators under each runtime.
struct SimctlDeviceList: Sendable {
    struct Device: Decodable, Sendable, SimctlUsage {
        let udid: String?
        let name: String?
        let state: String?
        let dataPathSize: Double?
        let lastUsedAt: String?
        let isAvailable: Bool?

        private enum Field: String, CodingKey {
            case udid
            case name
            case state
            case dataPathSize
            case lastUsedAt
            case isAvailable
        }

        init(from decoder: any Decoder) throws {
            let fields = try decoder.container(keyedBy: Field.self)
            self.udid = fields.value(String.self, .udid)
            self.name = fields.value(String.self, .name)
            self.state = fields.value(String.self, .state)
            self.dataPathSize = fields.value(Double.self, .dataPathSize)
            self.lastUsedAt = fields.value(String.self, .lastUsedAt)
            self.isAvailable = fields.value(Bool.self, .isAvailable)
        }

        var sizeBytes: Double? {
            self.dataPathSize
        }
    }

    /// Each runtime's entries by its identifier, nil where one isn't a
    /// simulator: the runtimes count those too, as the script counts them.
    private let entries: [String: [Device?]]

    private struct Devices: Decodable {
        let devices: [String: Lossy<[Lossy<Device>]>]?
    }

    /// None when the JSON isn't the device list.
    init(_ data: Data) {
        let devices = (try? JSONDecoder().decode(Devices.self, from: data))?.devices ?? [:]
        self.entries = devices.compactMapValues { $0.value?.map(\.value) }
    }

    /// Simulators for the runtime with this identifier.
    func count(for runtimeIdentifier: String) -> Int {
        self.entries[runtimeIdentifier]?.count ?? 0
    }

    /// Every simulator, with its runtime's identifier.
    var devices: [(runtimeIdentifier: String, device: Device)] {
        self.entries.flatMap { identifier, entries in entries.compactMap { $0.map { (identifier, $0) } } }
    }
}

/// A value decoded when it can be, nil otherwise, so that one odd entry
/// doesn't lose the others.
struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) throws {
        self.value = try? Value(from: decoder)
    }
}

extension Lossy: Sendable where Value: Sendable {}

extension KeyedDecodingContainer {
    /// The field, nil when it is missing or of another type.
    fileprivate func value<T: Decodable>(_ type: T.Type, _ key: Key) -> T? {
        try? self.decodeIfPresent(type, forKey: key)
    }

    /// A string or a number as JavaScript's `value || '?'` prints it, nil
    /// when it would print `?`: empty, zero, missing or of another type.
    fileprivate func text(_ key: Key) -> String? {
        if let string = self.value(String.self, key) {
            return string.isEmpty ? nil : string
        }
        if let number = self.value(Double.self, key) {
            // NSNumber prints 18 as "18", as JavaScript does; String(18.0) is "18.0".
            // swiftlint:disable:next legacy_objc_type
            return number == 0 ? nil : NSNumber(value: number).stringValue
        }
        return nil
    }
}
