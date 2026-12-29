import Foundation
import OSLog

/// Pipeline events for the UI (status, current phrase, errors).
public enum PipelineEvent: Sendable, Equatable {
    case started(source: String)
    case languageDetected(String)
    case transcript(text: String, language: String, duration: Double)
    case translation(source: String, translated: String, target: String)
    case spoke(duration: Double, latency: Double)
    case warning(String)
    case error(String)
    case stopped
}

public enum PipelineError: Error, LocalizedError, Sendable {
    case appNotFound(String)
    case noPermission
    case alreadyRunning
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .appNotFound(let app):
            return "App \"\(app)\" not found among playing apps. Start playback or choose \"All apps\"."
        case .noPermission:
            return "No permission to record system audio. Open System Settings → Privacy & Security → Screen Recording & System Audio."
        case .alreadyRunning:
            return "Pipeline is already running."
        case .cancelled:
            return "Pipeline start was cancelled."
        }
    }
}

/// Native pipeline: capture → VAD → STT → MT → TTS → mixer → output.
/// Mirrors the Python MVP structure and its latency fixes (chunk_seconds
/// cap, TTS auto-speed, language stability rules).
public final class Pipeline: @unchecked Sendable {
    public var onEvent: (@Sendable (PipelineEvent) -> Void)?

    private let config: Config
    private var capture: (any AudioCapture)?
    private var vad: SileroVAD?
    private let stt: any STT
    private let translator = AppleTranslator()
    private let tts = SpeechSynthesizerTTS()
    private let piper: PiperTTS?
    private var s2sStream: GeminiLiveStream?
    private var output: AudioOutput?
    private var captureTask: Task<Void, Never>?
    private var processTask: Task<Void, Never>?
    private var phraseMailbox = PhraseMailbox()
    private var running = false
    private let stateLock = NSLock()
    private var tracker: LanguageTracker
    private var paused = false
    /// Set by stop() during startup: start() aborts at its next
    /// checkpoint instead of running to completion with stale config.
    private var stopRequested = false
    private var starting = false
    private let mixerLock = NSLock()
    private var liveMixer: Config.Mixer
    private let onAudioDebugLock = NSLock()
    private var onAudioCount = 0

    /// Mixer sliders apply live (the streaming callback reads the gains
    /// on every chunk; the cascade reads them per phrase) — no restart.
    public func updateMixer(_ mixer: Config.Mixer) {
        mixerLock.withLock { liveMixer = mixer }
    }

    private func currentMixer() -> Config.Mixer {
        mixerLock.withLock { liveMixer }
    }

    public init(config: Config) {
        self.config = config
        self.liveMixer = config.audio.mixer
        if config.engine.stt.lowercased() == TinyASRSTT.engineName {
            self.stt = TinyASRSTT()
        } else {
            self.stt = WhisperKitSTT(model: config.engine.sttModel)
        }
        let pinned: String?
        switch config.source.language.lowercased() {
        case "auto", "": pinned = nil
        default: pinned = config.source.language
        }
        self.tracker = LanguageTracker(pinnedLanguage: pinned)
        if config.engine.mode.lowercased() == "direct" {
            // Direct speech-to-speech (P03_07 Stage 3): no STT/MT/TTS.
            self.piper = nil
        } else if config.engine.tts.lowercased() == "piper" {
            self.piper = try? PiperTTS()
        } else {
            self.piper = nil
        }
    }

    // MARK: - Lifecycle

