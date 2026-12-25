import AVFoundation
import SwiftData
import Testing
@testable import Cloom

@Suite("ExportClip")
struct ExportClipTests {
    private func clip(_ edl: EDLSnapshot, durationMs: Int64 = 10_000) -> ExportClip {
        ExportClip(title: "Test", url: URL(fileURLWithPath: "/none.mp4"), edl: edl, words: [], durationMs: durationMs)
    }

    private func blur(_ start: Int64, _ end: Int64) -> BlurRegion {
        BlurRegion(startMs: start, endMs: end, x: 0, y: 0, width: 1, height: 1)
    }

    private func times(_ clip: ExportClip, offsetMs: Int64 = 0) -> [[Int64]] {
        clip.blurRegions(offsetMs: offsetMs).map { [$0.startMs, $0.endMs] }
    }

    @Test func blurIsUnchangedWithoutEdits() {
        #expect(times(clip(EDLSnapshot(blurRegions: [blur(2000, 4000)]))) == [[2000, 4000]])
    }

    @Test func blurMovesWithTheTrimStart() {
        #expect(times(clip(EDLSnapshot(trimStartMs: 1000, blurRegions: [blur(2000, 4000)]))) == [[1000, 3000]])
    }

    @Test func cutInsideABlurLeavesNoGap() {
        let edl = EDLSnapshot(cuts: [CutRange(startMs: 3000, endMs: 5000)], blurRegions: [blur(2000, 6000)])
        #expect(times(clip(edl)) == [[2000, 3000], [3000, 4000]])
    }

    @Test func blurThatWasCutAwayIsDropped() {
        let edl = EDLSnapshot(cuts: [CutRange(startMs: 1000, endMs: 5000)], blurRegions: [blur(2000, 4000)])
        #expect(times(clip(edl)).isEmpty)
    }

    @Test func speedRoundsOutwards() {
        let edl = EDLSnapshot(blurRegions: [blur(1001, 2001)], speedMultiplier: 2)
        #expect(times(clip(edl)) == [[500, 1001]])
    }

    @Test func blurOfALaterClipStartsAfterTheEarlierOnes() {
        #expect(times(clip(EDLSnapshot(blurRegions: [blur(0, 500)])), offsetMs: 7000) == [[7000, 7500]])
    }

    @Test func outputDurationCountsTrimCutsAndSpeed() {
        let edl = EDLSnapshot(
            trimStartMs: 1000, trimEndMs: 9000, cuts: [CutRange(startMs: 2000, endMs: 4000)], speedMultiplier: 2
        )
        #expect(clip(edl).outputDurationMs == 3000)
    }
}

/// These write and read real video files.
@Suite("Edited export", .serialized)
struct EditedExportTests {
    private let blackTopLeft = BlurRegion(startMs: 0, endMs: 1000, x: 0, y: 0, width: 0.5, height: 0.5, style: .blackBox)

    private func seconds(_ url: URL) async throws -> Double {
        try await AVURLAsset(url: url).load(.duration).seconds
    }

    private func size(_ url: URL) async throws -> CGSize {
        let track = try await AVURLAsset(url: url).loadTracks(withMediaType: .video).first
        return try await #require(track).load(.naturalSize)
    }

    /// 2 s of red (320×180), then 1 s of blue in another shape (200×200).
    private func redThenBlue(in folder: URL, redEdits: EDLSnapshot, blueEdits: EDLSnapshot = EDLSnapshot()) async throws -> [ExportClip] {
        let red = folder.appendingPathComponent("red.mp4")
        let blue = folder.appendingPathComponent("blue.mp4")
        try await TestVideo.make(at: red, color: (255, 0, 0), size: CGSize(width: 320, height: 180), seconds: 2)
        try await TestVideo.make(at: blue, color: (0, 0, 255), size: CGSize(width: 200, height: 200), seconds: 1)
        return [
            ExportClip(title: "Red", url: red, edl: redEdits, words: [], durationMs: 2000),
            ExportClip(title: "Blue", url: blue, edl: blueEdits, words: [], durationMs: 1000),
        ]
    }

    @Test func stitchJoinsClipsOfDifferentSizes() async throws {
        let folder = try TestVideo.directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let clips = try await redThenBlue(in: folder, redEdits: EDLSnapshot(blurRegions: [blackTopLeft]))
        let result = folder.appendingPathComponent("result.mp4")

        var reported: [Double] = []
        try await ExportService.exportMP4(clips: clips, options: ExportOptions(quality: .high), destURL: result) { @MainActor in
            reported.append($0)
        }

        #expect(abs(try await seconds(result) - 3) < 0.15)
        #expect(try await size(result) == CGSize(width: 320, height: 180))
        // The first clip, blurred for its first second only
        #expect(try await TestVideo.shade(of: result, atSeconds: 0.5, x: 0.25, y: 0.25) == .black)
        #expect(try await TestVideo.shade(of: result, atSeconds: 0.5, x: 0.75, y: 0.75) == .red)
        #expect(try await TestVideo.shade(of: result, atSeconds: 1.5, x: 0.25, y: 0.25) == .red)
        // The second one, whole and centred, with bars at the sides and no blur
        #expect(try await TestVideo.shade(of: result, atSeconds: 2.5, x: 0.5, y: 0.5) == .blue)
        #expect(try await TestVideo.shade(of: result, atSeconds: 2.5, x: 0.5, y: 0.04) == .blue)
        #expect(try await TestVideo.shade(of: result, atSeconds: 2.5, x: 0.05, y: 0.5) == .black)
    }

