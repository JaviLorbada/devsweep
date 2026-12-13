import DevSweepKit

extension ItemResult {
    /// A measured result for `item`, in one folder.
    init(_ item: Item, kilobytes: Int64) {
        self.init(item: item, paths: ["/Users/someone/\(item.rawValue)"], kilobytes: kilobytes, location: "")
    }
}
