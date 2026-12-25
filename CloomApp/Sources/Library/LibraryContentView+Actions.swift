import AppKit
import SwiftUI

extension LibraryContentView {
    /// Click opens a video; ⌘-click starts or extends a selection.
    func open(_ video: VideoRecord) {
        if NSEvent.modifierFlags.contains(.command) { isSelecting = true }
        if isSelecting {
            toggleSelection(video.id)
        } else {
            navigationState.openEditor(videoID: video.id)
        }
    }

    func toggleSelection(_ id: String) {
        selectedIDs.formSymmetricDifference([id])
    }

    // MARK: - Delete

    func confirmDelete(_ ids: Set<String>) {
        deleteIDs = ids
        showDeleteConfirmation = true
    }

    func deleteConfirmed() {
        let failed = VideoLibraryService.deleteVideos(ids: deleteIDs, from: videos, context: modelContext)
        selectedIDs.subtract(deleteIDs)
        if selectedIDs.isEmpty { isSelecting = false }
        if !failed.isEmpty {
            deleteProblem = "Still in your library, because the file could not be moved to the Trash:\n"
                + failed.joined(separator: "\n")
        }
    }

    // MARK: - Folders & Export

    func moveVideosToFolder(videoIDs: Set<String>, folder: FolderRecord?) {
        VideoLibraryService.moveVideos(ids: videoIDs, toFolder: folder, from: videos, context: modelContext)
    }

    func exportSelected() {
        let selected = videos.filter { selectedIDs.contains($0.id) }
        guard !selected.isEmpty else { return }

        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Export Here"
        panel.message = "Choose a folder to export \(selected.count) video\(selected.count == 1 ? "" : "s") to"
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        job.exportAll(selected, to: folder, in: modelContext)
    }

    // MARK: - Progress

    @ViewBuilder
    var jobBar: some View {
        if job.phase != .idle {
            HStack(spacing: 12) {
                ExportStatusView(job: job)
                if !job.isRunning {
                    Button("Dismiss", systemImage: "xmark", action: job.dismissResult)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.hover)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.bar)
            .overlay(alignment: .top) { Divider() }
        }
    }
}

/// The questions the library asks before it deletes something.
struct LibraryDialogs: ViewModifier {
    let library: LibraryContentView

    func body(content: Content) -> some View {
        let count = library.deleteIDs.count
        content
            .confirmationDialog(
                "Move \(count) recording\(count == 1 ? "" : "s") to the Trash?",
                isPresented: library.$showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Move to Trash", role: .destructive, action: library.deleteConfirmed)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You can get the video files back from the Trash. Transcripts, notes and edits are deleted.")
            }
            .confirmationDialog(
                "Replace the video on Google Drive?",
                isPresented: isPresented(library.$videoToReplaceOnDrive),
                titleVisibility: .visible,
                presenting: library.videoToReplaceOnDrive
            ) { video in
                Button("Replace", role: .destructive) { library.uploadToDrive(video) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("The new upload gets a new link. Links you already sent will stop working.")
            }
            .alert("Some recordings were not deleted", isPresented: isPresented(library.$deleteProblem)) {
                Button("OK") {}
            } message: {
                Text(library.deleteProblem ?? "")
            }
    }

    private func isPresented<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }
}
