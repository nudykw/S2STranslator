import CoreAudio
import Foundation

/// Primary capture (P02_01/P02_02): Core Audio process taps (macOS 14.2+),
/// no driver, no aggregate the user has to configure. Captures one app
/// (exclusive) or all system audio. Output is mono 16 kHz Float32.
public final class CoreAudioTapsCapture: AudioCapture, @unchecked Sendable {
    public enum Target: Sendable {
        /// "All apps" — global tap excluding nothing.
        case system
        /// One app's Core Audio process object.
        case process(AudioObjectID)
    }

    private let target: Target
    private let queue = SampleQueue()
    private var tapID: AudioObjectID = kAudioObjectUnknown
    private var aggregateID: AudioObjectID = kAudioObjectUnknown
    private var ioProcID: AudioDeviceIOProcID?
    private var resampler: MonoResampler?
    private var running = false

    public init(target: Target) {
        self.target = target
    }

    public var sourceDescription: String {
        switch target {
        case .system: return "All apps (system audio)"
        case .process: return "App (Core Audio tap)"
        }
    }

    public func start() async throws {
        if #available(macOS 14.2, *) {
            try startTap()
        } else {
            throw CaptureError.unsupportedSystem("Core Audio Taps (requires macOS 14.2+)")
        }
    }

    @available(macOS 14.2, *)
    private func startTap() throws {
        guard SystemPermissions.isProcessTapSupported else {
            throw CaptureError.unsupportedSystem("Core Audio Taps (requires macOS 14.2+)")
        }
        // Taps are covered by the "Screen Recording & System Audio" grant.
        guard SystemPermissions.hasScreenRecording else {
            throw CaptureError.permissionDenied
        }

        let description: CATapDescription
        let exclusive: Bool
        switch target {
        case .system:
            // Exclude our own process: the global tap would otherwise capture
            // the translation we just played back (self-capture feedback loop).
            let ownObjects = AudioApps.objectIDs(forPID: getpid())
            description = CATapDescription(stereoGlobalTapButExcludeProcesses: ownObjects)
            // Global tap: exclusive must be true, otherwise silence (verified).
            exclusive = true
        case .process(let objectID):
            description = CATapDescription(
                stereoMixdownOfProcesses: [objectID]
            )
            // Per-app tap: exclusive must be false, otherwise silence (verified).
            exclusive = false
        }
        description.name = "S2STranslator Tap"
        description.uuid = UUID()
        description.isPrivate = true
        description.isExclusive = exclusive

        var tap = AudioObjectID(kAudioObjectUnknown)
        let tapStatus = AudioHardwareCreateProcessTap(description, &tap)
        guard tapStatus == noErr else {
            throw CaptureError.tapCreationFailed(tapStatus)
        }
        self.tapID = tap

        let aggregateUID = UUID().uuidString
        let aggregateProperties: [String: Any] = [
            kAudioAggregateDeviceNameKey: "S2STranslator Tap Aggregate",
            kAudioAggregateDeviceUIDKey: aggregateUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceSubDeviceListKey: [] as [Any],
            kAudioAggregateDeviceTapListKey: [
                [
                    kAudioSubTapUIDKey: description.uuid.uuidString,
                    kAudioSubTapDriftCompensationKey: false,
                ]
            ],
        ]
        var aggregate = AudioObjectID(kAudioObjectUnknown)
        let aggregateStatus = AudioHardwareCreateAggregateDevice(
            aggregateProperties as CFDictionary, &aggregate
        )
        guard aggregateStatus == noErr else {
            if #available(macOS 14.2, *) { AudioHardwareDestroyProcessTap(tap) }
            tapID = kAudioObjectUnknown
            throw CaptureError.tapCreationFailed(aggregateStatus)
        }
        self.aggregateID = aggregate

        let asbd = try Self.streamFormat(for: aggregate)
        if ProcessInfo.processInfo.environment["S2ST_DEBUG"] != nil {
            FileHandle.standardError.write(Data("DEBUG asbd rate=\(asbd.mSampleRate) ch=\(asbd.mChannelsPerFrame) fmt=\(asbd.mFormatFlags) bits=\(asbd.mBitsPerChannel)\n".utf8))
        }
        guard let resampler = MonoResampler(asbd: asbd) else {
            cleanup()
            throw CaptureError.captureFailed(
                "unsupported stream format (rate \(asbd.mSampleRate), channels \(asbd.mChannelsPerFrame))"
            )
        }
        self.resampler = resampler

        var device = aggregate
        var procID: AudioDeviceIOProcID?
        let ioStatus = AudioDeviceCreateIOProcIDWithBlock(
            &procID, device, nil
        ) { [weak self] _, inputData, _, _, _ in
            guard let self, let resampler = self.resampler else { return }
            let frames = Self.frameCount(in: inputData, asbd: asbd)
            let mono = resampler.convert(bufferList: inputData, frames: frames)
            if ProcessInfo.processInfo.environment["S2ST_DEBUG"] != nil, frames > 0 {
                Self.debugCount += 1
                if Self.debugCount < 4 {
                    FileHandle.standardError.write(Data("DEBUG io frames=\(frames) mono=\(mono.count) peak=\(mono.map { abs($0) }.max() ?? 0)\n".utf8))
                }
            }
            if !mono.isEmpty { self.queue.append(mono) }
        }
        guard ioStatus == noErr, let procID else {
            cleanup()
            throw CaptureError.streamStartFailed("AudioDeviceCreateIOProcIDWithBlock \(ioStatus)")
        }
        self.ioProcID = procID

        let startStatus = AudioDeviceStart(device, procID)
        guard startStatus == noErr else {
            cleanup()
            throw CaptureError.streamStartFailed("AudioDeviceStart \(startStatus)")
        }
        running = true
    }

    public func stop() async {
        if running, let procID = ioProcID, aggregateID != kAudioObjectUnknown {
            AudioDeviceStop(aggregateID, procID)
            running = false
        }
        queue.finish()
    }

    public func close() {
        if let procID = ioProcID, aggregateID != kAudioObjectUnknown {
            AudioDeviceStop(aggregateID, procID)
            running = false
        }
        queue.finish()
        cleanup()
    }

    private func cleanup() {
        if let procID = ioProcID, aggregateID != kAudioObjectUnknown {
            AudioDeviceDestroyIOProcID(aggregateID, procID)
        }
        ioProcID = nil
        if aggregateID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(aggregateID)
            aggregateID = kAudioObjectUnknown
        }
        if tapID != kAudioObjectUnknown {
            if #available(macOS 14.2, *) { AudioHardwareDestroyProcessTap(tapID) }
            tapID = kAudioObjectUnknown
        }
        resampler = nil
    }

    public func read(samples: Int) throws -> [Float] {
        queue.read(samples: samples)
    }

    // MARK: - Core Audio helpers

    private static func streamFormat(for device: AudioObjectID) throws -> AudioStreamBasicDescription {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamFormat,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var asbd = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &asbd)
        guard status == noErr else {
            throw CaptureError.streamStartFailed("failed to get stream format (\(status))")
        }
        return asbd
    }

    nonisolated(unsafe) private static var debugCount = 0

    private static func frameCount(
        in inputData: UnsafePointer<AudioBufferList>?,
        asbd: AudioStreamBasicDescription
    ) -> Int {
        guard let inputData else { return 0 }
        let abl = UnsafeMutableAudioBufferListPointer(
            UnsafeMutablePointer(mutating: inputData)
        )
        guard let first = abl.first else { return 0 }
        let channels = max(1, Int(asbd.mChannelsPerFrame))
        let bytesPerFrame = (asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0
            ? MemoryLayout<Float>.size * max(1, abl.count)
            : MemoryLayout<Float>.size * channels
        return Int(first.mDataByteSize) / max(1, bytesPerFrame)
    }
}
