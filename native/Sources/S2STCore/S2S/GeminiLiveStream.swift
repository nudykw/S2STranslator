import AVFoundation
import Foundation
import OSLog

/// Continuous streaming session with Gemini Live Translate
/// (P03_07 Stage 3b). Replaces the per-phrase mode for `engine.mode:
/// direct`: one persistent WebSocket gets the live capture chunks
/// (16 kHz mono float) and streams translated audio (24 kHz PCM)
/// back — no VAD phrase slicing, so the translation is not chopped
/// into 2 s fragments.
///
/// Lifecycle: `start()` spawns a sender loop; `feed(_:)` appends
/// capture samples (the sender drains 100 ms chunks); the receive
/// loop resamples 24 kHz → 16 kHz and calls `onAudio` per chunk.
/// A dropped/idle session (Live API closes after 120 s of silence)
/// is reopened on the next audio automatically.
public final class GeminiLiveStream: @unchecked Sendable {
    public var onAudio: (@Sendable ([Float]) -> Void)?
    public var onError: (@Sendable (String) -> Void)?

    private let keyStore: APIKeyStore
    private let target: String
    private let lock = NSLock()
    private var task: URLSessionWebSocketTask?
    private var session: URLSession?
    private var receiveTask: Task<Void, Never>?
    private var loopTask: Task<Void, Never>?
    private var resampler: MonoResampler?
    private var pending: [Float] = []
    private var setupDone = false
    private var stopped = false
    private var lastReportedError: String?
    private var audioChunkCount = 0
    private var debugChunkCounter = 0
    private var agc = InputAGC()
    private static let log = Logger(subsystem: "local.s2st.translator", category: "pipeline")

