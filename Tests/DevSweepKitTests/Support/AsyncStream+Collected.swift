extension AsyncStream {
    /// Every element the stream yields, once it finishes.
    func collected() async -> [Element] {
        var elements: [Element] = []
        for await element in self {
            elements.append(element)
        }
        return elements
    }
}
