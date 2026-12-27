import AVFoundation
import CoreAudio
import Foundation

/// Playback of mixed mono 16 kHz audio via AVAudioEngine.
///
/// `deviceName == nil` / `"default"` / empty → follows the system default
/// output device and automatically re-routes when it changes (plugging in
/// headphones, switching output in System Settings). An explicit device
/// name pins the output.
public final class AudioOutput: @unchecked Sendable {
    public enum OutputError: Error, LocalizedError, Sendable {
        case deviceNotFound(String)
        case engineStartFailed(String)

        public var errorDescription: String? {
            switch self {
            case .deviceNotFound(let name):
                return "Output audio device not found: \(name)"
            case .engineStartFailed(let why):
                return "Failed to start audio output: \(why)"
            }
        }
    }

    private var engine = AVAudioEngine()
    private var player = AVAudioPlayerNode()
    private let format: AVAudioFormat
    /// nil → follow the system default output device.
    private let explicitDevice: CoreAudioDevices.OutputDevice?
    private let lock = NSLock()
    private var started = false
    private var configObserver: NSObjectProtocol?

    private static var debugEnabled: Bool {
        ProcessInfo.processInfo.environment["S2ST_DEBUG"] != nil
    }

    private static func debug(_ message: String) {
        guard debugEnabled else { return }
        FileHandle.standardError.write(Data("AUDIO \(message)\n".utf8))
    }

    public init(deviceName: String? = nil) throws {
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: Double(WAVFile.sampleRate),
            channels: 1,
            interleaved: false
        ) else {
            throw OutputError.engineStartFailed("failed to create 16 kHz mono format")
        }
        self.format = format

        if let deviceName, !deviceName.isEmpty, deviceName.lowercased() != "default" {
            guard let device = CoreAudioDevices.findOutput(named: deviceName) else {
                throw OutputError.deviceNotFound(deviceName)
            }
            self.explicitDevice = device
        } else {
            self.explicitDevice = nil
        }

        buildGraph()
        installConfigurationObserver()
    }

    deinit {
        if let configObserver {
            NotificationCenter.default.removeObserver(configObserver)
        }
    }

    /// Attach the player and connect it. When following the default device
    /// no explicit device is set: AVAudioEngine uses the system output.
    private func buildGraph() {
        engine.attach(player)
        // Same order as the working smoke player (s2st play): attach the
        // player, then switch the output device, then connect the graph.
        if let device = explicitDevice, let unit = engine.outputNode.audioUnit {
            var deviceID = device.id
            let status = AudioUnitSetProperty(
                unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                &deviceID, UInt32(MemoryLayout<AudioObjectID>.size)
            )
            Self.debug("set device \(device.name) id=\(device.id) status=\(status)")
            if status != noErr {
                // Not fatal at init; the engine still starts on the default.
                Self.debug("device switch failed, continuing on default")
            }
        }
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    private func installConfigurationObserver() {
        guard explicitDevice == nil else { return }
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleConfigurationChange()
        }
    }

    /// The system default output changed (headphones plugged/unplugged,
    /// System Settings switch). AVAudioEngine stops; rebuild the graph on
    /// the new device and keep playing if we were running.
    private func handleConfigurationChange() {
        lock.lock()
        defer { lock.unlock() }
        guard started else { return }
        Self.debug("configuration change → rebuilding engine")
        player.stop()
        engine.stop()
        engine = AVAudioEngine()
        player = AVAudioPlayerNode()
        buildGraph()
        do {
            try engine.start()
            player.play()
            Self.debug("restarted: engine=\(engine.isRunning) player=\(player.isPlaying)")
        } catch {
            Self.debug("restart failed: \(error.localizedDescription)")
        }
    }

    public func start() throws {
        lock.lock()
        defer { lock.unlock() }
        guard !started else { return }
        do {
            try engine.start()
            player.play()
            started = true
            Self.debug("started engine=\(engine.isRunning) player=\(player.isPlaying) outRate=\(engine.outputNode.outputFormat(forBus: 0).sampleRate)")
        } catch {
            throw OutputError.engineStartFailed(error.localizedDescription)
        }
    }

    /// Queue samples for playback (plays in order).
    public func enqueue(_ samples: [Float]) {
        guard !samples.isEmpty else { return }
        guard let buffer = AVAudioPCMBuffer(
            pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)
        ) else { return }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            buffer.floatChannelData?[0].update(from: source.baseAddress!, count: samples.count)
        }
        lock.lock()
        defer { lock.unlock() }
        if !started {
            try? startLocked()
        }
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }

    private func startLocked() throws {
        guard !started else { return }
        do {
            try engine.start()
            player.play()
            started = true
        } catch {
            throw OutputError.engineStartFailed(error.localizedDescription)
        }
    }

    public func stop() {
        lock.lock()
        defer { lock.unlock() }
        guard started else { return }
        player.stop()
        engine.stop()
        started = false
    }

    /// True while the player has audio queued or playing.
    public var isPlaying: Bool {
        lock.lock()
        defer { lock.unlock() }
        return started && player.isPlaying
    }
}
