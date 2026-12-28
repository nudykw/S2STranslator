import AVFoundation
import Foundation

/// Direct speech-to-speech via the Gemini Live Translate API
/// (P03_07 Stage 3). One WebSocket session per phrase:
/// `setup` → `setupComplete` → `realtimeInput` audio chunks
/// (16 kHz 16-bit mono PCM) → `audioStreamEnd` → collect 24 kHz
/// PCM `inlineData` chunks until `turnComplete` → resample to 16 kHz.
///
/// Audio leaves the Mac — this mode is opt-in (`engine.mode: direct`),
/// off by default, and requires a Gemini API key in the Keychain.
/// Protocol reference: ai.google.dev/gemini-api/docs/live-api/live-translate
/// (verified 2026-12-28).
public final class GeminiLiveTranslate: SpeechToSpeech, @unchecked Sendable {
    public static let model = "models/gemini-4-live-translate"
    public static let inputSampleRate: Double = 16_000
    public static let outputSampleRate: Double = 24_000
    /// 100 ms of 16 kHz 16-bit mono audio.
    public static let chunkBytes = 3200
    /// The Live API closes a session after 120 s of inactivity; a
    /// phrase translation must finish well before that.
    public static let sessionTimeout: TimeInterval = 90
    /// 24 kHz 16-bit mono chunk from the server (12000 bytes = 0.25 s).
    public static let responseChunkBytes = 12_000
    /// Chunks of silence in a row that end a phrase once speech started
    /// (4 * 0.25 s = 1 s).
    public static let silenceChunksToFinish = 4
    /// RMS (Int16 scale) below which a chunk counts as silence.
    public static let silenceRMS: Double = 50
    /// After `audioStreamEnd`, how long to wait when the model has not
    /// started speaking (input already in the target language →
    /// `echoTargetLanguage: false` means no audio at all).
    public static let noSpeechGrace: TimeInterval = 5

    private let keyStore: APIKeyStore

    public init(keyStore: APIKeyStore) {
        self.keyStore = keyStore
    }

    // MARK: - Pure helpers (unit-tested)

    public static func websocketURL(apiKey: String) -> URL {
        var components = URLComponents(
            string: "wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent"
        )!
        // Only `key`: `alt`/`encoding` query params make the server close
        // the socket with 1007 "Unknown name ... Cannot bind query parameter".
        components.queryItems = [
            URLQueryItem(name: "key", value: apiKey),
        ]
        return components.url!
    }

    /// The `setup` message: AUDIO output, translation config, no
    /// system instruction (translation only). `echoTargetLanguage`
    /// is false: input already in the target language stays silent
    /// instead of being parroted.
    public static func setupMessage(target: String) -> [String: Any] {
        [
            "setup": [
                "model": model,
                "generationConfig": [
                    "responseModalities": ["AUDIO"],
                    "translationConfig": [
                        "targetLanguageCode": target,
                        "echoTargetLanguage": false,
                    ],
                ],
            ],
        ]
    }

    public static func audioChunkMessage(data: Data) -> [String: Any] {
        [
            "realtimeInput": [
                "audio": [
                    "data": data.base64EncodedString(),
                    "mimeType": "audio/pcm;rate=16000",
                ],
            ],
        ]
    }

    public static var audioStreamEndMessage: [String: Any] {
        ["realtimeInput": ["audioStreamEnd": true]]
    }

    public enum ServerMessage: Equatable {
        case setupComplete
        case audio(Data)
        case turnComplete
        case error(String)
        case ignored
    }