    public func start() async throws {
        let alreadyRunning = stateLock.withLock { running || starting }
        if alreadyRunning {
            throw PipelineError.alreadyRunning
        }
        stateLock.withLock {
            starting = true
            stopRequested = false
        }
        defer { stateLock.withLock { starting = false } }

        guard SystemPermissions.hasScreenRecording else {
            throw PipelineError.noPermission
        }

        let directMode = config.engine.mode.lowercased() == "direct"

        // 1. VAD (Silero via FluidAudio) — not needed in direct streaming mode.
        var vadInstance: SileroVAD?
        if !directMode {
            if vad == nil {
                vad = try await SileroVAD.load(maxSpeechDuration: config.engine.chunkSeconds)
            }
            vadInstance = vad
        }
        try checkStopRequested()

        // 2. STT model (slow: several seconds on first load).
        // Direct mode skips it: no intermediate text at all.
        if !directMode {
            try await stt.load()
        }
        try checkStopRequested()

        // 3. Output
        let out = try AudioOutput(deviceName: config.audio.outputDevice)
        try out.start()
        output = out
        try checkStopRequested()

        // 4. Capture last: a tap started long before reading can sit idle
        //    for the whole model load, so start it right before the loop.
        let target: CoreAudioTapsCapture.Target
        if let app = config.source.app, !app.isEmpty {
            guard let found = Self.findApp(app) else {
                throw PipelineError.appNotFound(app)
            }
            target = .process(found.objectID)
        } else {
            target = .system
        }
        let capturer = CoreAudioTapsCapture(target: target)
        try await capturer.start()
        capture = capturer
        try checkStopRequested()

        // Direct mode: one continuous Gemini Live Translate session
        // (no VAD slicing — a per-2 s-phrase translation sounded like
        // chopped fragments).
        var directStream: GeminiLiveStream?
        if directMode {
            let targetLanguage = Self.resolveDirectTarget(config.target.language)
            let stream = GeminiLiveStream(keyStore: KeychainAPIKeyStore(), target: targetLanguage)
            let sink = out
            stream.onAudio = { [weak self] samples in
                let mixer = self?.currentMixer() ?? Config.Mixer()
                let gain = Float(mixer.master * mixer.translation)
                var scaled = samples
                if gain != 1 {
                    for index in scaled.indices { scaled[index] *= gain }
                }
                if let self, Self.debug {
                    let shouldLog = self.onAudioDebugLock.withLock {
                        self.onAudioCount += 1
                        return self.onAudioCount % 20 == 0
                    }
                    if shouldLog {
                        let rms = sqrt(scaled.reduce(0) { $0 + $1 * $1 } / Float(max(1, scaled.count)))
                        Self.debugLog("direct onAudio: gain=\(gain) rms=\(rms) samples=\(scaled.count)")
                    }
                }
                sink.enqueue(scaled)
            }
            stream.onError = { [weak self] message in
                self?.emit(.error(message))
            }
            if config.audio.mixer.source > 0 {
                emit(.warning("Direct streaming mode: the original is not mixed in (source gain is ignored)"))
            }
            stream.start()
            self.s2sStream = stream
            directStream = stream
        }

        // Final gate: stop() may have fired during the awaits above.
        // From here on start() is synchronous, so running=true makes
        // stop() take the normal cleanup path.
        try checkStopRequested()

        let mailbox = phraseMailbox
        stateLock.withLock {
            running = true
            paused = false
        }

        emit(.started(source: capturer.sourceDescription))

        // Capture loop: read → VAD feed → phrases
        var chunkCounter = 0
        captureTask = Task.detached(priority: .userInitiated) { [weak self, capturer] in
            guard let self else { return }
            while !Task.isCancelled {
                do {
                    let readStart = Date()
                    let chunk = try capturer.read(samples: 1600)
                    let waited = Date().timeIntervalSince(readStart)
                    if waited > 0.5 {
                        Self.debugLog("capture read blocked \(String(format: "%.2f", waited))s, got \(chunk.count) samples")
                    }
                    if chunk.isEmpty {
                        Self.debugLog("capture loop: read() returned empty — breaking")
                        break
                    }
                    if Self.debug {
                        let peak = chunk.map { abs($0) }.max() ?? 0
                        if peak > 0.001 { Self.log(String(format: "capture chunk %d peak %.3f", chunk.count, peak)) }
                    }
                    chunkCounter += 1
                    if chunkCounter % 50 == 0 {
                        let peak = chunk.map { abs($0) }.max() ?? 0
                        Self.debugLog("capture alive: chunks=\(chunkCounter) peak=\(String(format: "%.3f", peak))")
                    }
                    if let directStream {
                        if !self.isPaused { directStream.feed(chunk) }
                        continue
                    }
                    if self.isPaused { await vadInstance!.reset(); continue }
                    let phrases = await vadInstance!.feed(chunk)
                    if Self.debug, !phrases.isEmpty { Self.log("VAD phrases: \(phrases.map(\.count))") }
                    for phrase in phrases { mailbox.yield(phrase) }
                } catch {
                    Self.debugLog("capture loop error: \(error.localizedDescription)")
                    self.emit(.error("Capture: \(error.localizedDescription)"))
                    break
                }
            }
            if let vadInstance {
                let tail = await vadInstance.flush()
                for phrase in tail { mailbox.yield(phrase) }
            }
            mailbox.finish()
        }

        // Processing loop: STT → MT → TTS → mix → output.
        // Latest-only: if capture produced several phrases while the
        // previous one was being processed, stale ones are dropped —
        // the voice must not fall 20+ seconds behind the source.
        processTask = Task.detached(priority: .userInitiated) { [weak self] in
            while let phrase = await mailbox.next() {
                guard let self else { break }
                Self.debugLog("process: phrase received \(phrase.count) samples")
                await self.process(phrase: phrase)
                Self.debugLog("process: phrase done")
            }
        }
    }

