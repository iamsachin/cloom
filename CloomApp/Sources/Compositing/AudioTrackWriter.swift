import AVFoundation
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "AudioTrackWriter")

/// Writes one audio track without gaps and in one format.
/// While a track is empty AVAssetWriter writes no fragments, so a crash would lose the whole recording,
/// and a change of format halfway garbles the sound.
struct AudioTrackWriter {
    let input: AVAssetWriterInput
    private var converter: AVAudioConverter?
    private var writtenUntil = CMTime.zero

    private static let format = AVAudioFormat(
        commonFormat: .pcmFormatFloat32, sampleRate: 48_000, channels: 2, interleaved: true
    )!
    private static let tolerance = CMTime(value: 960, timescale: 48_000) // 20 ms

    init(input: AVAssetWriterInput) {
        self.input = input
    }

    mutating func append(_ sample: CMSampleBuffer, at time: CMTime) {
        // Already covered by silence, or a repeat
        guard time > writtenUntil - Self.tolerance, let buffer = convert(sample) else { return }
        if time > writtenUntil + Self.tolerance { fillSilence(until: time) }
        write(buffer)
    }

    mutating func fillSilence(until time: CMTime) {
        while writtenUntil < time {
            let missing = CMTimeConvertScale(time - writtenUntil, timescale: 48_000, method: .default).value
            let frames = AVAudioFrameCount(min(missing, 48_000))
            guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: frames) else { return }
            buffer.frameLength = frames
            memset(buffer.floatChannelData![0], 0, Int(frames) * MemoryLayout<Float>.size * 2)
            guard write(buffer) else { return }
        }
    }

    // MARK: - Private

    @discardableResult
    private mutating func write(_ buffer: AVAudioPCMBuffer) -> Bool {
        guard buffer.frameLength > 0 else { return true }
        guard input.isReadyForMoreMediaData,
              let sample = Self.sampleBuffer(from: buffer, at: writtenUntil),
              input.append(sample) else { return false }
        writtenUntil = writtenUntil + CMTime(value: CMTimeValue(buffer.frameLength), timescale: 48_000)
        return true
    }

    private mutating func convert(_ sample: CMSampleBuffer) -> AVAudioPCMBuffer? {
        guard let description = CMSampleBufferGetFormatDescription(sample) else { return nil }
        let source = AVAudioFormat(cmAudioFormatDescription: description)
        let frames = AVAudioFrameCount(CMSampleBufferGetNumSamples(sample))
        guard frames > 0, let original = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: frames) else { return nil }
        original.frameLength = frames
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(
            sample, at: 0, frameCount: Int32(frames), into: original.mutableAudioBufferList
        ) == noErr else { return nil }

        if converter?.inputFormat != source {
            converter = AVAudioConverter(from: source, to: Self.format)
            // One microphone channel plays on both sides
            if source.channelCount == 1 { converter?.channelMap = [0, 0] }
        }
        let capacity = AVAudioFrameCount(Double(frames) * 48_000 / source.sampleRate) + 64
        guard let converter, let result = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: capacity) else { return nil }

        nonisolated(unsafe) var pending: AVAudioPCMBuffer? = original
        var error: NSError?
        converter.convert(to: result, error: &error) { _, status in
            status.pointee = pending == nil ? .noDataNow : .haveData
            defer { pending = nil }
            return pending
        }
        if let error { logger.error("Audio conversion failed: \(error)") }
        return error == nil ? result : nil
    }

    private static func sampleBuffer(from buffer: AVAudioPCMBuffer, at time: CMTime) -> CMSampleBuffer? {
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 48_000), presentationTimeStamp: time, decodeTimeStamp: .invalid
        )
        var sample: CMSampleBuffer?
        CMSampleBufferCreate(
            allocator: nil, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil, refcon: nil,
            formatDescription: format.formatDescription, sampleCount: CMItemCount(buffer.frameLength),
            sampleTimingEntryCount: 1, sampleTimingArray: &timing,
            sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sample
        )
        guard let sample, CMSampleBufferSetDataBufferFromAudioBufferList(
            sample, blockBufferAllocator: nil, blockBufferMemoryAllocator: nil, flags: 0,
            bufferList: buffer.audioBufferList
        ) == noErr else { return nil }
        return sample
    }
}