    /// Parse one server WebSocket text frame.
    public static func parseServerMessage(_ data: Data) -> ServerMessage {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return .ignored
        }
        if root["setupComplete"] != nil {
            return .setupComplete
        }
        if let error = root["error"] as? [String: Any],
           let message = error["message"] as? String {
            return .error(message)
        }
        guard let content = root["serverContent"] as? [String: Any] else {
            return .ignored
        }
        if let parts = (content["modelTurn"] as? [String: Any])?["parts"] as? [[String: Any]] {
            for part in parts {
                if let inline = part["inlineData"] as? [String: Any],
                   let base64 = inline["data"] as? String,
                   let audio = Data(base64Encoded: base64) {
                    return .audio(audio)
                }
            }
        }
        if content["turnComplete"] as? Bool == true {
            return .turnComplete
        }
        return .ignored
    }

    // MARK: - SpeechToSpeech

    public func translate(samples: [Float], target: String) async throws -> [Float] {
        guard let apiKey = keyStore.key() else { throw S2SError.noAPIKey }
        let (task, sessionHandle, opener) = Self.openSocket(apiKey: apiKey)
        defer {
            task.cancel(with: .goingAway, reason: nil)
            sessionHandle.invalidateAndCancel()
        }
        try await opener.waitForOpen()

        let collector = MessageCollector()
        let receiveTask = Task { await Self.receiveLoop(task: task, collector: collector) }
        defer { receiveTask.cancel() }

        try await Self.sendJSON(task, Self.setupMessage(target: target))
        try await Self.waitFor(collector, predicate: { $0.setupComplete }, timeout: 30)

        let pcm = Self.pcm16(from: samples)
        for offset in stride(from: 0, to: pcm.count, by: Self.chunkBytes) {
            let chunk = Data(pcm[offset..<min(offset + Self.chunkBytes, pcm.count)])
            try await Self.sendJSON(task, Self.audioChunkMessage(data: chunk))
        }
        try await Self.sendJSON(task, Self.audioStreamEndMessage)
        collector.markStreamEnded()

        // The API never sends `turnComplete` for this model (verified
        // with the official SDK too): it streams translated speech and
        // then keeps streaming silence at realtime pace. So the end of
        // the phrase is detected from the audio itself: after speech
        // started, `silenceChunksToFinish` silent chunks mean it ended.
        // No speech within `noSpeechGrace` after the stream end means
        // there is nothing to say (the input was already in the target
        // language, or the phrase was not speech) → return [].
        let timeout = max(30, Double(samples.count) / Self.inputSampleRate * 2 + 20)
        try await Self.waitFor(collector, predicate: { $0.finished }, timeout: timeout)
        guard let pcm24 = collector.trimmedAudio else {
            return []
        }
        return try Self.resampleTo16k(pcm24)
    }

    /// Cheap probe: open a session, send `setup`, wait for
    /// `setupComplete`. Used by the "Validate" button in Settings.
    public static func validate(apiKey: String, target: String = "uk") async throws {
        let (task, sessionHandle, opener) = openSocket(apiKey: apiKey)
        defer {
            task.cancel(with: .goingAway, reason: nil)
            sessionHandle.invalidateAndCancel()
        }
        try await opener.waitForOpen()
        let collector = MessageCollector()
        let receiveTask = Task { await receiveLoop(task: task, collector: collector) }
        defer { receiveTask.cancel() }
        try await sendJSON(task, setupMessage(target: target))
        try await waitFor(collector, predicate: { $0.setupComplete }, timeout: 30)
    }

    /// Creates a WebSocket task and its delegate. `send` before the
    /// socket is open fails with "Socket is not connected", so the
    /// caller must `await opener.waitForOpen()` first.
    static func openSocket(
        apiKey: String
    ) -> (URLSessionWebSocketTask, URLSession, SocketOpener) {
        let opener = SocketOpener()
        let session = URLSession(
            configuration: .ephemeral, delegate: opener, delegateQueue: nil
        )
        let task = session.webSocketTask(with: websocketURL(apiKey: apiKey))
        task.resume()
        return (task, session, opener)
    }

    // MARK: - Internals

    static func sendJSON(_ task: URLSessionWebSocketTask, _ message: [String: Any]) async throws {
        let data = try JSONSerialization.data(withJSONObject: message)
        guard let text = String(data: data, encoding: .utf8) else {
            throw S2SError.invalidResponse("cannot encode message as UTF-8")
        }
        try await task.send(.string(text))
    }

    private static func receiveLoop(task: URLSessionWebSocketTask, collector: MessageCollector) async {
        while !Task.isCancelled {
            do {
                let message = try await task.receive()
                switch message {
                case .data(let data):
                    collector.ingest(data)
                case .string(let text):
                    collector.ingest(Data(text.utf8))
                @unknown default:
                    break
                }
            } catch {
                collector.ingestConnectionError(error.localizedDescription)
                return
            }
        }
    }

    private static func waitFor(
        _ collector: MessageCollector,
        predicate: (MessageCollector) -> Bool,
        timeout: TimeInterval
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let error = collector.error {
                throw S2SError.connection(error)
            }
            if predicate(collector) { return }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        throw S2SError.timeout
    }

    /// RMS of a 16-bit PCM payload on the Int16 scale (0...32767).
    public static func rms(of pcm: Data) -> Double {
        let count = pcm.count / 2
        guard count > 0 else { return 0 }
        var sum = 0.0
        // loadUnaligned: a Data slice's base address is not guaranteed
        // to be 2-byte aligned (bindMemory would trap).
        pcm.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            for index in 0..<count {
                let v = Double(raw.loadUnaligned(fromByteOffset: index * 2, as: Int16.self))
                sum += v * v
            }
        }
        return (sum / Double(count)).squareRoot()
    }

    /// Float32 [-1, 1] → little-endian Int16 PCM bytes.
    static func pcm16(from samples: [Float]) -> Data {
        var bytes = Data(capacity: samples.count * 2)
        for sample in samples {
            let clamped = max(-1, min(1, sample))
            var value = Int16(clamped * 32767)
            withUnsafeBytes(of: &value) { bytes.append(contentsOf: $0) }
        }
        return bytes
    }

    /// 24 kHz Int16 PCM → 16 kHz Float32 via the existing resampler.
    static func resampleTo16k(_ pcm24: Data) throws -> [Float] {
        guard pcm24.count >= 2, pcm24.count % 2 == 0 else {
            throw S2SError.invalidResponse("empty or odd-length PCM payload")
        }
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: outputSampleRate,
            channels: 1,
            interleaved: false
        )!
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(pcm24.count / 2)),
              let channel = buffer.floatChannelData?[0] else {
            throw S2SError.invalidResponse("cannot allocate PCM buffer")
        }
        buffer.frameLength = AVAudioFrameCount(pcm24.count / 2)
        pcm24.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            for index in 0..<(pcm24.count / 2) {
                let v = raw.loadUnaligned(fromByteOffset: index * 2, as: Int16.self)
                channel[index] = Float(v) / 32768
            }
        }
        guard let resampler = MonoResampler(inputFormat: format) else {
            throw S2SError.invalidResponse("cannot create resampler")
        }
        return resampler.convert(buffer)
    }
}