    /// Abort an in-flight start() if stop() was requested during an await.
    /// Cleans up any partially initialised output/capture/stream first.
    private func checkStopRequested() throws {
        guard stateLock.withLock({ stopRequested }) else { return }
        if let capture {
            if #available(macOS 14.2, *) { capture.close() }
        }
        capture = nil
        s2sStream?.stop()
        s2sStream = nil
        output?.stop()
        output = nil
        throw PipelineError.cancelled
    }

    public func stop() {
        // Always record the request and clean up, even mid-startup:
        // start() may still be awaiting a model load with running ==
        // false, and an early return here used to leave a zombie
        // pipeline running with the old config after a mode switch.
        let wasActive = stateLock.withLock { () -> Bool in
            let active = running || starting
            running = false
            stopRequested = true
            return active
        }

        captureTask?.cancel()
        phraseMailbox.finish()
        if let capture {
            if #available(macOS 14.2, *) {
                // stop() is async; close() is synchronous and destroys the tap.
                capture.close()
            }
        }
        capture = nil
        processTask?.cancel()
        s2sStream?.stop()
        s2sStream = nil
        output?.stop()
        output = nil
        if wasActive { emit(.stopped) }
    }

    public func setPaused(_ value: Bool) {
        stateLock.lock()
        paused = value
        stateLock.unlock()
    }

    public var isRunning: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return running
    }

    private var isPaused: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return paused
    }

    // MARK: - One phrase

    private func process(phrase: [Float]) async {
        guard !phrase.isEmpty else { return }
        let phraseReceived = Date()
        let sourceDuration = Double(phrase.count) / Double(WAVFile.sampleRate)
        do {
            let transcript = try await stt.transcribe(
                samples: phrase,
                language: tracker.isPinned ? tracker.stableLanguage : nil
            )
            let text = transcript.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return }

            var phraseLanguage = transcript.detectedLanguage.isEmpty
                ? (tracker.stableLanguage ?? "")
                : transcript.detectedLanguage
            if !phraseLanguage.isEmpty, !ScriptGuard.isPlausible(language: phraseLanguage, text: text) {
                // Whisper misdetect (e.g. "pt" for Cyrillic text): ignore it
                // and keep the previous stable language if there is one.
                phraseLanguage = tracker.stableLanguage ?? ""
            }
            let stable = phraseLanguage.isEmpty
                ? tracker.stableLanguage
                : tracker.observe(language: phraseLanguage, duration: sourceDuration)
            guard let sourceLanguage = stable else {
                let details = String(
                    format: "det=%@ dur=%.2fs text=%@",
                    phraseLanguage.isEmpty ? "-" : phraseLanguage, sourceDuration, text
                )
                Self.debugLog("language not stable: \(details)")
                emit(.warning("Detecting language… (\(details))"))
                return
            }
            emit(.languageDetected(sourceLanguage))
            emit(.transcript(text: text, language: sourceLanguage, duration: sourceDuration))

            let targetLanguage = await Self.resolveTarget(
                requested: config.target.language, source: sourceLanguage
            )
            if targetLanguage == sourceLanguage {
                // Identity: original is already audible (Taps does not mute it).
                return
            }

            let translated = try await translator.translate(
                text: text, source: sourceLanguage, target: targetLanguage
            ).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !translated.isEmpty else { return }
            emit(.translation(source: text, translated: translated, target: targetLanguage))

            var speech: [Float] = []
            var usedPiper = false
            if let piper, let voice = piper.voice(for: targetLanguage, preferredID: config.target.voice) {
                speech = try await piper.synthesize(
                    text: translated,
                    language: targetLanguage,
                    targetDuration: config.engine.ttsAutoSpeed ? sourceDuration : nil,
                    lengthScale: config.engine.ttsLengthScale,
                    voiceID: voice.id
                )
                usedPiper = true
            }
            if !usedPiper {
                if config.engine.tts.lowercased() == "piper" {
                    emit(.warning("No Piper voice for \"\(targetLanguage)\" — speaking with the system voice"))
                }
                speech = try await tts.synthesize(
                    text: translated,
                    language: targetLanguage,
                    targetDuration: config.engine.ttsAutoSpeed ? sourceDuration : nil,
                    lengthScale: config.engine.ttsLengthScale,
                    voiceID: config.target.voice
                )
            }
            guard !speech.isEmpty else { return }

            let mixer = currentMixer()
            let mixed = try Mixer.mix(
                source: phrase,
                translation: speech,
                master: mixer.master,
                sourceGain: mixer.source,
                translationGain: mixer.translation
            )
            output?.enqueue(mixed)
            emit(.spoke(
                duration: Double(speech.count) / Double(WAVFile.sampleRate),
                latency: Date().timeIntervalSince(phraseReceived)
            ))
        } catch is CancellationError {
            // Stopped while the phrase was in flight — not an error.
        } catch {
            emit(.error(error.localizedDescription))
        }
    }

    // MARK: - Helpers

    private func emit(_ event: PipelineEvent) {
        onEvent?(event)
    }

    static let debug = ProcessInfo.processInfo.environment["S2ST_DEBUG"] != nil

    static func log(_ message: String) {
        FileHandle.standardError.write(Data("PIPE \(message)\n".utf8))
    }

    /// Always-on diagnostics for the language-detection stability rule
    /// (visible in unified log: subsystem local.s2st.translator, category pipeline).
    static func debugLog(_ message: String) {
        Logger(subsystem: "local.s2st.translator", category: "pipeline")
            .info("\(message, privacy: .public)")
    }

    private static func findApp(_ query: String) -> AudioApp? {
        let needle = query.lowercased()
        let apps = AudioApps.runningOutputProcesses()
        return apps.first { $0.bundleID.lowercased() == needle }
            ?? apps.first { $0.name.lowercased().contains(needle) }
            ?? apps.first { $0.bundleID.lowercased().contains(needle) }
    }

    /// Target language resolution (D11): "auto" → system language if its
    /// MT pack is installed and differs from the source; otherwise `ru`
    /// (if != source); otherwise `uk`.
    /// Target for direct mode (no source language known — there is no STT):
    /// explicit code, else the system language when it is ru/uk, else ru.
    public static func resolveDirectTarget(_ requested: String) -> String {
        let code = requested.lowercased()
        if code != "auto" && !code.isEmpty { return code }
        let system = Locale.current.language.languageCode?.identifier.lowercased() ?? "ru"
        return (system == "ru" || system == "uk") ? system : "ru"
    }

    public static func resolveTarget(requested: String, source: String) async -> String {
        let code = requested.lowercased()
        if code != "auto" && !code.isEmpty { return code }
        let system = Locale.current.language.languageCode?.identifier.lowercased() ?? "en"
        if system != source,
           await AppleTranslator.status(from: source, to: system) == .installed {
            return system
        }
        if source != "ru" { return "ru" }
        return "uk"
    }
}

