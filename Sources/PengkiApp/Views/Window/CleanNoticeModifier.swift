import SwiftUI

/// The alert after a clean, or a put back, that left something alone, and
/// the sheet its Show All opens with the whole list.
struct CleanNoticeModifier: ViewModifier {
    @Environment(CleaningModel.self) private var cleaning
    @Environment(WindowViewModel.self) private var window

    func body(content: Content) -> some View {
        @Bindable var window = self.window
        content
            .alert(
                self.cleaning.cleanNotice?.title ?? "",
                isPresented: Binding(
                    get: { self.cleaning.cleanNotice != nil },
                    set: {
                        if !$0 {
                            self.cleaning.dismissCleanNotice()
                        }
                    },
                ),
                presenting: self.cleaning.cleanNotice,
            ) { notice in
                Button("OK") {}
                if !notice.list.isEmpty {
                    Button("Show All") {
                        self.window.showAll(notice)
                    }
                }
            } message: { notice in
                Text(notice.message)
            }
            .sheet(item: $window.listedNotice) { notice in
                CleanNoticeSheetView(notice: notice)
            }
    }
}
