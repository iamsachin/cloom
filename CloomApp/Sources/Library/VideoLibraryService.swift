import Foundation
import SwiftData
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "VideoLibraryService")

enum VideoLibraryService {
    /// Moves the files to the Trash and removes the records. If a file can't be moved, its record stays.
    /// - Returns: the titles of the recordings that are still there.
    static func deleteVideos(ids: Set<String>, from videos: [VideoRecord], context: ModelContext) -> [String] {
        var deleted: Set<String> = []
        var failed: [String] = []
        for video in videos where ids.contains(video.id) {
            do {
                try trash(video.filePath)
                try trash(video.webcamFilePath)
            } catch {
                logger.error("Failed to move to the Trash: \(error)")
                failed.append(video.title)
                continue
            }
            // Only a cached picture; it can be made again
            if !video.thumbnailPath.isEmpty { try? FileManager.default.removeItem(atPath: video.thumbnailPath) }
            deleted.insert(video.id)
            context.delete(video)
        }
        removeFromStitchLists(deleted, context: context)
        do { try context.save() } catch { logger.error("Failed to save after delete: \(error)") }
        return failed
    }

    private static func trash(_ path: String?) throws {
        guard let path, FileManager.default.fileExists(atPath: path) else { return }
        try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
    }

    private static func removeFromStitchLists(_ ids: Set<String>, context: ModelContext) {
        let edits = (try? context.fetch(FetchDescriptor<EditDecisionList>())) ?? []
        for edl in edits where !ids.isDisjoint(with: edl.stitchVideoIDs) {
            edl.stitchVideoIDs.removeAll { ids.contains($0) }
        }
    }

    /// Move videos to a folder (or nil for root).
    static func moveVideos(ids: Set<String>, toFolder folder: FolderRecord?, from videos: [VideoRecord], context: ModelContext) {
        for video in videos where ids.contains(video.id) {
            video.folder = folder
        }
        do { try context.save() } catch { logger.error("Failed to save after move: \(error)") }
    }
}
