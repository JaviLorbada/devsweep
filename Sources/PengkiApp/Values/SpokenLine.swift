/// What VoiceOver says for a line of the inspector's lists: its name, then
/// its size, what the line says of it, and whether it is marked.
struct SpokenLine {
    let label: String
    let value: String

    /// `details` are the line's other words, such as "built 2026-10-19" or
    /// its folder, left out when empty; `marked` is nil for a line that
    /// can't be ticked.
    init(name: String, size: String, details: [String?], marked: Bool?) {
        let marks = marked.map { $0 ? "marked" : "not marked" }
        self.label = name
        self.value = ([size] + details + [marks]).compactMap(\.self).filter { !$0.isEmpty }.joined(separator: ", ")
    }
}
