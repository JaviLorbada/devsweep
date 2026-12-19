import AppKit
import Testing
@testable import PengkiApp

/// The live observer, on the workspace's message posted in this process
/// alone: no Space really changes.
@MainActor
@Suite("The active Space")
struct WorkspaceActiveSpaceTests {
    @Test(.timeLimit(.minutes(1)))
    func `the workspace's Space change message calls the handler`() async {
        let spaces = WorkspaceActiveSpace()
        let changes = AsyncStream<Void>.makeStream()
        spaces.onChange = {
            changes.continuation.yield()
        }
        let workspace = NSWorkspace.shared
        workspace.notificationCenter.post(NSWorkspace.ActiveSpaceDidChangeMessage(), subject: workspace)
        var received = changes.stream.makeAsyncIterator()
        #expect(await received.next() != nil)
    }
}