    @Test func stitchedSoundStaysWithItsClip() async throws {
        let folder = try TestVideo.directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let red = try await redThenBlue(in: folder, redEdits: EDLSnapshot())[0]
        let loud = folder.appendingPathComponent("loud.mp4")
        let writer = try VideoWriter(outputURL: loud, settings: .fromDefaults(), width: 320, height: 180)
        await writer.start()
        nonisolated(unsafe) let frame = try TestVideo.pixelBuffer(color: (0, 0, 255), size: CGSize(width: 320, height: 180))
        for index in 0..<Int64(20) {
            try await Task.sleep(for: .milliseconds(5))
            let time = CMTime(value: index, timescale: 10)
            nonisolated(unsafe) let tone = try TestVideo.tone(at: time, sampleRate: 48_000, seconds: 0.1)
            await writer.appendVideo(frame, pts: time)
            await writer.appendAudio(tone, sourceType: .microphone)
        }
        await writer.finish()

        let result = folder.appendingPathComponent("result.mp4")
        let second = ExportClip(title: "Loud", url: loud, edl: EDLSnapshot(), words: [], durationMs: 2000)
        try await ExportService.exportMP4(
            clips: [red, second], options: ExportOptions(quality: .high), destURL: result
        ) { _ in }

        let audio = URL(fileURLWithPath: try await extractAudioFromVideo(videoPath: result.path))
        defer { try? FileManager.default.removeItem(at: audio) }
        let silent = try detectSilence(audioPath: audio.path, thresholdDb: -40, minDurationMs: 300)
        #expect(silent.count == 1)
        #expect(abs((silent.first?.endMs ?? 0) - 2000) < 150)
    }

    @Test func blurFollowsACutAndTheSpeed() async throws {
        let folder = try TestVideo.directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let late = BlurRegion(startMs: 1000, endMs: 2000, x: 0, y: 0, width: 1, height: 1, style: .blackBox)
        // 2 s without the first half second, at half speed: blur from 1.0 to 3.0 of 3 s
        let edits = EDLSnapshot(
            cuts: [CutRange(startMs: 0, endMs: 500)], blurRegions: [late], speedMultiplier: 0.5
        )
        let clips = try await redThenBlue(in: folder, redEdits: edits)
        let result = folder.appendingPathComponent("result.mp4")
        try await ExportService.exportMP4(clips: [clips[0]], options: ExportOptions(quality: .high), destURL: result) { _ in }

        #expect(abs(try await seconds(result) - 3) < 0.2)
        #expect(try await TestVideo.shade(of: result, atSeconds: 0.5, x: 0.5, y: 0.5) == .red)
        #expect(try await TestVideo.shade(of: result, atSeconds: 1.5, x: 0.5, y: 0.5) == .black)
        #expect(try await TestVideo.shade(of: result, atSeconds: 2.7, x: 0.5, y: 0.5) == .black)
    }

    @Test func socialRatioKeepsTheBlur() async throws {
        let folder = try TestVideo.directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let all = BlurRegion(startMs: 0, endMs: 2000, x: 0, y: 0, width: 1, height: 1, style: .blackBox)
        let clips = try await redThenBlue(in: folder, redEdits: EDLSnapshot(blurRegions: [all]))
        let result = folder.appendingPathComponent("result.mp4")
        let square = ReframeConfig(aspectRatio: .square_1_1)
        try await ExportService.exportMP4(
            clips: [clips[0]], options: ExportOptions(quality: .high, reframe: square), destURL: result
        ) { _ in }

        #expect(try await size(result) == square.outputSize)
        #expect(try await TestVideo.shade(of: result, atSeconds: 1, x: 0.5, y: 0.5) == .black)
    }

    @Test func replacesAnOlderFileButNeverTheRecording() async throws {
        let folder = try TestVideo.directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let clips = try await redThenBlue(in: folder, redEdits: EDLSnapshot())
        let result = folder.appendingPathComponent("result.mp4")
        try Data("old".utf8).write(to: result)

        try await ExportService.exportMP4(clips: [clips[0]], options: ExportOptions(quality: .high), destURL: result) { _ in }
        #expect(abs(try await seconds(result) - 2) < 0.15)
        #expect(FileManager.default.fileExists(atPath: clips[0].url.path))

        await #expect(throws: ExportService.ExportError.self) {
            try await ExportService.exportMP4(
                clips: clips, options: ExportOptions(quality: .high), destURL: clips[1].url
            ) { _ in }
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 3)
    }

    @Test @MainActor func aStitchedClipWithoutItsFileStopsTheExport() throws {
        let container = try ModelContainer(
            for: VideoRecord.self, EditDecisionList.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let main = VideoRecord(title: "Main", filePath: "/bin/ls", durationMs: 1000)
        let gone = VideoRecord(title: "Gone", filePath: "/no/such/file.mp4", durationMs: 1000)
        let edl = EditDecisionList(videoID: main.id)
        edl.stitchVideoIDs = [gone.id]
        context.insert(main)
        context.insert(gone)
        main.editDecisionList = edl
        try context.save()

        #expect(throws: ExportClip.ClipError.missingFile("Gone")) { try ExportClip.clips(for: main, in: context) }

        // Deleting it (there is no file to move to the Trash) also takes it out of the stitch list
        #expect(VideoLibraryService.deleteVideos(ids: [gone.id], from: [main, gone], context: context).isEmpty)
        #expect(try ExportClip.clips(for: main, in: context).map(\.title) == ["Main"])
    }
}
