import Testing

@MainActor
struct ConditionTests {
    @Test(.timeLimit(.minutes(1)))
    func `a condition that never holds records an issue once its time is up`() async {
        await withKnownIssue {
            await Condition { false }.met(within: .milliseconds(100))
        }
    }
}
