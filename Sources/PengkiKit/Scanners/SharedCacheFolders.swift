/// Folders shared by Xcode builds under a single folder in the user cache.
struct SharedCacheFolders {
    let name: String
    let requiredSubfolders: [String]

    var location: String {
        "~/Library/Caches/*/\(self.name)"
    }

    func collect(in context: ScanContext) async -> [String] {
        let caches = "\(context.policy.homeReal)/Library/Caches"
        guard context.policy.stillSafe(caches) else {
            return []
        }

        let candidates = context.files
            .globNames(caches)
            .map { "\(caches)/\($0)/\(self.name)" }
            .filter { path in
                context.policy.stillSafe(path) && self.requiredSubfolders.allSatisfy {
                    context.policy.stillSafe("\(path)/\($0)")
                }
            }
        guard !candidates.isEmpty else {
            return []
        }

        // A cache already covered by another item counts only there.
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
