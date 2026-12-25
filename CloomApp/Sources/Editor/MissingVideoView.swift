import AVFoundation
import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Shown instead of the editor when the recording's file was moved or deleted.
struct MissingVideoView: View {
    let video: VideoRecord
    let onLocated: () -> Void
    let onRemoved: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var confirmsRemoval = false
    @State private var problem: String?

    var body: some View {
        ContentUnavailableView {
            Label("The video file is missing", systemImage: "exclamationmark.triangle")
        } description: {
            Text("“\(video.title)” was moved or deleted. Cloom last saw it here:\n\(video.filePath)")
                .textSelection(.enabled)
            if let problem {
                Text(problem).foregroundStyle(.red)
            }
        } actions: {
            Button("Locate File…", action: locate).buttonStyle(.glassProminent)
            Button("Remove from Library…") { confirmsRemoval = true }
        }
        .confirmationDialog(
            "Remove “\(video.title)” from the library?", isPresented: $confirmsRemoval, titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                let failed = VideoLibraryService.deleteVideos(ids: [video.id], from: [video], context: modelContext)
                if failed.isEmpty { onRemoved() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its transcript, notes and edits are deleted too.")
        }
    }

    private func locate() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie]
        panel.message = "Choose the file for “\(video.title)”"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        problem = nil
        Task {
            let seconds = (try? await AVURLAsset(url: url).load(.duration).seconds) ?? 0
            // The edits and transcript only fit the same recording
            guard abs(seconds * 1000 - Double(video.durationMs)) < 1000 else {
                problem = "“\(url.lastPathComponent)” is not this recording: it has a different length."
                return
            }
            video.filePath = url.path
            try? modelContext.save()
            onLocated()
        }
    }
}
