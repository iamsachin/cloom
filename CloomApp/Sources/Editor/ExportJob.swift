import AppKit
import SwiftData

/// One export, share or upload, with its progress and how it ended. Used by the editor and the library.
@Observable
@MainActor
final class ExportJob {
    enum Phase: Equatable {
        case idle
        /// `fraction` is nil while there is nothing to measure.
        case working(step: String, fraction: Double?)
        case saved(URL)
        case uploaded(link: String)
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    /// Set while a video goes to Drive, whose progress is reported elsewhere.
    private(set) var uploadingVideoID: String?
    @ObservationIgnored private var task: Task<Void, Never>?

    var isRunning: Bool {
        if case .working = phase { return true }
        return false
    }

    func cancel() {
        task?.cancel()
    }

    func dismissResult() {
        guard !isRunning else { return }
        phase = .idle
    }

    // MARK: - Jobs

    func export(_ clips: @escaping @MainActor () throws -> [ExportClip], options: ExportOptions, to url: URL) {
        run {
            try await self.render(clips(), options: options, to: url, step: "Exporting")
            return .saved(url)
        }
    }

    /// Renders the edits first, so what is shared matches the editor.
    func share(_ video: VideoRecord, options: ExportOptions, in context: ModelContext) {
        run {
            let folder = FileManager.default.temporaryDirectory
                .appendingPathComponent("cloom_share_\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(Self.safeName(video.title) + ".mp4")
            try await self.render(
                ExportClip.clips(for: video, in: context), options: options, to: url, step: "Preparing to share"
            )
            Self.showSharePicker(for: url)
            return .idle
        }
    }

    func upload(_ video: VideoRecord, options: ExportOptions, in context: ModelContext) {
        run {
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("cloom_upload_\(UUID().uuidString).mp4")
            defer { try? FileManager.default.removeItem(at: url) }
            try await self.render(
                ExportClip.clips(for: video, in: context), options: options, to: url, step: "Preparing the upload"
            )
            self.phase = .working(step: "Uploading to Google Drive", fraction: 0)
            self.uploadingVideoID = video.id
            defer { self.uploadingVideoID = nil }
            let link = try await DriveUploadManager.shared.upload(
                filePath: url.path, videoRecord: video, context: context
            )
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(link, forType: .string)
            return .uploaded(link: link)
        }
    }

    /// Exports every video with its edits. One that fails does not stop the others.
    func exportAll(_ videos: [VideoRecord], to folder: URL, in context: ModelContext) {
        run {
            var problems: [String] = []
            for (index, video) in videos.enumerated() {
                let step = videos.count == 1 ? "Exporting" : "Exporting \(index + 1) of \(videos.count)"
                let url = Self.unusedURL(named: Self.safeName(video.title), in: folder)
                do {
                    try await self.render(
                        ExportClip.clips(for: video, in: context),
                        options: ExportOptions(recordedAs: video), to: url, step: step
                    )
                } catch {
                    if Task.isCancelled { throw error }
                    problems.append("\(video.title): \(error.localizedDescription)")
                }
            }
            guard problems.isEmpty else {
                let count = "\(problems.count) of \(videos.count)"
                return .failed("\(count) could not be exported.\n" + problems.joined(separator: "\n"))
            }
            return .saved(folder)
        }
    }

    // MARK: - Running

    private func run(_ work: @escaping @MainActor () async throws -> Phase) {
        guard !isRunning else { return }
        phase = .working(step: "Preparing", fraction: nil)
        task = Task {
            do {
                phase = try await work()
            } catch {
                phase = Task.isCancelled ? .idle : .failed(error.localizedDescription)
            }
        }
    }

    private func render(_ clips: [ExportClip], options: ExportOptions, to url: URL, step: String) async throws {
        phase = .working(step: step, fraction: 0)
        try await ExportService.exportMP4(clips: clips, options: options, destURL: url) { [weak self] fraction in
            guard let self, self.isRunning else { return }
            self.phase = .working(step: step, fraction: fraction)
        }
    }

    // MARK: - Helpers

    static func safeName(_ title: String) -> String {
        title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
    }

    static func unusedURL(named name: String, in folder: URL) -> URL {
        var url = folder.appendingPathComponent(name + ".mp4")
        var counter = 1
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(name) (\(counter)).mp4")
            counter += 1
        }
        return url
    }

    static func showSharePicker(for url: URL) {
        guard let view = NSApp.keyWindow?.contentView else { return }
        let center = CGRect(x: view.bounds.midX - 1, y: view.bounds.midY, width: 2, height: 2)
        NSSharingServicePicker(items: [url]).show(relativeTo: center, of: view, preferredEdge: .minY)
    }
}

extension ExportOptions {
    /// The quality the video was recorded at, with its edits and nothing else.
    @MainActor
    init(recordedAs video: VideoRecord) {
        let recorded = VideoQuality(rawValue: video.recordingQuality ?? "")
        self.init(quality: recorded ?? .high, recordingQuality: recorded)
    }
}
