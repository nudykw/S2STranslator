import AVFoundation
import Foundation
import Testing
@testable import S2STCore

struct MonoResamplerTests {
    private func makeBufferList(
        channels: [Float], frames: Int, interleaved: Bool
    ) -> (UnsafeMutableAudioBufferListPointer, Int) {
        // Single non-interleaved channel list for mono input.
        let mono = interleaved ? channels : channels
        let byteCount = frames * MemoryLayout<Float>.size
        let raw = UnsafeMutableRawPointer.allocate(
            byteCount: byteCount, alignment: MemoryLayout<Float>.alignment
        )
        let ptr = raw.assumingMemoryBound(to: Float.self)
        for i in 0..<frames { ptr[i] = mono[i] }
        let abl = AudioBufferList.allocate(maximumBuffers: 1)
        abl[0] = AudioBuffer(
            mNumberChannels: 1, mDataByteSize: UInt32(byteCount), mData: raw
        )
        return (abl, byteCount)
    }

    @Test("48 kHz mono → 16 kHz keeps one third of the samples")
    func downsample48k() throws {
        guard let resampler = MonoResampler(sampleRate: 48_000, channels: 1, interleaved: false) else {
            Issue.record("resampler init failed")
            return
        }
        let frames = 48_000
        let samples = (0..<frames).map { sin(Float($0) * 2 * .pi * 440 / 48_000) * 0.5 }
        let mono = UnsafeMutablePointer<Float>.allocate(capacity: frames)
        mono.initialize(from: samples, count: frames)
        let abl = AudioBufferList.allocate(maximumBuffers: 1)
        abl[0] = AudioBuffer(
            mNumberChannels: 1, mDataByteSize: UInt32(frames * 4), mData: mono
        )
        let out = resampler.convert(abl: abl, frames: frames)
        let expected = frames / 3
        #expect(abs(out.count - expected) <= 64)
        let rms = sqrt(out.reduce(0) { $0 + $1 * $1 } / Float(max(1, out.count)))
        // Sine with amplitude 0.5 → RMS ≈ 0.354.
        #expect(rms > 0.2 && rms < 0.45)
    }

    @Test("24 kHz PCM buffer → 16 kHz keeps amplitude (GeminiLiveStream path)")
    func pcmBuffer24k() throws {
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: 24_000, channels: 1, interleaved: false
        ), let resampler = MonoResampler(inputFormat: format) else {
            Issue.record("init failed")
            return
        }
        let frames = 24_000
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let channel = buffer.floatChannelData?[0] else {
            Issue.record("buffer alloc failed")
            return
        }
        buffer.frameLength = AVAudioFrameCount(frames)
        for i in 0..<frames { channel[i] = sin(Float(i) * 2 * .pi * 440 / 24_000) * 0.5 }
        let out = resampler.convert(buffer)
        #expect(abs(out.count - 16_000) <= 64)
        let rms = sqrt(out.reduce(0) { $0 + $1 * $1 } / Float(max(1, out.count)))
        // Sine with amplitude 0.5 → RMS ≈ 0.354.
        #expect(rms > 0.2 && rms < 0.45)
    }
}
