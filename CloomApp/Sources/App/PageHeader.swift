import SwiftUI

/// The top line of a page: large title on the left, its controls on the right. Drags the window.
struct PageHeader<Leading: View, Trailing: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 8) {
            leading
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title).font(.title.bold()).lineLimit(1).truncationMode(.tail)
                    .accessibilityAddTraits(.isHeader)
                if let detail { Text(detail).foregroundStyle(.secondary).monospacedDigit() }
            }
            .help(title)
            Spacer(minLength: 12)
            trailing.fixedSize()
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(Color.pageBackground.gesture(WindowDragGesture()))
    }
}
