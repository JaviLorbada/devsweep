/// `git worktree list --porcelain`, read for a repository's linked
/// worktrees: what git lists after the main working copy, which always
/// comes first.
struct GitWorktreeList {
    /// One worktree as git lists it.
    struct Entry: Equatable {
        var path: String
        /// The branch's short name, nil when HEAD is detached.
        var branch: String?
        var isLocked = false
        /// Its folder is gone; `git worktree prune` would forget it.
        var isPrunable = false
    }

    /// In the order git lists them.
    let linkedWorktrees: [Entry]

    /// Entries are separated by blank lines; each starts with `worktree <path>`.
    init(_ listing: String) {
        var entries: [Entry] = []
        for line in listing.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("worktree ") {
                entries.append(Entry(path: String(line.dropFirst("worktree ".count))))
            } else if !entries.isEmpty {
                if line.hasPrefix("branch ") {
                    let reference = line.dropFirst("branch ".count)
                    entries[entries.count - 1].branch = String(
                        reference.hasPrefix("refs/heads/") ? reference.dropFirst("refs/heads/".count) : reference,
                    )
                } else if line == "locked" || line.hasPrefix("locked ") {
                    entries[entries.count - 1].isLocked = true
                } else if line == "prunable" || line.hasPrefix("prunable ") {
                    entries[entries.count - 1].isPrunable = true
                }
            }
        }
        self.linkedWorktrees = Array(entries.dropFirst())
    }
}
