/// Everything a scan needs to know besides the tools it runs.
public struct ScanConfig: Sendable {
    /// `$HOME` exactly as given. Paths are shortened to `~` against this string,
    /// and checked against its resolved form.
    public var home: String
    /// Folders to search for build folders, as given: `~` is expanded later.
    public var projectDirectories: [String]
    /// Folders to look for installed Xcodes in.
    public var applicationsDirectories: [String]
    public var skipped: Set<Item>
    /// Runtimes unused for this many days get flagged.
    public var staleDays: Int
    /// Whether to list installed Xcodes and simulator runtimes after the items.
    public var includeExtras: Bool
    /// Whether to list what Android Studio keeps. Only the app asks for it;
    /// the command line's report has no such section.
    public var includeAndroid: Bool
    /// Whether to list the git worktrees of repositories in the project
    /// folders with the extras. Run under the original script's name the tool
    /// runs no git for them, so its report and tool calls stay the script's.
    public var includeWorktrees: Bool
    /// Whether to list every simulator with the extras, in each of simctl's
    /// device sets. Only the app asks for it; the command line's report has
    /// no such section.
    public var includeSimulators: Bool
    /// Whether a project search keeps out of every build folder but the one
    /// it looks for, so a folder inside another counts only as part of the
    /// outer one. Run under the original script's name the searches are the
    /// script's `find`, which looks inside them.
    public var outermostBuildFolders: Bool
    /// Whether a build folder that holds a git repository is kept, with a
    /// warning. Run under the original script's name the folders are the
    /// script's, which lists them.
    public var keepsFoldersWithRepositories: Bool
    /// Whether such a folder is listed with the item's, flagged in its
    /// `kept`, rather than left out with a warning: the app counts it, and
    /// warns at its row.
    public var listsKeptFolders = false
    /// Whether a clean tries each folder that couldn't go once more, after
    /// the item's others. Run under the original script's name it doesn't,
    /// as the script's `rm -rf` doesn't.
    public var retriesFailedRemovals: Bool
    /// Whether a clean's warning about a folder that couldn't go says why,
    /// when the system said. Run under the original script's name it
    /// doesn't, as the script's doesn't.
    public var explainsFailedRemovals: Bool
    /// How long a scan waits for Homebrew's dry run before it stops brew and
    /// leaves Homebrew unmeasured. Run under the original script's name it
    /// waits as long as brew takes, as the script does.
    public var homebrewTimeLimit: Duration?
    /// The environment the scan runs in. Git's `GIT_DIR` and `GIT_WORK_TREE`
    /// come from here.
    public var environment: [String: String]

    public init(
        home: String,
        projectDirectories: [String],
        applicationsDirectories: [String],
        skipped: Set<Item> = [],
        staleDays: Int = 90,
        includeExtras: Bool = true,
        includeAndroid: Bool = false,
        includeWorktrees: Bool = false,
        includeSimulators: Bool = false,
        outermostBuildFolders: Bool = true,
        keepsFoldersWithRepositories: Bool = true,
        retriesFailedRemovals: Bool = true,
        explainsFailedRemovals: Bool = true,
        homebrewTimeLimit: Duration? = ScanConfig.homebrewDryRunLimit,
        environment: [String: String] = [:],
    ) {
        self.home = home
        self.projectDirectories = projectDirectories
        self.applicationsDirectories = applicationsDirectories
        self.skipped = skipped
        self.staleDays = staleDays
        self.includeExtras = includeExtras
        self.includeAndroid = includeAndroid
        self.includeWorktrees = includeWorktrees
        self.includeSimulators = includeSimulators
        self.outermostBuildFolders = outermostBuildFolders
        self.keepsFoldersWithRepositories = keepsFoldersWithRepositories
        self.retriesFailedRemovals = retriesFailedRemovals
        self.explainsFailedRemovals = explainsFailedRemovals
        self.homebrewTimeLimit = homebrewTimeLimit
        self.environment = environment
    }

    /// Homebrew's dry run takes 2 to 7 seconds; a minute leaves room for a
    /// big Cellar on a slow disk.
    public static let homebrewDryRunLimit = Duration.seconds(60)

    /// The configuration the bash script derives from its environment:
    /// `HOME`, `<PREFIX>_PROJECT_DIRS` and `<PREFIX>_APPLICATIONS_DIRS`, the prefix being the command name's, with
    /// `--projects` taking precedence. Empty variables count as unset. The
    /// items the command doesn't know are skipped too.
    public static func fromEnvironment(
        _ environment: [String: String],
        projects: String? = nil,
        skipped: Set<Item> = [],
        includeExtras: Bool = true,
        command: CommandName = .product,
    ) -> ScanConfig {
        let home = environment["HOME"] ?? ""
        let projectList = projects
            ?? command.value("PROJECT_DIRS", in: environment)
            ?? self.defaultProjectDirectories(home: home)
        let applicationsList = command.value("APPLICATIONS_DIRS", in: environment)
            ?? "/Applications:\(home)/Applications"
        return ScanConfig(
            home: home,
            projectDirectories: self.splitList(projectList),
            applicationsDirectories: self.splitList(applicationsList),
            skipped: skipped.union(Set(Item.allCases).subtracting(Item.known(by: command))),
            includeExtras: includeExtras,
            includeWorktrees: includeExtras && command == .product,
            outermostBuildFolders: command == .product,
            keepsFoldersWithRepositories: command == .product,
            retriesFailedRemovals: command == .product,
            explainsFailedRemovals: command == .product,
            homebrewTimeLimit: command == .product ? self.homebrewDryRunLimit : nil,
            environment: environment,
        )
    }

    public static func defaultProjectDirectories(home: String) -> String {
        ["Developer", "Development", "dev", "Documents/Workspace", "Projects"]
            .map { "\(home)/\($0)" }
            .joined(separator: ":")
    }

    /// Splits a colon-separated list the way the script reads it, one entry per
    /// line after `tr ':' '\n'`, dropping empty entries.
    public static func splitList(_ list: String) -> [String] {
        list.split(omittingEmptySubsequences: true) { $0 == ":" || $0 == "\n" }.map(String.init)
    }

    /// Parses `--skip`: whitespace is ignored, so "a, b" and "a,b" mean the same.
    /// Throws for the first id that isn't an item `command` knows.
    public static func parseSkip(_ value: String, command: CommandName = .product) throws(PreflightError) -> Set<Item> {
        let compact = String(value.unicodeScalars.filter { !" \t\n\u{0B}\u{0C}\r".unicodeScalars.contains($0) })
        var items = Set<Item>()
        for id in compact.split(separator: ",", omittingEmptySubsequences: true) {
            guard let item = Item(rawValue: String(id)), Item.known(by: command).contains(item) else {
                throw .unknownItem(String(id))
            }

            items.insert(item)
        }
        return items
    }

    /// True when the items Xcode or Simulator may be using are all skipped.
    public var skipsEverythingXcodeUses: Bool {
        Item.allCases.filter(\.needsXcodeClosed).allSatisfy(self.skipped.contains)
    }
}