/// One-slot phrase queue: `yield` overwrites an unprocessed phrase, so the
/// processing loop always works on the freshest audio and the backlog can
/// never grow beyond one phrase (no 20+ s tail when the source goes quiet).
final class PhraseMailbox: @unchecked Sendable {
    private let lock = NSLock()
    private var latest: [Float]?
    private var finished = false
    private var waiter: CheckedContinuation<[Float]?, Never>?

    func yield(_ phrase: [Float]) {
        lock.lock()
        // If a consumer is already waiting, hand the phrase straight
        // over — do NOT also keep it in `latest`, or the next `next()`
        // call would return the same phrase a second time (duplicate
        // processing, observed in the logs 2026-12-28).
        if let w = waiter {
            waiter = nil
            lock.unlock()
            w.resume(returning: phrase)
            return
        }
        latest = phrase
        lock.unlock()
    }

    func next() async -> [Float]? {
        await withCheckedContinuation { cont in
            lock.lock()
            if finished {
                lock.unlock()
                cont.resume(returning: nil)
                return
            }
            if let phrase = latest {
                latest = nil
                lock.unlock()
                cont.resume(returning: phrase)
                return
            }
            waiter = cont
            lock.unlock()
        }
    }

    func finish() {
        lock.lock()
        finished = true
        let w = waiter
        waiter = nil
        lock.unlock()
        w?.resume(returning: nil)
    }
}
