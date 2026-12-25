import SwiftUI
import SwiftData
import AppKit
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "LibraryVideoGrid")

// MARK: - Video Grid Item & Context Menu

extension LibraryContentView {

    @ViewBuilder
    func videoGridItem(_ video: VideoRecord) -> some View {
        Button {
            open(video)
        } label: {
            VideoCardView(video: video, onTagTap: { tagID in
                    sidebarSelection = .tag(tagID)
                })
                .overlay(alignment: .topLeading) {
                    if isSelecting {
                        selectionBadge(isSelected: selectedIDs.contains(video.id))
                            .padding(12)
                    }
                }
                .overlay {
                    if isSelecting && selectedIDs.contains(video.id) {
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.accentColor, lineWidth: 3)
                    }
                }
        }
        .buttonStyle(.plain)
        .hoverMenu(alignment: .topLeading, isEnabled: !isSelecting) { videoContextMenu(video) }
        .draggable(video.id)
        .contextMenu { videoContextMenu(video) }
    }

    @ViewBuilder
    func selectionBadge(isSelected: Bool) -> some View {
        ZStack {
            Circle()
                .fill(isSelected ? Color.accentColor : Color.selectionBadge)
                .frame(width: 24, height: 24)
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                Circle()
                    .strokeBorder(.white, lineWidth: 2)
                    .frame(width: 24, height: 24)
            }
        }
    }

    @ViewBuilder
    func videoContextMenu(_ video: VideoRecord) -> some View {
        Button("Open") {
            navigationState.openEditor(videoID: video.id)
        }

        Divider()

        Button("Copy File Path") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(video.filePath, forType: .string)
        }

        Button("Show in Finder") {
            NSWorkspace.shared.selectFile(video.filePath, inFileViewerRootedAtPath: "")
        }

        Divider()

        Button("Share…") { job.share(video, options: ExportOptions(recordedAs: video), in: modelContext) }
            .disabled(job.isRunning)
        if video.editDecisionList?.hasEdits == true {
            Button("Share Original…") { ExportJob.showSharePicker(for: URL(fileURLWithPath: video.filePath)) }
        }

        Divider()

        // Move to folder submenu
        Menu("Move to Folder") {
            Button("Remove from Folder") {
                video.folder = nil
                do { try modelContext.save() } catch { logger.error("Failed to save: \(error)") }
            }
            .disabled(video.folder == nil)

            Divider()

            let flat = flattenedFolders(allFolders.filter { $0.parent == nil })
            ForEach(Array(flat.enumerated()), id: \.offset) { _, item in
                Button {
                    video.folder = item.folder
                    do { try modelContext.save() } catch { logger.error("Failed to save: \(error)") }
                } label: {
                    HStack {
                        if item.depth > 0 {
                            Text(String(repeating: "  ", count: item.depth))
                        }
                        Image(systemName: "folder")
                        Text(item.folder.name)
                        if video.folder?.id == item.folder.id {
                            Spacer()
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        }

        // Tags submenu
        Menu("Tags") {
            ForEach(allTags, id: \.id) { tag in
                let isAssigned = video.tags.contains { $0.id == tag.id }
                Button {
                    if isAssigned {
                        video.tags.removeAll { $0.id == tag.id }
                    } else {
                        video.tags.append(tag)
                    }
                    do { try modelContext.save() } catch { logger.error("Failed to save: \(error)") }
                } label: {
                    HStack {
                        Circle()
                            .fill(Color(hex: tag.color))
                            .frame(width: 8, height: 8)
                        Text(tag.name)
                        if isAssigned {
                            Spacer()
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        }

        Divider()

        driveContextMenuItems(video)

        Divider()

        Button("Move to Trash…", role: .destructive) { confirmDelete([video.id]) }
    }

    @ViewBuilder
    func driveContextMenuItems(_ video: VideoRecord) -> some View {
        let uploadManager = DriveUploadManager.shared
        let authService = GoogleAuthService.shared

        if uploadManager.isUploading(video.id) {
            Label("Uploading...", systemImage: "arrow.up.circle")
                .disabled(true)
        } else if let shareUrl = video.shareUrl, UploadStatus(video.uploadStatus) == .uploaded {
            Button("Copy Share Link") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(shareUrl, forType: .string)
            }
            Button("Open Share Link") {
                if let url = URL(string: shareUrl) {
                    NSWorkspace.shared.open(url)
                }
            }
            Button("Replace on Google Drive…") { videoToReplaceOnDrive = video }
                .disabled(job.isRunning)
        } else if authService.isSignedIn {
            Button("Upload to Google Drive") { uploadToDrive(video) }
                .disabled(job.isRunning)
        }
    }

    func uploadToDrive(_ video: VideoRecord) {
        job.upload(video, options: ExportOptions(recordedAs: video), in: modelContext)
    }

    func flattenedFolders(_ roots: [FolderRecord], depth: Int = 0) -> [(folder: FolderRecord, depth: Int)] {
        var result: [(FolderRecord, Int)] = []
        for folder in roots.sorted(by: { $0.name < $1.name }) {
            result.append((folder, depth))
            result.append(contentsOf: flattenedFolders(folder.children, depth: depth + 1))
        }
        return result
    }
}
