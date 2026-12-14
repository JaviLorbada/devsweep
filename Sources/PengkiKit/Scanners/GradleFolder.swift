/// A folder in `~/.gradle`, read for what it holds.
struct GradleFolder {
    let name: String

    init(_ name: String) {
        self.name = name
    }

    /// "Gradle versions" for `wrapper`; the folder's own name for one this
    /// doesn't know.
    var title: String {
        switch self.name {
        case "caches":
            "Dependency and build caches"
        case "wrapper":
            "Gradle versions"
        case "daemon":
            "Daemon logs"
        case "jdks":
            "Downloaded JDKs"
        case "native":
            "Native libraries"
        case "build-scan-data":
            "Build scan data"
        case "kotlin-profile":
            "Kotlin build reports"
        case "nodejs":
            "Node.js downloads"
        case "android":
            "Android caches, old"
        default:
            self.name
        }
    }
}
