import SwiftUI

// MARK: - Library List Row View

struct LibraryListRowView: View {
    let video: VideoRecord
    let isSelecting: Bool
    let isSelected: Bool
    let onTap: () -> Void
    var onTagTap: ((String) -> Void)?

    @State private var isHovered = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Thumbnail
                AsyncThumbnailImage(
                    thumbnailPath: video.thumbnailPath,
                    placeholderIcon: "play.circle.fill",
                    placeholderIconFont: .caption
                )
                .aspectRatio(16 / 9, contentMode: .fill)
                .frame(width: 80, height: 45)
                .clipShape(RoundedRectangle(cornerRadius: 4))

                // Title + Summary
                VStack(alignment: .leading, spacing: 2) {
                    Text(video.title)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)

                    if let summary = video.summary, !summary.isEmpty {
                        Text(summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Tags
                if !video.tags.isEmpty {
                    HStack(spacing: 0) {
                        ForEach(video.tags.prefix(2), id: \.id) { tag in
                            if let onTagTap {
                                Button {
                                    onTagTap(tag.id)
                                } label: {
                                    Circle()
                                        .fill(Color(hex: tag.color))
                                        .frame(width: 10, height: 10)
                                        .frame(width: 24, height: 24)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Filter by \(tag.name)")
                                .help("Filter by \(tag.name)")
                            } else {
                                Circle()
                                    .fill(Color(hex: tag.color))
                                    .frame(width: 8, height: 8)
                                    .help(tag.name)
                            }
                        }
                        if video.tags.count > 2 {
                            Text("+\(video.tags.count - 2)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if !FileManager.default.fileExists(atPath: video.filePath) {
                    Label("File missing", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                // Cloud status
                CloudStatusBadgeView(videoId: video.id, uploadStatus: video.uploadStatus ?? "", iconFontSize: 11)

                // Resolution
                Text("\(video.width)x\(video.height)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 72, alignment: .trailing)
                    .monospacedDigit()

                // File size
                Text(formattedFileSize)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .trailing)

                // Duration
                Text(video.durationMs.formattedDuration)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 44, alignment: .trailing)
                    .monospacedDigit()

                // Date
                Text(video.createdAt.libraryLabel())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 90, alignment: .trailing)
                    .padding(.trailing, isSelecting ? 0 : 32) // room for the "…" button

                // Selection badge
                if isSelecting {
                    ZStack {
                        Circle()
                            .fill(isSelected ? Color.accentColor : Color.selectionBadge)
                            .frame(width: 20, height: 20)
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                        } else {
                            Circle()
                                .strokeBorder(.white, lineWidth: 1.5)
                                .frame(width: 20, height: 20)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isHovered ? Color.listRowHover : .clear)
            )
            .animation(.easeOut(duration: 0.15), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in isHovered = hovering }
    }

    private var formattedFileSize: String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useMB, .useGB]
        return formatter.string(fromByteCount: video.fileSizeBytes)
    }
}
