/// Says when the active Space changes: the person switched desktops with
/// Control-arrow, a swipe or Mission Control, went to a full-screen app, or
/// chose an app on another desktop. Live, the workspace says so; tests
/// change the Space themselves, so none waits on the Mac's own.
@MainActor
protocol ActiveSpaceObserving: AnyObject {
    /// Called after each change.
    var onChange: (@MainActor () -> Void)? { get set }
}
