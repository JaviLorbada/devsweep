import SwiftUI

/// The alert after a clean, or a put back, that left something alone.
struct CleanNoticeModifier: ViewModifier {
    @Environment(CleaningModel.self) private var cleaning

    func body(content: Content) -> some View {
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
            ) { _ in
                Button("OK") {}
            } message: { notice in
                Text(notice.message)
            }
    }
}
