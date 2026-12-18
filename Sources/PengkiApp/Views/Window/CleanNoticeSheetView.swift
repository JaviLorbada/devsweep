import SwiftUI

/// Every line of a notice whose alert showed only a few: what a clean left
/// alone, or the folders a put back couldn't move back. The list scrolls
/// however long it is, and can be selected and copied.
struct CleanNoticeSheetView: View {
    @Environment(\.dismiss) private var dismiss
    let notice: CleanNotice

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(self.notice.title)
                .font(.title3.weight(.semibold))
            ScrollView {
                Text(self.notice.list.joined(separator: "\n"))
                    .font(.callout)
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 360)
            .fixedSize(horizontal: false, vertical: true)
            .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Spacer()
                Button("Done") {
                    self.dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 560)
    }
}
