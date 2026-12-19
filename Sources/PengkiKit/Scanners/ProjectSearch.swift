/// Finds folders by name in the project folders, once per name, handing
/// each over as soon as it's found. It never follows symlinks, and never
/// descends into a match, `~/Library` or a pruned folder.
///
/// Run under the original script's name it is the script's `find ROOT \(
/// -path ~/Library -o -name .git -o -name node_modules -o -name Pods -o -name
/// DerivedData \) -prune -o -type d -name NAME -prune -print`. As pengki it
/// also keeps out of every other build folder, so a folder inside another,
/// like a node_modules in Gradle's build folder, counts only as part of it.
actor ProjectSearch {
    let roots: [String]
    let library: String
    /// Never descended into. A search for one of them still finds it.
    let pruned: Set<String>
    /// One walk per name, while it can still be joined; a second caller for
    /// the same name shares the first's, while walks for other names run at
    /// the same time.
    private var searches: [String: (found: FoundFolders, walk: Task<Void, Never>)] = [:]

    /// What the bash script's find never descends into.
    static let prunedNames: Set<String> = [".git", "node_modules", "Pods", "DerivedData"]

    /// Folders of build output and installed packages: the ones the searches
    /// look for, and Python's `.venv`, which no item lists but whose insides
    /// belong to it.
    static let buildFolderNames: Set<String> = [".build", "build", "target", ".venv", "node_modules", "Pods"]

    init(roots: [String], homeReal: String, outermostBuildFolders: Bool = true) {
        self.roots = roots
        self.library = "\(homeReal)/Library"
        self.pruned = outermostBuildFolders ? Self.prunedNames.union(Self.buildFolderNames) : Self.prunedNames
    }

    /// The folders called `name`, in the order the walk finds them, each as
    /// soon as it's found. The walk stops once every caller has stopped
    /// listening; a caller after that starts it again.
    func folders(named name: String) -> AsyncStream<String> {
        if let search = self.searches[name], let folders = search.found.folders(cancelling: search.walk) {
            return folders
        }
        let found = FoundFolders()
        let walk = Task {
            await self.walk(name: name) { found.append($0) }
            found.finish()
        }
        self.searches[name] = (found, walk)
        // A walk no one has joined yet can't have stopped.
        return self.folders(named: name)
    }

    /// Off the actor, so a long walk keeps neither the walks for other
    /// names nor this name's callers waiting.
    @concurrent
    private nonisolated func walk(name: String, found: (String) -> Void) async {
        for root in self.roots {
            FileTree.walk(root) { entry in
                if Task.isCancelled {
                    return .stop
                }
                if entry.path.bytesEqual(self.library) {
                    return .skipChildren
                }
                if entry.kind == .directory || entry.kind == .unreadable, entry.name == name {
                    found(entry.path)
                    return .skipChildren
                }
                return self.pruned.contains(entry.name) ? .skipChildren : .proceed
            }
        }
    }
}
