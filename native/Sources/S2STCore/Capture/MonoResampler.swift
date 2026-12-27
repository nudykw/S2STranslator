import AVFoundation
import Foundation

/// Downmixes an audio buffer list to mono and resamples it to 16 kHz
/// (the Whisper/VAD input contract).
public final class MonoResampler: @unchecked Sendable {
    public static let targetSampleRate: Double = 16_000

    private let inputFormat: AVAudioFormat
    private let outputFormat: AVAudioFormat
    private let converter: AVAudioConverter
    private let channels: Int
    private let interleaved: Bool
    private let inputSampleRate: Double

    public init?(sampleRate: Double, channels: Int, interleaved: Bool) {
        guard sampleRate > 0, channels > 0 else { return nil }
        guard let inFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: AVAudioChannelCount(channels),
            interleaved: false
        ),
        let outFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: Self.targetSampleRate,
            channels: 1,
            interleaved: false
        ),
        let converter = AVAudioConverter(from: inFormat, to: outFormat) else {
            return nil
        }
        self.inputFormat = inFormat
        self.outputFormat = outFormat
        self.converter = converter
        self.channels = channels
        self.interleaved = interleaved
        self.inputSampleRate = sampleRate
    }

    /// Build from an arbitrary PCM buffer format (e.g. AVSpeech output,
    /// usually mono 22050 Hz Float32).
    public convenience init?(inputFormat: AVAudioFormat) {
        self.init(
            sampleRate: inputFormat.sampleRate,
            channels: Int(inputFormat.channelCount),
            interleaved: !inputFormat.isInterleaved
        )
    }

    /// Convert a PCM Float32 buffer (from AVSpeech) to mono 16 kHz.
    public func convert(_ buffer: AVAudioPCMBuffer) -> [Float] {
        let frames = Int(buffer.frameLength)
        guard frames > 0, let data = buffer.floatChannelData else { return [] }
        var mono = [Float](repeating: 0, count: frames)
        let channelCount = max(1, Int(buffer.format.channelCount))
        let usable = max(1, min(channels, channelCount))
        if buffer.format.isInterleaved {
            let base = data[0]
            for frame in 0..<frames {
                var sum: Float = 0
                for channel in 0..<usable { sum += base[frame * channelCount + channel] }
                mono[frame] = sum / Float(usable)
            }
        } else {
            for channel in 0..<usable {
                let source = data[channel]
                for frame in 0..<frames { mono[frame] += source[frame] }
            }
            let scale = 1 / Float(usable)
            for frame in 0..<frames { mono[frame] *= scale }
        }
        guard let monoBuffer = AVAudioPCMBuffer(
            pcmFormat: inputFormat, frameCapacity: AVAudioFrameCount(frames)
        ), let destination = monoBuffer.floatChannelData?[0] else { return [] }
        monoBuffer.frameLength = AVAudioFrameCount(frames)
        mono.withUnsafeBufferPointer { source in
            destination.update(from: source.baseAddress!, count: frames)
        }
        return resample(buffer: monoBuffer, frames: frames)
    }

    private func resample(buffer: AVAudioPCMBuffer, frames: Int) -> [Float] {
        let ratio = Self.targetSampleRate / inputSampleRate
        let capacity = AVAudioFrameCount(Double(frames) * ratio) + 512
        guard let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: outputFormat, frameCapacity: capacity
        ) else { return [] }
        var supplied = false
        var conversionError: NSError?
        let status = converter.convert(to: outputBuffer, error: &conversionError) { _, outStatus in
            if supplied {
                outStatus.pointee = .noDataNow
                return nil
            }
            supplied = true
            outStatus.pointee = .haveData
            return buffer
        }
        if status == .error || conversionError != nil { return [] }
        guard let outChannel = outputBuffer.floatChannelData?[0] else { return [] }
        let count = Int(outputBuffer.frameLength)
        return Array(UnsafeBufferPointer(start: outChannel, count: count))
    }

    /// Build the resampler from a device audio stream description.
    public convenience init?(asbd: AudioStreamBasicDescription) {
        guard asbd.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              asbd.mBitsPerChannel == 32,
              asbd.mSampleRate > 0,
              asbd.mChannelsPerFrame > 0 else { return nil }
        let interleaved = asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0
        self.init(
            sampleRate: asbd.mSampleRate,
            channels: Int(asbd.mChannelsPerFrame),
            interleaved: interleaved
        )
    }

    /// Convert an AudioBufferList (device stream format) into mono 16 kHz.
    public func convert(
        bufferList: UnsafePointer<AudioBufferList>,
        frames: Int
    ) -> [Float] {
        convert(
            abl: UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: bufferList)),
            frames: frames
        )
    }

    public func convert(
        abl: UnsafeMutableAudioBufferListPointer,
        frames: Int
    ) -> [Float] {
        guard frames > 0 else { return [] }

        // Downmix to mono Float32 at the input sample rate.
        var mono = [Float](repeating: 0, count: frames)
        if interleaved {
            if let first = abl.first, let data = first.mData {
                let ptr = data.assumingMemoryBound(to: Float.self)
                let stride = Int(first.mNumberChannels)
                let usableChannels = max(1, min(channels, stride))
                for frame in 0..<frames {
                    var sum: Float = 0
                    let base = frame * stride
                    for ch in 0..<usableChannels { sum += ptr[base + ch] }
                    mono[frame] = sum / Float(usableChannels)
                }
            }
        } else {
            let usableChannels = min(channels, abl.count)
            if usableChannels > 0 {
                for ch in 0..<usableChannels {
                    guard let data = abl[ch].mData else { continue }
                    let ptr = data.assumingMemoryBound(to: Float.self)
                    for frame in 0..<min(frames, Int(abl[ch].mDataByteSize) / MemoryLayout<Float>.size) {
                        mono[frame] += ptr[frame]
                    }
                }
                let scale = 1 / Float(usableChannels)
                for frame in 0..<frames { mono[frame] *= scale }
            }
        }

        guard let inputBuffer = AVAudioPCMBuffer(
            pcmFormat: inputFormat, frameCapacity: AVAudioFrameCount(frames)
        ), let monoChannel = inputBuffer.floatChannelData?[0] else {
            return []
        }
        inputBuffer.frameLength = AVAudioFrameCount(frames)
        mono.withUnsafeBufferPointer { src in
            monoChannel.update(from: src.baseAddress!, count: frames)
        }

        // Resample to 16 kHz.
        let ratio = Self.targetSampleRate / inputSampleRate
        let capacity = AVAudioFrameCount(Double(frames) * ratio) + 512
        guard let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: outputFormat, frameCapacity: capacity
        ) else { return [] }
        var supplied = false
        var conversionError: NSError?
        let status = converter.convert(to: outputBuffer, error: &conversionError) { _, outStatus in
            if supplied {
                outStatus.pointee = .noDataNow
                return nil
            }
            supplied = true
            outStatus.pointee = .haveData
            return inputBuffer
        }
        if status == .error || conversionError != nil {
            return []
        }
        guard let outChannel = outputBuffer.floatChannelData?[0] else { return [] }
        let count = Int(outputBuffer.frameLength)
        return Array(UnsafeBufferPointer(start: outChannel, count: count))
    }
}
