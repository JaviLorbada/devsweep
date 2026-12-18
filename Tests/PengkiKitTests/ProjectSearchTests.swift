import Testing
@testable import PengkiKit

@Suite("Project folder search")
struct ProjectSearchTests {
    @Test
    func `callers for the same name share its walk, and each gets every folder in the walk's order`() async throws {
        let mac = FakeMac()
        let home = mac.home
        for project in ["A", "B", "C"] {
            home.fill("\(home.projects)/\(project)/build")
        }
        let homeReal = try mac.engine().policy.homeReal
        let search = ProjectSearch(roots: ["\(homeReal)/Workspace"], homeReal: homeReal)

        async let first = search.folders(named: "build").reduce(into: [String]()) { $0.append($1) }
        async let second = search.folders(named: "build").reduce(into: [String]()) { $0.append($1) }
        let together = await [first, second]
        let late = await search.folders(named: "build").reduce(into: [String]()) { $0.append($1) }

        #expect(together[0].sortedBytewise() == ["A", "B", "C"].map { "\(homeReal)/Workspace/\($0)/build" })
        #expect(together[1] == together[0])
        #expect(late == together[0])
    }
}
