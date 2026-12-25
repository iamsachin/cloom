import Foundation
import SwiftData
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "DriveUploadManager")

@MainActor
@Observable
final class DriveUploadManager {
    static let shared = DriveUploadManager()

    private(set) var activeUploads: [String: Double] = [:]
    private let uploadService = DriveUploadService()

    private init() {}

    // MARK: - Queries

    func isUploading(_ videoID: String) -> Bool {
        activeUploads[videoID] != nil
    }

    func uploadProgress(_ videoID: String) -> Double {
        activeUploads[videoID] ?? 0
    }

    // MARK: - Resume Pending Uploads

    /// Call on app launch to resume any uploads that were interrupted.
    func resumePendingUploads(modelContainer: ModelContainer) {
        let pending = PendingUploadStore.loadAll()
        guard !pending.isEmpty else { return }
        logger.info("Found \(pending.count) pending upload(s) to resume")

        for upload in pending {
            Task {
                guard let accessToken = await GoogleAuthService.shared.refreshTokenIfNeeded() else {
                    logger.warning("Cannot resume upload for \(upload.videoID) — no auth token")
                    return
                }

                let context = ModelContext(modelContainer)
                let videoID = upload.videoID
                let descriptor = FetchDescriptor<VideoRecord>(
                    predicate: #Predicate { $0.id == videoID }
                )
                guard let videoRecord = try? context.fetch(descriptor).first else {
                    logger.warning("VideoRecord not found for pending upload \(upload.videoID)")
                    PendingUploadStore.remove(videoID: upload.videoID)
                    return
                }

                guard let sessionURI = URL(string: upload.sessionURI) else {
                    PendingUploadStore.remove(videoID: upload.videoID)
                    return
                }

                activeUploads[upload.videoID] = 0

                do {
                    let result = try await uploadService.resumeUpload(
                        sessionURI: sessionURI,
                        filePath: upload.filePath,
                        totalSize: upload.totalBytes,
                        progress: { [weak self] fraction in
                            Task { @MainActor in
                                self?.activeUploads[upload.videoID] = fraction
                            }
                        }
                    )
                    _ = try await finishUpload(
                        fileId: result.fileId, accessToken: accessToken, videoRecord: videoRecord, context: context
                    )
                    logger.info("Resumed upload complete for \(upload.videoID)")
                } catch {
                    endUpload(of: videoRecord, context: context, status: .failed)
                    logger.error("Resumed upload failed for \(upload.videoID): \(error)")
                }
                if upload.filePath.hasPrefix(FileManager.default.temporaryDirectory.path) {
                    try? FileManager.default.removeItem(atPath: upload.filePath)
                }
            }
        }
    }

    // MARK: - Upload

    /// Uploads a rendered file and returns its public link. If the video is on Drive already, the old
    /// file is deleted only once the new one is up, so a failed upload leaves the old link working.
    func upload(filePath: String, videoRecord: VideoRecord, context: ModelContext) async throws -> String {
        let videoID = videoRecord.id
        guard !isUploading(videoID) else { throw DriveUploadService.UploadError.alreadyUploading }
        guard let accessToken = await GoogleAuthService.shared.refreshTokenIfNeeded() else {
            throw DriveUploadService.UploadError.notAuthenticated
        }

        videoRecord.uploadStatus = UploadStatus.uploading.rawValue
        save(context)
        activeUploads[videoID] = 0

        do {
            let title = videoRecord.title + ".mp4"
            let result = try await uploadService.upload(
                filePath: filePath,
                title: title,
                mimeType: "video/mp4",
                accessToken: accessToken,
                progress: { [weak self] fraction in
                    Task { @MainActor in
                        // A late report must not bring back an upload that has ended
                        guard self?.activeUploads[videoID] != nil else { return }
                        self?.activeUploads[videoID] = fraction
                    }
                },
                onSessionCreated: { sessionURI, totalBytes in
                    PendingUploadStore.save(PendingUploadStore.PendingUpload(
                        videoID: videoID,
                        filePath: filePath,
                        title: title,
                        sessionURI: sessionURI.absoluteString,
                        totalBytes: totalBytes,
                        startedAt: .now
                    ))
                }
            )
            let link = try await finishUpload(
                fileId: result.fileId, accessToken: accessToken, videoRecord: videoRecord, context: context
            )
            logger.info("Upload complete for \(videoID)")
            return link
        } catch {
            endUpload(of: videoRecord, context: context, status: Task.isCancelled ? nil : .failed)
            logger.error("Upload ended for \(videoID): \(error.localizedDescription)")
            throw error
        }
    }

    private func finishUpload(
        fileId: String, accessToken: String, videoRecord: VideoRecord, context: ModelContext
    ) async throws -> String {
        let link: String
        do {
            link = try await uploadService.createShareLink(fileId: fileId, accessToken: accessToken)
        } catch {
            try? await uploadService.deleteFile(fileId: fileId, accessToken: accessToken)
            throw error
        }

        let replacedFileId = videoRecord.driveFileId
        videoRecord.driveFileId = fileId
        videoRecord.shareUrl = link
        videoRecord.uploadedAt = .now
        endUpload(of: videoRecord, context: context, status: .uploaded)

        if let replacedFileId, replacedFileId != fileId {
            do {
                try await uploadService.deleteFile(fileId: replacedFileId, accessToken: accessToken)
            } catch {
                logger.error("The replaced file is still on Drive: \(error)")
            }
        }
        return link
    }

    private func endUpload(of videoRecord: VideoRecord, context: ModelContext, status: UploadStatus?) {
        // While an earlier upload is still on Drive, its link keeps working
        let current = videoRecord.driveFileId == nil ? status : .uploaded
        videoRecord.uploadStatus = current?.rawValue
        save(context)
        activeUploads.removeValue(forKey: videoRecord.id)
        PendingUploadStore.remove(videoID: videoRecord.id)
    }

    // MARK: - Delete

    /// The link is forgotten only if the file is really gone from Drive.
    func deleteFromDrive(videoRecord: VideoRecord, context: ModelContext) async throws {
        guard let fileId = videoRecord.driveFileId else { return }
        guard let accessToken = await GoogleAuthService.shared.refreshTokenIfNeeded() else {
            throw DriveUploadService.UploadError.notAuthenticated
        }
        try await uploadService.deleteFile(fileId: fileId, accessToken: accessToken)
        videoRecord.driveFileId = nil
        videoRecord.shareUrl = nil
        videoRecord.uploadStatus = nil
        videoRecord.uploadedAt = nil
        save(context)
    }

    private func save(_ context: ModelContext) {
        do { try context.save() } catch { logger.error("Failed to save: \(error)") }
    }
}
