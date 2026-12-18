import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Clean notices")
struct CleanNoticeTests {
    @Test
    func `apps that didn't quit are named, and nothing was cleaned`() {
        let notice = CleanNotice.notQuit([.xcode, .simulator])
        #expect(notice.title == "Xcode and Simulator didn't quit")
        #expect(notice.message.hasPrefix("Nothing was cleaned. Quit them yourself"))
    }

    @Test
    func `apps opened since the question are named`() {
        let notice = CleanNotice.appsOpen([.xcode])
        #expect(notice.title == "Nothing was cleaned")
        #expect(notice.message == "Xcode is open.")
    }

    @Test
    func `a scan that took the rows asks to clean again after it`() {
        let notice = CleanNotice.rowsTaken
        #expect(notice.title == "Nothing was cleaned")
        #expect(notice.message == "A scan started before you answered. Clean again once it's done.")
    }

    @Test
    func `a few things left alone come a line each, and nothing left alone says nothing`() {
        let notice = CleanNotice.leftAlone([
            LeftAlone(item: .derivedData, lines: ["Skipped DerivedData: Xcode is open."]),
            LeftAlone(item: .npmCache, lines: ["Couldn't remove ~/x."]),
        ])
        #expect(notice?.title == "Some things were left alone")
        #expect(notice?.message == "Skipped DerivedData: Xcode is open.\nCouldn't remove ~/x.")
        #expect(notice?.list.isEmpty == true, "nothing more to show")
        #expect(CleanNotice.leftAlone([LeftAlone(item: .npmCache, lines: [])]) == nil)
    }

    @Test
    func `many things left alone come a line an item, and the list holds every one`() throws {
        let builds = (1...300).map { "Couldn't fully delete ~/Projects/app\($0)/.build" }
        let notice = try #require(CleanNotice.leftAlone([
            LeftAlone(item: .derivedData, lines: ["Skipped Xcode DerivedData: Xcode is open."]),
            LeftAlone(item: .swiftpmBuilds, lines: builds),
            LeftAlone(item: .npmCache, lines: []),
        ]))
        #expect(notice.message == "Skipped Xcode DerivedData: Xcode is open.\nSwiftPM .build folders: 300 folders were "
            + "left alone.")
        #expect(notice.list == ["Skipped Xcode DerivedData: Xcode is open."] + builds)
    }

    @Test
    func `more than four items left alone show three, and how many more`() throws {
        let items: [Item] = [.derivedData, .compilationCache, .swiftpmCache, .npmCache, .toolCaches]
        let notice = try #require(CleanNotice
            .leftAlone(items.map { LeftAlone(item: $0, lines: ["\($0.name) stayed."]) }))
        #expect(notice.message == "Xcode DerivedData stayed.\nShared Xcode compilation cache stayed.\n"
            + "SwiftPM package cache stayed.\nAnd 2 more.")
        #expect(notice.list.count == 5)
    }

    @Test
    func `folders not put back are listed, still in the Trash, and none says nothing`() {
        let notice = CleanNotice.notPutBack(["~/a", "~/b"])
        #expect(notice?.title == "Some folders couldn't be put back")
        #expect(notice?.message.hasSuffix("They are still in the Trash:\n~/a\n~/b") == true)
        #expect(notice?.list.isEmpty == true)
        #expect(CleanNotice.notPutBack([]) == nil)
    }

    @Test
    func `many folders not put back show three, and the list holds every one`() throws {
        let folders = (1...46).map { "~/Projects/app\($0)/.build" }
        let notice = try #require(CleanNotice.notPutBack(folders))
        #expect(notice.message.hasSuffix(
            "still in the Trash:\n~/Projects/app1/.build\n~/Projects/app2/.build\n"
                + "~/Projects/app3/.build\nAnd 43 more.",
        ))
        #expect(notice.list == folders)
    }
}
