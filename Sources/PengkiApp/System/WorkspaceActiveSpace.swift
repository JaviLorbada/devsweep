import AppKit

/// The active Space as the workspace reports it, through its notification
/// center: the message it sends after each change.
@MainActor
final class WorkspaceActiveSpace: ActiveSpaceObserving {
    var onChange: (@MainActor () -> Void)?
    /// Set once the observer is in place, which needs `self`.
    private var observation: NotificationCenter.ObservationToken?

    init() {
        let workspace = NSWorkspace.shared
        self.observation = workspace.notificationCenter.addObserver(
            of: workspace,
            for: .activeSpaceDidChange,
        ) { [weak self] _ in
            await self?.changed()
        }
    }

    private func changed() {
        self.onChange?()
    }
}
