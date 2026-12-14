/// Xcode package checkouts shared outside DerivedData.
struct SourcePackagesScanner: Scanner {
    let item = Item.sourcePackages
    private let folders = SharedCacheFolders(
        name: "SourcePackages",
        requiredSubfolders: ["checkouts", "repositories", "artifacts"],
    )

    func location(in context: ScanContext) async -> String {
        self.folders.location
    }

    func collect(in context: ScanContext) async -> [String] {
        await self.folders.collect(in: context)
    }
}
