/// Xcode compilation caches shared outside DerivedData.
struct CompilationCacheScanner: Scanner {
    static let folderName = "CompilationCache.noindex"

    let item = Item.compilationCache
    private let folders = SharedCacheFolders(name: CompilationCacheScanner.folderName, requiredSubfolders: [])

    func location(in context: ScanContext) async -> String {
        self.folders.location
    }

    func collect(in context: ScanContext) async -> [String] {
        await self.folders.collect(in: context)
    }
}
