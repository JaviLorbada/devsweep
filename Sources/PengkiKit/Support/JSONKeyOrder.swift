import Foundation

/// A JSON object's keys in the order its text lists them, which
/// `JSONDecoder` doesn't keep.
struct JSONKeyOrder {
    /// The outermost object's keys.
    let topLevelKeys: [String]

    init(_ data: Data) {
        let bytes = [UInt8](data)
        var keys: [String] = []
        var depth = 0
        var index = 0
        var expectingKey = false
        while index < bytes.count {
            let byte = bytes[index]
            switch byte {
            case UInt8(ascii: "{"),
                 UInt8(ascii: "["):
                depth += 1
                expectingKey = byte == UInt8(ascii: "{") && depth == 1
            case UInt8(ascii: "}"),
                 UInt8(ascii: "]"):
                depth -= 1
            case UInt8(ascii: ","):
                expectingKey = depth == 1
            case UInt8(ascii: "\""):
                let start = index
                index += 1
                while index < bytes.count, bytes[index] != UInt8(ascii: "\"") {
                    if bytes[index] == UInt8(ascii: "\\") {
                        index += 1
                    }
                    index += 1
                }
                if expectingKey, depth == 1,
                   let key = try? JSONSerialization.jsonObject(
                       with: Data(bytes[start...min(index, bytes.count - 1)]),
                       options: .fragmentsAllowed,
                   ) as? String
                {
                    keys.append(key)
                }
                expectingKey = false
            default:
                break
            }
            index += 1
        }
        self.topLevelKeys = keys
    }
}
