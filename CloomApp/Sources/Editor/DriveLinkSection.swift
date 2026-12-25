import SwiftUI
import SwiftData

/// The link of a video that is on Google Drive already.
struct DriveLinkSection: View {
    let video: VideoRecord
    @Environment(\.modelContext) private var modelContext
    @State private var confirmsDelete = false
    @State private var isDeleting = false
    @State private var error: String?

    var body: some View {
        if let shareUrl = video.shareUrl, UploadStatus(video.uploadStatus) == .uploaded {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text("On Google Drive").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Copy Link") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(shareUrl, forType: .string)
                }
                Button("Open") {
                    if let url = URL(string: shareUrl) { NSWorkspace.shared.open(url) }
                }
                Button("Delete…", role: .destructive) { confirmsDelete = true }
                    .disabled(isDeleting)
            }
            .controlSize(.small)
            .confirmationDialog(
                "Delete this video from Google Drive?", isPresented: $confirmsDelete, titleVisibility: .visible
            ) {
                Button("Delete from Drive", role: .destructive, action: delete)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Links you already sent will stop working. The recording on this Mac stays.")
            }

            if let error {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
    }

    private func delete() {
        isDeleting = true
        error = nil
        Task {
            do {
                try await DriveUploadManager.shared.deleteFromDrive(videoRecord: video, context: modelContext)
            } catch {
                self.error = "It is still on Drive. \(error.localizedDescription)"
            }
            isDeleting = false
        }
    }
}
