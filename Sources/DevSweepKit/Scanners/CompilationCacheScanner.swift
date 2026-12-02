/// Xcode compilation caches shared outside DerivedData.
struct CompilationCacheScanner: Scanner {
    static let folderName = "CompilationCache.noindex"

    let item = Item.compilationCache

    func location(in context: ScanContext) async -> String {
        "~/Library/Caches/*/\(Self.folderName)"
    }

    func collect(in context: ScanContext) async -> [String] {
        let caches = "\(context.policy.homeReal)/Library/Caches"
        guard context.policy.stillSafe(caches) else {
            return []
        }
        let candidates = context.files.globNames(caches)
            .map { "\(caches)/\($0)/\(Self.folderName)" }
            .filter(context.policy.stillSafe)
        guard !candidates.isEmpty else {
            return []
        }

        // The resolved path must stay at the expected location, and a
        // cache already covered by another item counts only there.
        let claimed = await DerivedDataScanner().collect(in: context)
            + FixedFoldersScanner.swiftpmCache.collect(in: context)
            + FixedFoldersScanner.toolCaches.collect(in: context)
        return candidates.filter { path in
            !claimed.contains { folder in
                path.bytesEqual(folder) || path.hasBytePrefix("\(folder)/") || folder.hasBytePrefix("\(path)/")
            }
        }
    }
}
