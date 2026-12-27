import AVFoundation
import CoreMedia
import Foundation
import ScreenCaptureKit

/// Fallback capture (P02_02): ScreenCaptureKit system audio, whole-system
/// only (per-app is Core Audio Taps' job). Requires Screen Recording
/// permission; no system picker — a direct display filter.
public final class ScreenCaptureAudioCapture: NSObject, AudioCapture, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    private let queue = SampleQueue()
    private var stream: SCStream?
    private let sampleQueue = DispatchQueue(label: "s2st.sckit.audio")
    private var resampler: MonoResampler?
    private var running = false

    public override init() {
        super.init()
    }

    private func debugLog(_ message: String) {
        if ProcessInfo.processInfo.environment["S2ST_DEBUG"] != nil {
            FileHandle.standardError.write(Data("SCKIT \(message)\n".utf8))
        }
    }

    public var sourceDescription: String { "All apps (ScreenCaptureKit)" }

    public func start() async throws {
        guard SystemPermissions.hasScreenRecording else {
            throw CaptureError.permissionDenied
        }
        let content: SCShareableContent
        do {
            content = try await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: false
            )
        } catch {
            throw CaptureError.streamStartFailed(error.localizedDescription)
        }
        guard let display = content.displays.first else {
            throw CaptureError.captureFailed("no display found for capture")
        }

        let filter = SCContentFilter(display: display, excludingWindows: [])
        let configuration = SCStreamConfiguration()
        configuration.capturesAudio = true
        configuration.excludesCurrentProcessAudio = true
        configuration.sampleRate = 48_000
        configuration.channelCount = 2
        // Minimal video part: audio capture is the only purpose.
        configuration.width = 2
        configuration.height = 2
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 1)

        guard let resampler = MonoResampler(sampleRate: 48_000, channels: 2, interleaved: false) else {
            throw CaptureError.captureFailed("failed to create 48k→16k converter")
        }
        self.resampler = resampler

        debugLog("content ok")
        let stream = SCStream(filter: filter, configuration: configuration, delegate: self)
        try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: sampleQueue)
        debugLog("audio output added")
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: sampleQueue)
        self.stream = stream

        debugLog("starting stream")
        do {
            try await stream.startCapture()
        } catch {
            throw CaptureError.streamStartFailed(error.localizedDescription)
        }
        running = true
        debugLog("started")
    }

    public func stop() async {
        guard running, let stream else { return }
        running = false
        try? await stream.stopCapture()
        queue.finish()
    }

    public func close() {
        if running, let stream {
            running = false
            // close() is sync; the stream's own deinit stops capture.
            Task { try? await stream.stopCapture() }
        }
        queue.finish()
        stream = nil
        resampler = nil
    }

    public func read(samples: Int) throws -> [Float] {
        queue.read(samples: samples)
    }

    // MARK: - SCStreamOutput

    public func stream(
        _ stream: SCStream,
        didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
        of type: SCStreamOutputType
    ) {
        guard type == .audio, let resampler else { return }
        debugLog("sample \(CMSampleBufferGetNumSamples(sampleBuffer))")
        guard CMSampleBufferGetFormatDescription(sampleBuffer) != nil else { return }
        let frames = CMSampleBufferGetNumSamples(sampleBuffer)
        guard frames > 0 else { return }

        guard let formatDescription = CMSampleBufferGetFormatDescription(sampleBuffer),
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(formatDescription) else {
            return
        }
        var blockBuffer: CMBlockBuffer?
        var needed = 0
        _ = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            sampleBuffer,
            bufferListSizeNeededOut: &needed,
            bufferListOut: nil,
            bufferListSize: 0,
            blockBufferAllocator: nil,
            blockBufferMemoryAllocator: nil,
            flags: 0,
            blockBufferOut: nil
        )
        guard needed > 0 else { return }
        let raw = UnsafeMutableRawPointer.allocate(
            byteCount: needed, alignment: MemoryLayout<AudioBufferList>.alignment
        )
        defer { raw.deallocate() }
        let ablPointer = raw.assumingMemoryBound(to: AudioBufferList.self)
        let status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            sampleBuffer,
            bufferListSizeNeededOut: nil,
            bufferListOut: ablPointer,
            bufferListSize: needed,
            blockBufferAllocator: nil,
            blockBufferMemoryAllocator: nil,
            flags: kCMSampleBufferFlag_AudioBufferList_Assure16ByteAlignment,
            blockBufferOut: &blockBuffer
        )
        guard status == noErr else {
            debugLog("ABL status \(status)")
            return
        }
        let abl = UnsafeMutableAudioBufferListPointer(ablPointer)
        debugLog("asbd rate=\(asbd.pointee.mSampleRate) ch=\(asbd.pointee.mChannelsPerFrame) flags=\(asbd.pointee.mFormatFlags) buffers=\(abl.count) needed=\(needed)")
        let mono = resampler.convert(abl: abl, frames: frames)
        if !mono.isEmpty { queue.append(mono) }
    }

    public func stream(_ stream: SCStream, didStopWithError error: Error) {
        queue.finish()
    }
}
