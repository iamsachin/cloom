import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "LibrarySidebar")

extension LibrarySidebarView {
    // MARK: - Actions

    func createFolder() {
        guard !newFolderName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let folder = FolderRecord(name: newFolderName.trimmingCharacters(in: .whitespaces))
        if let parentID = newFolderParentID,
           let parent = allFolders.first(where: { $0.id == parentID }) {
            folder.parent = parent
        }
        modelContext.insert(folder)
        do { try modelContext.save() } catch { logger.error("Failed to save: \(error)") }
    }

    func performDeleteFolder() {
        guard let folder = folderToDelete else { return }
        // Orphan videos
        for video in folder.videos {
            video.folder = nil
        }
        // Orphan children's videos recursively
        orphanVideosRecursively(folder)
        if selection == .folder(folder.id) {
            selection = .allVideos
        }
        modelContext.delete(folder)
        do { try modelContext.save() } catch { logger.error("Failed to save: \(error)") }
        folderToDelete = nil
    }

    private func orphanVideosRecursively(_ folder: FolderRecord) {
        for video in folder.videos {
            video.folder = nil
        }
        for child in folder.children {
            orphanVideosRecursively(child)
        }
    }

    func moveVideos(ids: [String], to folder: FolderRecord?) {
        let idSet = Set(ids)
        for video in allVideos where idSet.contains(video.id) {
            video.folder = folder
        }
        do { try modelContext.save() } catch { logger.error("Failed to save: \(error)") }
    }

    func performDeleteTag() {
        guard let tag = tagToDelete else { return }
        // Remove tag from all videos
        for video in tag.videos {
            video.tags.removeAll { $0.id == tag.id }
        }
        if selection == .tag(tag.id) {
            selection = .allVideos
        }
        modelContext.delete(tag)
        do { try modelContext.save() } catch { logger.error("Failed to save: \(error)") }
        tagToDelete = nil
    }
}
