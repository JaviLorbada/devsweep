/// The screen the window shows, showing another, and opening the window on
/// one from outside it.
///
/// `WindowViewModel` conforms. `OverviewViewModel` shows the overview when a
/// family is picked; `AndroidViewModel` reads which Android screen shows;
/// `ScanIntent` opens the window on the overview. `Sendable` because an
/// App Intent, which isn't on the main actor, keeps it.
@MainActor
protocol Navigation: AnyObject, Sendable {
    var screen: Screen { get }
    func show(_ screen: Screen)
    func open(_ screen: Screen)
}
