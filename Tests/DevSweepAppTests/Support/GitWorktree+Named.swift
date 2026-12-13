import DevSweepKit
import Foundation

extension GitWorktree {
    /// A worktree of the sample portfolio repository, with a long branch name.
    init(
        named name: String,
        branch: String? = "javi/feature-with-a-long-branch-name",
        changes: Int = 0,
        commitsKept: Bool = true,
        locked: Bool = false,
    ) {
        self.init(
            path: "/Users/someone/Documents/Workspace/portfolio/.tool/worktrees/\(name)",
            repository: "/Users/someone/Documents/Workspace/portfolio",
            branch: branch,
            kilobytes: 623_000,
            lastCommit: Date(timeIntervalSince1970: 1_792_000_000),
            changes: changes,
            commitsKept: commitsKept,
            isLocked: locked,
        )
    }
}
