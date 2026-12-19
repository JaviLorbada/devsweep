/// Finds folders by name in the project folders, handing each over as soon
/// as it's found. It never follows symlinks, and never descends into a
/// match, `~/Library` or a pruned folder.
///
/// Run under the original script's name it walks once per name, as the
/// script's `find ROOT \( -path ~/Library -o -name .git -o -name node_modules
/// -o -name Pods -o -name DerivedData \) -prune -o -type d -name NAME -prune
/// -print`. As pengki it also keeps out of every other build folder, so a
/// folder inside another, like a node_modules in Gradle's build folder,
/// counts only as part of it. Every name it looks for is then pruned, so
/// each name's walk would go through the same folders: one walk finds them
/// all, each name's in the order its own walk would, and every `.git` on the
/// way, for the worktree listing.
actor ProjectSearch {
    let roots: [String]
    let library: String
    /// Never descended into. A search for one of them still finds it.
    let pruned: Set<String>
    /// The names one walk finds together; any other name gets a walk of its own.
    let sharedNames: Set<String>
    /// The walk each name's callers listen to, while it can still be joined.
    private var searches: [String: (found: FoundFolders, walk: Task<Void, Never>)] = [:]

    /// What the bash script's find never descends into.
    static let prunedNames: Set<String> = [".git", "node_modules", "Pods", "DerivedData"]

    /// The names the searches look for.
    static let searchedNames: Set<String> = [".build", "build", "target", "node_modules", "Pods"]

    /// Folders of build output and installed packages: the ones the searches
    /// look for, and Python's `.venv`, which no item lists but whose insides
    /// belong to it.
    static let buildFolderNames = searchedNames.union([".venv"])

    /// What makes a folder a repository, a linked worktree or a submodule. A
    /// search for it finds every one, whether a folder, a file or a symlink.
    static let gitName = ".git"

    init(roots: [String], homeReal: String, outermostBuildFolders: Bool = true) {
        self.roots = roots
        self.library = "\(homeReal)/Library"
        self.pruned = outermostBuildFolders ? Self.prunedNames.union(Self.buildFolderNames) : Self.prunedNames
        self.sharedNames = outermostBuildFolders ? Self.searchedNames.union([Self.gitName]) : []
    }

    /// The folders called `name`, or for `gitName` every `.git`, in the
    /// order the walk finds them, each as soon as it's found. What the walk
    /// found stays for a caller after it ends. The walk stops once every
    /// caller has stopped listening; a caller after that starts it again.
    func folders(named name: String) -> AsyncStream<String> {
        if let search = self.searches[name], let folders = search.found.folders(named: name, cancelling: search.walk) {
            return folders
        }
        let names = self.sharedNames.contains(name) ? self.sharedNames : [name]
        let found = FoundFolders()
        let walk = Task {
            await self.walk(names: names) { name, folder in
                found.append(folder, named: name)
            }
            found.finish()
        }
        for name in names {
            self.searches[name] = (found, walk)
        }
        // A walk no one has joined yet can't have stopped.
        return self.folders(named: name)
    }

    /// Off the actor, so a long walk keeps neither the walks for other
    /// names nor the callers waiting. Not private, so the tests can check
    /// the walk for every name against each name's own.
    @concurrent
    nonisolated func walk(names: Set<String>, found: (_ name: String, _ folder: String) -> Void) async {
        for root in self.roots {
            FileTree.walk(root) { entry in
                if Task.isCancelled {
                    return .stop
                }
                // A folder comes again once its insides are done.
                if entry.kind == .directoryPost {
                    return .proceed
                }
                if entry.path.bytesEqual(self.library) {
                    return .skipChildren
                }
                if names.contains(entry.name),
                   entry.kind == .directory || entry.kind == .unreadable || entry.name == Self.gitName
                {
                    found(entry.name, entry.path)
                    return .skipChildren
                }
                return self.pruned.contains(entry.name) ? .skipChildren : .proceed
            }
        }
    }
}
