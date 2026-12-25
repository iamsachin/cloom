import SwiftUI

struct ProcessingCardView: View {
    let info: PostRecordingInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Placeholder thumbnail
            RoundedRectangle(cornerRadius: 0)
                .fill(.quaternary)
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay {
                    VStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.large)
                        Text(info.step.rawValue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10))

            VStack(alignment: .leading, spacing: 4) {
                Text(info.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)

                HStack(spacing: 4) {
                    ProgressView()
                        .controlSize(.mini)
                    Text(info.step.rawValue)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text("Just now")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .background(Color.cardSurface, in: RoundedRectangle(cornerRadius: 10))
        .shadow(color: .cardShadow, radius: 3, y: 1)
        .accessibilityLabel("Processing: \(info.title)")
    }
}

/// The same information as a row, for the list view.
struct ProcessingRowView: View {
    let info: PostRecordingInfo

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 4)
                .fill(.quaternary)
                .frame(width: 80, height: 45)
                .overlay { ProgressView().controlSize(.small) }
            VStack(alignment: .leading, spacing: 2) {
                Text(info.title).font(.subheadline.weight(.medium)).lineLimit(1)
                Text(info.step.rawValue).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}
