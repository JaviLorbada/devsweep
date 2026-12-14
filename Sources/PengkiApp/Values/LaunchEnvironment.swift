/// The environment the app runs its tools in. Opened from Finder, the app
/// gets launchd's short `PATH`, without Homebrew, so Homebrew's usual places
/// go after it. A `PATH` given on purpose, a terminal's or a test's, is left
/// as it is.
struct LaunchEnvironment {
    /// The `PATH` launchd hands an app it opens.
    private static let launchdPath = "/usr/bin:/bin:/usr/sbin:/sbin"
    /// Where Homebrew installs on Apple silicon, then on Intel.
    private static let homebrewPaths = ["/opt/homebrew/bin", "/usr/local/bin"]

    let variables: [String: String]

    init(_ variables: [String: String]) {
        let path = variables["PATH"] ?? Self.launchdPath
        let toolPath = path == Self.launchdPath ? ([path] + Self.homebrewPaths).joined(separator: ":") : path
        self.variables = variables.merging(["PATH": toolPath]) { $1 }
    }
}