/// Resumes a continuation when the WebSocket finishes its handshake
/// (or fails to connect).
final class SocketOpener: NSObject, URLSessionWebSocketDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Error>?
    private var opened = false
    private var failure: Error?

    func waitForOpen() async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            lock.lock()
            if opened {
                lock.unlock()
                cont.resume()
                return
            }
            if let failure {
                lock.unlock()
                cont.resume(throwing: failure)
                return
            }
            continuation = cont
            lock.unlock()
        }
    }

    func urlSession(
        _ session: URLSession, webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        lock.lock()
        opened = true
        let cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume()
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        lock.lock()
        if failure == nil { failure = error ?? S2SError.connection("socket closed") }
        let cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume(throwing: failure!)
    }
}

/// Thread-safe sink for server messages, shared between the receive
/// loop task and the `waitFor` poller.
private final class MessageCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var _setupComplete = false
    private var _turnComplete = false
    private var _finished = false
    private var _error: String?
    private var _audio = Data()
    private var _speechEnd = 0
    private var _silenceRun = 0
    private var _streamEndedAt: Date?

    var setupComplete: Bool { lock.lock(); defer { lock.unlock() }; return _setupComplete }
    var turnComplete: Bool { lock.lock(); defer { lock.unlock() }; return _turnComplete }

    var finished: Bool {
        lock.lock()
        defer { lock.unlock() }
        if _finished || _turnComplete { return true }
        if let streamEnd = _streamEndedAt, _speechEnd == 0,
           Date().timeIntervalSince(streamEnd) > GeminiLiveTranslate.noSpeechGrace {
            return true
        }
        return false
    }

    func markStreamEnded() {
        lock.lock(); _streamEndedAt = Date(); lock.unlock()
    }
    var error: String? { lock.lock(); defer { lock.unlock() }; return _error }

    /// Audio up to the end of the last speech chunk (trailing silence
    /// dropped); nil when no speech was received.
    var trimmedAudio: Data? {
        lock.lock(); defer { lock.unlock() }
        guard _speechEnd > 0 else { return nil }
        return _audio.prefix(_speechEnd)
    }

    func ingest(_ data: Data) {
        switch GeminiLiveTranslate.parseServerMessage(data) {
        case .setupComplete:
            lock.lock(); _setupComplete = true; lock.unlock()
        case .audio(let chunk):
            let silence = GeminiLiveTranslate.rms(of: chunk) <= GeminiLiveTranslate.silenceRMS
            lock.lock()
            _audio.append(chunk)
            if silence {
                _silenceRun += 1
                if _speechEnd > 0 && _silenceRun >= GeminiLiveTranslate.silenceChunksToFinish {
                    _finished = true
                }
            } else {
                _speechEnd = _audio.count
                _silenceRun = 0
            }
            lock.unlock()
        case .turnComplete:
            lock.lock(); _turnComplete = true; lock.unlock()
        case .error(let message):
            lock.lock(); _error = message; lock.unlock()
        case .ignored:
            break
        }
    }

    func ingestConnectionError(_ message: String) {
        lock.lock(); _error = message; lock.unlock()
    }
}

public enum S2SError: Error, LocalizedError, Sendable {
    case noAPIKey
    case noAudioReturned
    case connection(String)
    case timeout
    case invalidResponse(String)

    public var errorDescription: String? {
        switch self {
        case .noAPIKey:
            return "No Gemini API key stored. Open Settings → Translation mode and add a key."
        case .noAudioReturned:
            return "Gemini Live Translate returned no audio for the phrase."
        case .connection(let message):
            return "Gemini Live Translate connection error: \(message)"
        case .timeout:
            return "Gemini Live Translate timed out."
        case .invalidResponse(let message):
            return "Gemini Live Translate: invalid response (\(message))."
        }
    }
}
