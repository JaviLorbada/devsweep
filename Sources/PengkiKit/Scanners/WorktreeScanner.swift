import Foundation

/// The linked git worktrees of the repositories in the project folders,
/// wherever the worktrees themselves are: git lists them all, so those a tool
/// keeps in a hidden folder of its own turn up too. A project folder of
/// worktrees works as well: each leads back to its repository, wherever that
/// is. Only worktrees and repositories inside the home folder are listed.
/// Listing changes nothing.
struct WorktreeScanner: ListingScanner {
    func scan(in context: ScanContext) async -> [GitWorktree] {
        let gits = await context.projects.folders(named: ProjectSearch.gitName).reduce(into: []) { $0.append($1) }
        let repositories = self.repositories(among: gits, under: context.projects.roots, policy: context.policy)
        var seen: Set<String> = []
        var worktrees: [GitWorktree] = []
        for repository in repositories {
            if Task.isCancelled {
                break
            }
            guard let listing = await context.tools.git.worktreeList(in: repository) else {
                continue
            }

            for entry in GitWorktreeList(listing).linkedWorktrees where !entry.isPrunable {
                guard let real = context.policy.safePath(entry.path), seen.insert(real).inserted else {
                    continue
                }

                await worktrees.append(self.describe(
                    entry,
                    real: real,
                    repository: self.fromHome(repository, policy: context.policy),
                    in: context,
                ))
            }
        }
        return worktrees.sorted { $0.kilobytes > $1.kilobytes }
    }

    /// The repositories to ask git about, each once, root by root, from
    /// the `.git` the project search found: folders holding a `.git`
    /// folder, and for a linked worktree, whose `.git` is a file, the
    /// repository it belongs to, when that is inside the home folder, as
    /// removing a worktree checks. Nothing inside either counts, nor inside
    /// the dependency and build folders the search keeps out of, where
    /// package checkouts would count as repositories.
    private func repositories(among gits: [String], under roots: [String], policy: PathPolicy) -> [String] {
        let stops = self.stops(among: gits, policy: policy)
        let folders = Set(stops.map(\.folder))
        var found: [String] = []
        var seen: Set<String> = []
        for root in roots {
            for stop in stops where "\(stop.folder)/".hasBytePrefix("\(root)/") {
                guard !self.isNested(stop.folder, in: folders, below: root),
                      let repository = stop.repository, seen.insert(repository).inserted
                else {
                    continue
                }

                found.append(repository)
            }
        }
        return found
    }

    /// Each folder whose `.git` makes it a repository or a linked worktree,
    /// once, in the order the search found them, with the repository to ask:
    /// nil for a worktree whose repository is outside the home folder. A
    /// symlinked `.git` doesn't count.
    private func stops(among gits: [String], policy: PathPolicy) -> [(folder: String, repository: String?)] {
        var stops: [(folder: String, repository: String?)] = []
        var seen: Set<String> = []
        for git in gits where seen.insert(git).inserted && !FileSystem.isSymlink(git) {
            let folder = FileSystem.dirname(git)
            if FileSystem.isDirectory(git) {
                stops.append((folder, folder))
            } else if let repository = self.repository(ofWorktree: folder) {
                stops.append((folder, policy.safePath(repository)))
            }
        }
        return stops
    }

    /// Whether a folder is inside another of `folders`, below `root` or
    /// `root` itself, as a walk from `root` would have stopped at first.
    private func isNested(_ folder: String, in folders: Set<String>, below root: String) -> Bool {
        var parent = folder
        while parent.hasBytePrefix("\(root)/") {
            parent = FileSystem.dirname(parent)
            if folders.contains(parent) {
                return true
            }
        }
        return false
    }

    /// The repository a linked worktree belongs to, from the files git keeps:
    /// the worktree's `.git` file names its folder under the repository's
    /// `worktrees`, whose `commondir` leads back to the repository's git
    /// folder. That is `<repository>/.git`, or the repository itself when it
    /// is bare. Nil for any other `.git` file, a submodule's for one.
    func repository(ofWorktree folder: String) -> String? {
        guard let line = self.firstLine(of: "\(folder)/.git"), line.hasPrefix("gitdir: ") else {
            return nil
        }

        let named = String(line.dropFirst("gitdir: ".count))
        let gitFolder = named.hasPrefix("/") ? named : "\(folder)/\(named)"
        guard FileSystem.basename(FileSystem.dirname(gitFolder)) == "worktrees" else {
            return nil
        }

        let common = self.firstLine(of: "\(gitFolder)/commondir")
            .map { $0.hasPrefix("/") ? $0 : "\(gitFolder)/\($0)" }
            ?? FileSystem.dirname(FileSystem.dirname(gitFolder))
        guard let real = FileSystem.physicalDirectory(common) else {
            return nil
        }

        return FileSystem.basename(real) == ".git" ? FileSystem.dirname(real) : real
    }

    /// A file's first line, without its line ending.
    private func firstLine(of path: String) -> String? {
        guard FileSystem.isRegularFile(path), !FileSystem.isSymlink(path),
              let data = FileManager.default.contents(atPath: path),
              let text = String(data: data, encoding: .utf8)
        else {
            return nil
        }

        return text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
            .first
            .map { String($0.hasSuffix("\r") ? $0.dropLast() : $0) }
    }

    /// A path under the resolved home folder, as git gives paths, from the
    /// home folder as `HOME` names it instead, so it shortens to `~`. The
    /// two differ when `HOME` goes through a symlink. The prefix is compared
    /// and dropped as bytes: a letter like ö takes two.
    func fromHome(_ path: String, policy: PathPolicy) -> String {
        guard !policy.home.bytesEqual(policy.homeReal), path.hasBytePrefix(policy.homeReal + "/") else {
            return path
        }

        return policy.home + path.removingPrefix(policy.homeReal)
    }

    func describe(
        _ entry: GitWorktreeList.Entry,
        real: String,
        repository: String,
        in context: ScanContext,
    ) async -> GitWorktree {
        let git = context.tools.git
        let status = await git.status(in: entry.path)
        let refs = await git.refsContainingHead(in: entry.path)
        let time = await git.headCommitTime(in: entry.path)
        return await GitWorktree(
            path: self.fromHome(entry.path, policy: context.policy),
            repository: repository,
            branch: entry.branch,
            kilobytes: context.measurer.measureOffPool(real).kilobytes,
            lastCommit: time.flatMap { TimeInterval($0) }.map { Date(timeIntervalSince1970: $0) },
            changes: status.map { $0.split(separator: "\n").count },
            commitsKept: entry.branch != nil || !(refs ?? "").isEmpty,
            isLocked: entry.isLocked,
        )
    }
}