    public init(keyStore: APIKeyStore, target: String) {
        self.keyStore = keyStore
        self.target = target
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: GeminiLiveTranslate.outputSampleRate,
            channels: 1,
            interleaved: false
        )!
        self.resampler = MonoResampler(inputFormat: format)
    }

    // MARK: - Public API

    public func start() {
        lock.withLock {
            stopped = false
            pending.removeAll()
        }
        loopTask = Task.detached(priority: .userInitiated) { [weak self] in
            await self?.runSenderLoop()
        }
    }

    /// Append captured mono 16 kHz samples (called from the capture loop).
    public func feed(_ samples: [Float]) {
        guard !samples.isEmpty else { return }
        lock.withLock {
            guard !stopped else { return }
            pending.append(contentsOf: samples)
        }
    }

    public func stop() {
        lock.withLock {
            stopped = true
            pending.removeAll()
        }
        loopTask?.cancel()
        teardown()
    }

    // MARK: - Sender loop

    private func runSenderLoop() async {
        while !Task.isCancelled {
            if lock.withLock({ stopped }) { return }
            let connected = lock.withLock { task != nil && setupDone }
            if !connected {
                let hasTask = lock.withLock { task != nil }
                if !hasTask {
                    do {
                        try await openSession()
                    } catch {
                        report(error)
                        try? await Task.sleep(nanoseconds: 1_000_000_000)
                    }
                } else {
                    try? await Task.sleep(nanoseconds: 25_000_000)
                }
                continue
            }
            let chunk = nextChunk()
            if chunk.isEmpty {
                try? await Task.sleep(nanoseconds: 40_000_000)
                continue
            }
            do {
                try await sendAudio(chunk)
            } catch {
                report(error)
                teardown()
                try? await Task.sleep(nanoseconds: 300_000_000)
            }
        }
    }

    private func nextChunk() -> [Float] {
        let chunk: [Float] = lock.withLock {
            guard !pending.isEmpty else { return [] }
            let count = min(pending.count, 1600)  // 100 ms
            let chunk = Array(pending.prefix(count))
            pending.removeFirst(count)
            return chunk
        }
        guard !chunk.isEmpty else { return chunk }
        // Gemini's voice replication follows the input loudness — keep the
        // model input at a steady level (a quiet source app made the
        // translated voice quieter after a restart).
        return agc.process(chunk)
    }

    // MARK: - Connection

    private func openSession() async throws {
        guard let apiKey = keyStore.key() else { throw S2SError.noAPIKey }
        let opener = SocketOpener()
        let newSession = URLSession(
            configuration: .ephemeral, delegate: opener, delegateQueue: nil
        )
        let newTask = newSession.webSocketTask(
            with: GeminiLiveTranslate.websocketURL(apiKey: apiKey)
        )
        lock.withLock {
            session = newSession
            task = newTask
            setupDone = false
        }
        newTask.resume()
        try await opener.waitForOpen()
        try await GeminiLiveTranslate.sendJSON(
            newTask, GeminiLiveTranslate.setupMessage(target: target)
        )
        let receiver = Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            await self.receiveLoop(newTask)
        }
        lock.withLock { receiveTask = receiver }
        // Wait for setupComplete before streaming audio.
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            let state = lock.withLock { (setupDone, task === newTask) }
            if state.0 {
                Self.log.info("direct stream: session ready (target=\(self.target, privacy: .public))")
                return
            }
            if !state.1 { throw S2SError.connection("socket closed during setup") }
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        throw S2SError.timeout
    }

    private func teardown() {
        let (task, session, receiver) = lock.withLock {
            let t = self.task
            let s = self.session
            let r = self.receiveTask
            self.task = nil
            self.session = nil
            self.receiveTask = nil
            self.setupDone = false
            return (t, s, r)
        }
        receiver?.cancel()
        task?.cancel(with: .goingAway, reason: nil)
        session?.invalidateAndCancel()
    }

    private func receiveLoop(_ socket: URLSessionWebSocketTask) async {
        while !Task.isCancelled {
            do {
                let message = try await socket.receive()
                let data: Data
                switch message {
                case .data(let d): data = d
                case .string(let text): data = Data(text.utf8)
                @unknown default: continue
                }
                switch GeminiLiveTranslate.parseServerMessage(data) {
                case .setupComplete:
                    lock.withLock { if task === socket { setupDone = true } }
                case .audio(let pcm24):
                    handleAudio(pcm24)
                case .error(let message):
                    report(S2SError.connection(message))
                case .turnComplete, .ignored:
                    break
                }
            } catch {
                lock.withLock {
                    if task === socket { setupDone = false }
                }
                return
            }
        }
    }

    // MARK: - Audio in / out

    private func sendAudio(_ samples: [Float]) async throws {
        guard let current = lock.withLock({ task }) else {
            throw S2SError.connection("socket is not connected")
        }
        let data = GeminiLiveTranslate.pcm16(from: samples)
        try await GeminiLiveTranslate.sendJSON(
            current, GeminiLiveTranslate.audioChunkMessage(data: data)
        )
    }

    /// 24 kHz Int16 PCM from the server → 16 kHz Float via the stateful
    /// resampler, emitted through `onAudio`.
    private func handleAudio(_ pcm24: Data) {
        guard pcm24.count >= 2, pcm24.count % 2 == 0 else { return }
        let frames = AVAudioFrameCount(pcm24.count / 2)
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: GeminiLiveTranslate.outputSampleRate,
            channels: 1,
            interleaved: false
        ), let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let channel = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = frames
        pcm24.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            for index in 0..<Int(frames) {
                let value = raw.loadUnaligned(fromByteOffset: index * 2, as: Int16.self)
                channel[index] = Float(Int16(littleEndian: value)) / 32768
            }
        }
        let inRms = sqrt((0..<Int(frames)).reduce(0) { $0 + channel[$1] * channel[$1] } / Float(max(1, Int(frames))))
        let shouldDump = lock.withLock {
            debugChunkCounter += 1
            return debugChunkCounter % 20 == 0
        }
        if shouldDump {
            let head = pcm24.prefix(16).map { String(format: "%02x", $0) }.joined(separator: " ")
            Self.log.info("direct stream: first bytes [\(head, privacy: .public)] first channel [\(channel[0], privacy: .public), \(channel[1], privacy: .public), \(channel[2], privacy: .public), \(channel[3], privacy: .public)]")
        }
        let resampler = lock.withLock { self.resampler }
        guard let resampler else { return }
        let out = resampler.convert(buffer)
        guard !out.isEmpty else { return }
        let count: Int = lock.withLock {
            audioChunkCount += 1
            return audioChunkCount
        }
        if count == 1 || count % 20 == 0 {
            let rms = sqrt(out.reduce(0) { $0 + $1 * $1 } / Float(max(1, out.count)))
            Self.log.info("direct stream: audio chunks=\(count) samples=\(out.count) inRms=\(inRms) rms=\(rms)")
        }
        onAudio?(out)
    }

    // MARK: - Errors

    private func report(_ error: Error) {
        let message = error.localizedDescription
        let shouldEmit: Bool = lock.withLock {
            if lastReportedError == message { return false }
            lastReportedError = message
            return true
        }
        guard shouldEmit else { return }
        onError?(message)
    }
}
