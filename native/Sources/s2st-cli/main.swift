import AVFoundation
import CoreAudio
import Foundation
import S2STCore

/// Small probe CLI for the native stage (P02_01–P02_03):
///   s2st list-apps
///   s2st check-config [path]
///   s2st capture --seconds 10 --out capture.wav [--app <bundleID>|--pid <pid>] [--source taps|sckit]
///   s2st stt --file capture.wav [--engine whisperkit|tinyasr] [--model small] [--language auto]

private final class Box<T>: @unchecked Sendable {
    var value: T?
}

@main
struct S2STCLI {
    static func main() async {
        setvbuf(stdout, nil, _IONBF, 0)
        let args = Array(CommandLine.arguments.dropFirst())
        guard let command = args.first else {
            print(usage)
            exit(2)
        }
        let rest = Array(args.dropFirst())
        do {
            switch command {
            case "list-apps":
                try listApps()
            case "check-config":
                try checkConfig(args: rest)
            case "capture":
                try await capture(args: rest)
            case "stt":
                try await stt(args: rest)
            case "permissions":
                print("Screen Recording & System Audio: \(SystemPermissions.hasScreenRecording ? "granted" : "NOT granted")")
                print("Core Audio Taps (macOS 14.2+): \(SystemPermissions.isProcessTapSupported ? "available" : "unavailable")")
            case "play":
                try play(args: rest)
            case "languages":
                try await languages()
            case "translate":
                try await translate(args: rest)
            case "voices":
                try voices(args: rest)
            case "say":
                try say(args: rest)
            case "vad":
                try await vad(args: rest)
            case "s2s":
                try await s2s(args: rest)
            case "run":
                try await run(args: rest)
            case "-h", "--help", "help":
                print(usage)
            default:
                print("Unknown command: \(command)\n")
                print(usage)
                exit(2)
            }
        } catch {
            FileHandle.standardError.write(Data("Error: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }

    static let usage = """
    s2st — S2STranslator native core (probe)

      s2st list-apps
      s2st check-config [path]   (defaults to mvp/config.example.yaml)
      s2st capture --seconds 10 --out capture.wav [--app <bundleID>|--pid <pid>] [--source taps|sckit]
      s2st stt --file capture.wav [--engine whisperkit|tinyasr] [--model small] [--language auto]
      s2st play --file capture.wav [--device "MacBook Pro Speakers"]
      s2st languages
      s2st translate --text "..." --source ru --target en
      s2st voices [--language ru]
      s2st say --text "..." --language ru [--out say.wav] [--target-duration 1.5]
      s2st vad --file capture.wav [--chunk 2.0]
      s2st s2s --file capture.wav --target uk [--out translated.wav] [--validate]
      s2st run --config config.yaml [--seconds 20]
      s2st permissions
    """

    static func option(_ name: String, in args: [String]) -> String? {
        guard let index = args.firstIndex(of: name), index + 1 < args.count else { return nil }
        return args[index + 1]
    }

    static func listApps() throws {
        let apps = AudioApps.runningOutputProcesses()
        if apps.isEmpty {
            print("No apps with audio are running (or system audio access is needed).")
        }
        for app in apps {
            print("\(app.name)\t\(app.bundleID)\tpid=\(app.pid)\tobjectID=\(app.objectID)")
        }
    }

    static func checkConfig(args: [String]) throws {
        let path = args.first ?? "mvp/config.example.yaml"
        let url = URL(fileURLWithPath: path)
        let config = try Config.load(from: url)
        print("✅ Config is valid: \(path)")
        print("   source:    \(config.source.language)\(config.source.app.map { " (app: \($0))" } ?? "")")
        print("   target:    \(config.target.language), voice \(config.target.voice)")
        print("   mixer:     master \(config.audio.mixer.master), source \(config.audio.mixer.source), translation \(config.audio.mixer.translation)")
        print("   engines:   stt \(config.engine.stt)/\(config.engine.sttModel), mt \(config.engine.mt), tts \(config.engine.tts), chunk \(config.engine.chunkSeconds)s")
        if config.audio.mixer.source > 0 {
            print("⚠️  audio.mixer.source > 0: the original already sounds from the app — the native mixer would double it")
        }
    }

    static func capture(args: [String]) async throws {
        let seconds = Double(option("--seconds", in: args) ?? "10") ?? 10
        let out = URL(fileURLWithPath: option("--out", in: args) ?? "capture.wav")
        let source = option("--source", in: args) ?? "taps"
        let appBundle = option("--app", in: args)

        if !SystemPermissions.hasScreenRecording {
            FileHandle.standardError.write(Data("""
            No permission to record system audio.
            System Settings → Privacy & Security → Screen Recording & System Audio.

            """.utf8))
            _ = SystemPermissions.requestScreenRecording()
        }

        let capture: AudioCapture
        switch source {
        case "sckit":
            capture = ScreenCaptureAudioCapture()
        case "taps":
            if let appBundle {
                guard let app = AudioApps.find(bundleID: appBundle) else {
                    throw CaptureError.deviceNotFound("app \(appBundle) with audio not found")
                }
                capture = CoreAudioTapsCapture(target: .process(app.objectID))
            } else if let pidText = option("--pid", in: args), let pid = pid_t(pidText) {
                guard let app = AudioApps.runningOutputProcesses().first(where: { $0.pid == pid }) else {
                    throw CaptureError.deviceNotFound("process with pid \(pid) not found among playing processes")
                }
                capture = CoreAudioTapsCapture(target: .process(app.objectID))
            } else {
                capture = CoreAudioTapsCapture(target: .system)
            }
        default:
            throw CaptureError.captureFailed("unknown source \(source)")
        }

        print("Capture: \(capture.sourceDescription), \(seconds) s → \(out.path)")
        let started = Date()
        try await capture.start()
        defer { capture.close() }

        var samples: [Float] = []
        let total = Int(seconds * Double(WAVFile.sampleRate))
        while samples.count < total {
            let chunk = try capture.read(samples: min(1600, total - samples.count))
            if chunk.isEmpty { break }
            samples.append(contentsOf: chunk)
        }
        let elapsed = Date().timeIntervalSince(started)
        let rms = sqrt(samples.reduce(0) { $0 + $1 * $1 } / Float(max(1, samples.count)))
        let peak = samples.map { abs($0) }.max() ?? 0
        try WAVFile.write(samples: samples, to: out)
        print(String(format: "Done: %d samples (%.2f s), rms %.3f, peak %.3f, wall %.2f s", samples.count, Double(samples.count) / 16000, rms, peak, elapsed))
    }

    static func languages() async throws {
        let codes = await AppleTranslator.supportedBaseLanguages()
        print("Apple Translation supported languages (\(codes.count)): \(codes.joined(separator: " "))")
        for (s, t) in [("en", "ru"), ("en", "uk"), ("de", "ru"), ("de", "uk"), ("ru", "uk"), ("ru", "en")] {
            let status = await AppleTranslator.status(from: s, to: t)
            let name: String
            switch status {
            case .installed: name = "installed"
            case .supported: name = "supported (not downloaded)"
            case .unsupported: name = "NOT supported"
            @unknown default: name = "unknown"
            }
            print("  \(s)→\(t): \(name)")
        }
    }

    static func translate(args: [String]) async throws {
        guard let text = option("--text", in: args) else {
            throw TranslationError.emptyText
        }
        let source = option("--source", in: args) ?? "auto"
        let target = option("--target", in: args) ?? "ru"
        let translator = AppleTranslator()
        let start = Date()
        let translated = try await translator.translate(text: text, source: source, target: target)
        print(String(format: "(%.3f s) %@ → %@", Date().timeIntervalSince(start), source, translated))
    }

    static func run(args: [String]) async throws {
        let configPath = option("--config", in: args) ?? "mvp/config.example.yaml"
        let seconds = option("--seconds", in: args).flatMap(Double.init)
        let config = try Config.load(from: URL(fileURLWithPath: configPath))
        print("Config: \(configPath); target \(config.target.language); source \(config.source.language)\(config.source.app.map { " (app \($0))" } ?? " (all audio)")")
        let pipeline = Pipeline(config: config)
        pipeline.onEvent = { event in
            switch event {
            case .started(let source): print("▶︎ start: \(source)")
            case .languageDetected(let code): print("source language: \(code)")
            case .transcript(let text, let language, let duration):
                print(String(format: "[%.2f s, %@] %@", duration, language, text))
            case .translation(_, let translated, let target): print("  → [\(target)] \(translated)")
            case .spoke(let duration, let latency): print(String(format: "  ♪ %.2f s (phrase processing %.2f s)", duration, latency))
            case .warning(let message): print("  ⚠︎ \(message)")
            case .error(let message): print("  ✖︎ \(message)")
            case .stopped: print("■ stop")
            }
        }
        try await pipeline.start()
        if let seconds {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            pipeline.stop()
        } else {
            await withTaskCancellationHandler {
                try? await Task.sleep(nanoseconds: UInt64.max)
            } onCancel: { pipeline.stop() }
        }
    }

    /// Direct speech-to-speech probe (P03_07 Stage 3): translate a
    /// WAV file with Gemini Live Translate and write the result.
    /// `--validate` only checks the stored API key (setup handshake).
    static func s2s(args: [String]) async throws {
        guard let file = option("--file", in: args) else {
            throw TranslationError.emptyText
        }
        let target = option("--target", in: args) ?? "uk"
        let store = KeychainAPIKeyStore()
        guard let apiKey = store.key() else {
            throw S2SError.noAPIKey
        }
        if args.contains("--validate") {
            try await GeminiLiveTranslate.validate(apiKey: apiKey, target: target)
            print("API key OK (setup handshake completed)")
            return
        }
        let samples = try WAVFile.read(from: URL(fileURLWithPath: file))
        let engine = GeminiLiveTranslate(keyStore: store)
        let start = Date()
        let translated = try await engine.translate(samples: samples, target: target)
        let out = option("--out", in: args) ?? "translated.wav"
        try WAVFile.write(samples: translated, to: URL(fileURLWithPath: out))
        print(String(format: "(%.2f s) %@ -> %@, %.2f s of speech written to %@",
                     Date().timeIntervalSince(start), file, target,
                     Double(translated.count) / Double(WAVFile.sampleRate), out))
    }

    static func vad(args: [String]) async throws {
        let file = option("--file", in: args) ?? "capture.wav"
        let chunk = option("--chunk", in: args).flatMap(Double.init) ?? 2.0
        let step = option("--step", in: args).flatMap(Int.init) ?? 320
        let samples = try WAVFile.read(from: URL(fileURLWithPath: file))
        let start = Date()
        let vad = try await SileroVAD.load(maxSpeechDuration: chunk)
        let loadTime = Date().timeIntervalSince(start)
        var phrases: [[Float]] = []
        for offset in stride(from: 0, to: samples.count, by: step) {
            phrases.append(contentsOf: await vad.feed(Array(samples[offset..<min(offset + step, samples.count)])))
        }
        phrases.append(contentsOf: await vad.flush())
        print(String(format: "VAD: model load %.2f s, %d phrase(s) from %.2f s of audio",
                     loadTime, phrases.count, Double(samples.count) / 16000))
        for (index, phrase) in phrases.enumerated() {
            print(String(format: "  %d: %.2f s", index + 1, Double(phrase.count) / 16000))
        }
    }

    static func voices(args: [String]) throws {
        let language = option("--language", in: args)
        let languages = language.map { [$0] } ?? ["ru", "uk", "en", "de"]
        for code in languages {
            let voices = SystemVoices.voices(for: code)
            if voices.isEmpty {
                print("\(code): no voices (download in System Settings → Spoken Content)")
                continue
            }
            print("\(code): " + voices.map { "\($0.name) [\($0.quality.label)] \($0.language)" }.joined(separator: "; "))
        }
    }

    static func say(args: [String]) throws {
        guard let text = option("--text", in: args) else {
            throw TTSError.emptyText
        }
        let language = option("--language", in: args) ?? "ru"
        let out = option("--out", in: args)
        let target = option("--target-duration", in: args).flatMap(Double.init)
        let lengthScale = option("--length-scale", in: args).flatMap(Double.init) ?? 1.0
        let engine = option("--engine", in: args) ?? "avspeech"
        if engine == "piper" {
            let piper = try PiperTTS()
            let start = Date()
            let box = Box<Result<[Float], Error>>()
            let semaphore = DispatchSemaphore(value: 0)
            Task.detached {
                do {
                    box.value = .success(try await piper.synthesize(
                        text: text, language: language, targetDuration: target, lengthScale: lengthScale
                    ))
                } catch {
                    box.value = .failure(error)
                }
                semaphore.signal()
            }
            semaphore.wait()
            guard let outcome = box.value else { throw PiperError.synthesisFailed("empty result") }
            let samples = try outcome.get()
            let elapsed = Date().timeIntervalSince(start)
            let duration = Double(samples.count) / Double(WAVFile.sampleRate)
            let rms = sqrt(samples.reduce(0) { $0 + $1 * $1 } / Float(max(1, samples.count)))
            print(String(format: "Piper: %.3f s (audio %.2f s, rms %.3f, %.1fx realtime)",
                         elapsed, duration, rms, elapsed > 0 ? duration / elapsed : 0))
            if let out { try WAVFile.write(samples: samples, to: URL(fileURLWithPath: out)); print("Written: \(out)") }
            return
        }
        let tts = SpeechSynthesizerTTS()
        let start = Date()
        // AVSpeechSynthesizer delivers `write` callbacks on the main run loop;
        // in an async main() the loop is not pumped, so the CLI pumps it
        // itself while the synthesis runs (a SwiftUI app already runs the loop).
        let outcome = Box<Result<[Float], Error>>()
        Task { @MainActor in
            do {
                outcome.value = .success(try await tts.synthesize(
                    text: text, language: language,
                    targetDuration: target, lengthScale: lengthScale
                ))
            } catch {
                outcome.value = .failure(error)
            }
        }
        let deadline = Date().addingTimeInterval(90)
        while outcome.value == nil && Date() < deadline {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
        }
        guard let result = outcome.value else {
            throw TTSError.synthesisFailed("CLI timeout 90 s")
        }
        let samples = try result.get()
        let elapsed = Date().timeIntervalSince(start)
        let duration = Double(samples.count) / Double(WAVFile.sampleRate)
        let rms = sqrt(samples.reduce(0) { $0 + $1 * $1 } / Float(max(1, samples.count)))
        print(String(format: "Synthesis: %.3f s (audio %.2f s, rms %.3f, %.1fx realtime)",
                     elapsed, duration, rms, elapsed > 0 ? duration / elapsed : 0))
        if args.contains("--play") {
            let device = option("--device", in: args)
            let output = try AudioOutput(deviceName: device)
            try output.start()
            output.enqueue(samples)
            Thread.sleep(forTimeInterval: duration + 0.5)
            output.stop()
            print("Played via AudioOutput (device: \(device ?? "default"))")
        }
        if let out {
            let url = URL(fileURLWithPath: out)
            try WAVFile.write(samples: samples, to: url)
            print("Written: \(url.path)")
        }
    }

    /// Smoke-test player: plays a WAV to an explicit output device (the
    /// system default may point at a disconnected aggregate) so capture can
    /// be exercised without touching system audio settings.
    static func play(args: [String]) throws {
        let file = URL(fileURLWithPath: option("--file", in: args) ?? "capture.wav")
        let deviceName = option("--device", in: args) ?? "MacBook Pro Speakers"
        guard let device = CoreAudioDevices.findOutput(named: deviceName) else {
            let available = CoreAudioDevices.outputDevices().map(\.name).joined(separator: ", ")
            throw CaptureError.deviceNotFound("\(deviceName); available: \(available)")
        }
        let audioFile = try AVAudioFile(forReading: file)
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        if let unit = engine.outputNode.audioUnit {
            var deviceID = device.id
            let status = AudioUnitSetProperty(
                unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                &deviceID, UInt32(MemoryLayout<AudioObjectID>.size)
            )
            print("Output: \(device.name) (id \(device.id), status \(status))")
        }
        engine.connect(player, to: engine.mainMixerNode, format: audioFile.processingFormat)
        try engine.start()
        if ProcessInfo.processInfo.environment["S2ST_DEBUG"] != nil {
            FileHandle.standardError.write(Data("PLAY started engine=\(engine.isRunning) mixerRate=\(engine.mainMixerNode.outputFormat(forBus: 0).sampleRate) fileRate=\(audioFile.processingFormat.sampleRate)\n".utf8))
        }
        player.scheduleFile(audioFile, at: nil, completionCallbackType: .dataPlayedBack) { _ in
            print("Playback finished")
            exit(0)
        }
        player.play()
        RunLoop.current.run()
    }

    static func stt(args: [String]) async throws {
        let file = option("--file", in: args) ?? "capture.wav"
        let model = option("--model", in: args) ?? WhisperKitSTT.defaultModel
        let language = option("--language", in: args) ?? "auto"
        let engine = option("--engine", in: args) ?? "whisperkit"
        let samples = try WAVFile.read(from: URL(fileURLWithPath: file))
        print("File: \(file), \(String(format: "%.2f", Double(samples.count) / 16000)) s; engine \(engine), model \(model), language \(language)")

        let stt: any STT = engine.lowercased() == TinyASRSTT.engineName
            ? TinyASRSTT()
            : WhisperKitSTT(model: model)
        let loadStart = Date()
        try await stt.load()
        print(String(format: "Model load/download: %.2f s", Date().timeIntervalSince(loadStart)))

        let start = Date()
        let transcript = try await stt.transcribe(samples: samples, language: language)
        print(String(format: "Recognition: %.2f s", Date().timeIntervalSince(start)))
        print("Language: \(transcript.detectedLanguage)")
        print("Text: \(transcript.text)")
    }
}
