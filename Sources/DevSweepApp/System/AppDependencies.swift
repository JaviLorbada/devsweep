import DevSweepKit

extension Dependencies {
    /// The machine as the app sees it: the tools found through
    /// `environment`'s `PATH`, and Xcode and Simulator as the workspace
    /// reports them. A development build tried against a fake home trashes
    /// into the folder `DEVSWEEP_TRASH_FOLDER` names, so the real Trash
    /// stays as it is.
    init(app environment: [String: String], runningApps: WorkspaceRunningApps) {
        var tools = Tools.live(environment: environment)
        tools.runningApps = runningApps
        #if DEBUG
        if let folder = environment["DEVSWEEP_TRASH_FOLDER"] {
            tools.trash = FolderTrash(folder: folder)
        }
        #endif
        self.init(tools: tools)
    }
}
