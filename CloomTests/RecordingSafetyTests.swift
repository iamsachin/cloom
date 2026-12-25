import AVFoundation
import Foundation
import Testing
@testable import Cloom

@Suite("Recording safety")
struct RecordingSafetyTests {
    @Test func leftoverSegmentsAreGroupedPerRecordingAndInOrder() throws {
        let folder = try TestVideo.directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let names = [
            RecordingSegment.fileName(session: "a", index: 10),
            RecordingSegment.fileName(session: "a", index: 2),
            RecordingSegment.fileName(session: "b", index: 0),
            "cloom_norm_0.mp4", "notes.txt",
        ]
        for name in names { try Data().write(to: folder.appendingPathComponent(name)) }

        let found = RecordingSegment.unfinishedRecordings(in: folder).map { $0.map(\.lastPathComponent) }
        #expect(found == [[names[1], names[0]], [names[2]]])
    }

    @Test func pausedTimeDoesNotCount() {
        let start = Date(timeIntervalSince1970: 1000)
        let now = start.addingTimeInterval(60)
        #expect(RecordingState.recording(startedAt: start).elapsed(at: now, minus: 20) == 40)
        let pausedAt = start.addingTimeInterval(30)
        #expect(RecordingState.paused(startedAt: start, pausedAt: pausedAt).elapsed(at: now, minus: 10) == 20)
        #expect(RecordingState.idle.elapsed(at: now, minus: 0) == 0)
    }

    @Test func rewindingTwiceKeepsTheShorterLength() {
        var segment = RecordingSegment(url: URL(fileURLWithPath: "/none"), index: 0, duration: 10)
        #expect(segment.keptDuration == 10)
        segment.effectiveDuration = 6
        #expect(segment.keptDuration == 6)
    }

    /// A crash never calls finish(), so the file must already be readable while it is being written.
    @Test func anUnfinishedRecordingCanBePlayed() async throws {
        let folder = try TestVideo.directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("recording.mp4")
        let size = CGSize(width: 320, height: 180)
        let writer = try VideoWriter(outputURL: url, settings: .fromDefaults(), width: 320, height: 180)
        await writer.start()
        nonisolated(unsafe) let buffer = try TestVideo.pixelBuffer(color: (255, 0, 0), size: size)
        for frame in 0..<Int64(140) {
            try await Task.sleep(for: .milliseconds(5))
            await writer.appendVideo(buffer, pts: CMTime(value: frame, timescale: 10))
        }
        try await Task.sleep(for: .seconds(1))

        let copy = folder.appendingPathComponent("after-crash.mp4")
        try FileManager.default.copyItem(at: url, to: copy)
        #expect(try await AVURLAsset(url: copy).load(.duration).seconds >= 5)

        await writer.finish()
        #expect(abs(try await AVURLAsset(url: url).load(.duration).seconds - 14) < 0.5)
        #expect(try await TestVideo.shade(of: url, atSeconds: 13, x: 0.5, y: 0.5) == .red)
    }

    /// The microphone is switched on after 4 s and has its own format.
    @Test func soundThatStartsLateIsKeptInPlace() async throws {
        let folder = try TestVideo.directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("recording.mp4")
        let writer = try VideoWriter(outputURL: url, settings: .fromDefaults(), width: 320, height: 180)
        await writer.start()
        nonisolated(unsafe) let buffer = try TestVideo.pixelBuffer(color: (255, 0, 0), size: CGSize(width: 320, height: 180))
        for frame in 0..<Int64(100) {
            try await Task.sleep(for: .milliseconds(5))
            let time = CMTime(value: frame, timescale: 10)
            await writer.appendVideo(buffer, pts: time)
            guard frame >= 40 else { continue }
            nonisolated(unsafe) let tone = try TestVideo.tone(at: time, sampleRate: 44_100, seconds: 0.1)
            await writer.appendAudio(tone, sourceType: .microphone)
        }
        await writer.finish()

        let audio = URL(fileURLWithPath: try await extractAudioFromVideo(videoPath: url.path))
        defer { try? FileManager.default.removeItem(at: audio) }
        #expect(await hasSound(audioPath: audio.path))
        let silent = try detectSilence(audioPath: audio.path, thresholdDb: -40, minDurationMs: 300)
        #expect(silent.count == 1)
        #expect(abs((silent.first?.startMs ?? 0) - 0) < 150)
        #expect(abs((silent.first?.endMs ?? 0) - 4000) < 150)
    }

    @Test func aMutedRecordingHasNoSound() async throws {
        let folder = try TestVideo.directory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("recording.mp4")
        let writer = try VideoWriter(outputURL: url, settings: .fromDefaults(), width: 320, height: 180)
        await writer.start()
        nonisolated(unsafe) let buffer = try TestVideo.pixelBuffer(color: (255, 0, 0), size: CGSize(width: 320, height: 180))
        for frame in 0..<Int64(40) {
            try await Task.sleep(for: .milliseconds(5))
            await writer.appendVideo(buffer, pts: CMTime(value: frame, timescale: 10))
        }
        await writer.finish()
        let audio = URL(fileURLWithPath: try await extractAudioFromVideo(videoPath: url.path))
        defer { try? FileManager.default.removeItem(at: audio) }
        #expect(await hasSound(audioPath: audio.path) == false)
    }
}

@Suite("Library dates")
struct LibraryDateTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()

    private func label(daysAgo days: Double) -> String {
        let now = Date(timeIntervalSince1970: 1_798_000_000) // 23 December 2026
        return now.addingTimeInterval(-days * 86_400).libraryLabel(now: now, calendar: calendar)
    }

    @Test func recentIsRelativeAndOlderIsADate() {
        #expect(label(daysAgo: 0) == "Just now")
        #expect(label(daysAgo: 2).contains("2"))
        #expect(label(daysAgo: 2) != label(daysAgo: 8))
        #expect(label(daysAgo: 8).contains("15"))
        #expect(!label(daysAgo: 8).contains("2026"))
        #expect(label(daysAgo: 400).contains("2025"))
    }
}
