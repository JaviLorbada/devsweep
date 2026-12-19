extension AsyncStream where Element: Sendable {
    /// Listens from a task that's cancelled at once, as a caller that stops
    /// listening would, and waits for the task to end.
    func stopListening() async {
        let listening = Task {
            await self.collected()
        }
        listening.cancel()
        _ = await listening.value
    }
}
