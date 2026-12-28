import Foundation

#if canImport(CTinyASR)
import CTinyASR

public enum TinyASRError: Error, LocalizedError, Sendable {
    case modelsMissing(String)
    case loadFailed(String)
    case unsupportedLanguage(String)
    case recognitionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .modelsMissing(let dir):
            return "TinyASR models not found in \(dir). Download them in Settings → “Модель распознавания” (or run native/scripts/fetch_tinyasr.sh)."
        case .loadFailed(let why): return "Failed to load TinyASR: \(why)"
        case .unsupportedLanguage(let code):
            return "TinyASR (en-ru-uk pack) does not know the language “\(code)”."
        case .recognitionFailed(let why): return "TinyASR recognition failed: \(why)"
        }
    }
}

/// TinyASR (P03_08): Telegram's INT4 zipformer with a C API — 33 MB
/// `en-ru-uk` pack, ~40–100 MB RAM, ~40× realtime, ~0.08 s per phrase.
/// One language per recognition (never guesses): "auto" goes through
/// the separate `tinylid` spoken-language model first. Files live in
/// `~/Library/Application Support/S2STranslator/Models/TinyASR/`.
public final class TinyASRSTT: STT, @unchecked Sendable {
    public static let engineName = "tinyasr"
    /// Languages in the shipped `en-ru-uk.tzf` pack.
    public static let languages = ["en", "ru", "uk"]
    public static let packFileName = "en-ru-uk.tzf"
    public static let vadFileName = "silero_vad.onnx"
    public static let lidFileName = "tinylid.bin"

    public let modelsDir: URL
    private var models: OpaquePointer?
    private var lid: OpaquePointer?
    private let lock = NSLock()

    public init(modelsDir: URL = AppPaths.tinyasrModelsDir) {
        self.modelsDir = modelsDir
    }

    // MARK: - Lifecycle

    public func load() async throws {
        let already = lock.withLock { models != nil }
        if already { return }
        let asrPath = modelsDir.appendingPathComponent(Self.packFileName).path
        let vadPath = modelsDir.appendingPathComponent(Self.vadFileName).path
        let lidPath = modelsDir.appendingPathComponent(Self.lidFileName).path
        let fm = FileManager.default
        guard fm.fileExists(atPath: asrPath), fm.fileExists(atPath: vadPath),
              fm.fileExists(atPath: lidPath) else {
            throw TinyASRError.modelsMissing(modelsDir.path)
        }

        var err = [CChar](repeating: 0, count: 512)
        let loaded = asrPath.withCString { asr in
            vadPath.withCString { vad in
                tinyasr_load_file(asr, vad, &err, err.count)
            }
        }
        guard let loaded else {
            throw TinyASRError.loadFailed(Self.string(err))
        }
        tinyasr_set_threads(loaded, Self.recommendedThreads())

        let lidLoaded = lidPath.withCString { path -> OpaquePointer? in
            guard let data = fm.contents(atPath: String(cString: path)) else { return nil }
            return data.withUnsafeBytes { raw in
                tinylid_load(
                    raw.bindMemory(to: UInt8.self).baseAddress,
                    data.count
                )
            }
        }
        if let lidLoaded, let vadData = fm.contents(atPath: vadPath) {
            vadData.withUnsafeBytes { raw in
                _ = tinylid_set_vad(
                    lidLoaded,
                    raw.bindMemory(to: UInt8.self).baseAddress,
                    vadData.count
                )
            }
        }

        lock.withLock {
            models = loaded
            lid = lidLoaded
        }
    }

    public func unload() {
        lock.withLock {
            if let models { tinyasr_free(models) }
            if let lid { tinylid_free(lid) }
            models = nil
            lid = nil
        }
    }

    // MARK: - STT

    public func transcribe(samples: [Float], language: String?) async throws -> Transcript {
        if lock.withLock({ models == nil }) {
            try await load()
        }
        guard !samples.isEmpty else {
            return Transcript(text: "", detectedLanguage: "")
        }
        let requested = (language ?? "").lowercased()
        let isAuto = requested.isEmpty || requested == "auto"

        var code = requested
        if isAuto {
            guard let detected = detectLanguage(samples: samples) else {
                // No speech found (or tinylid unavailable): nothing to say.
                return Transcript(text: "", detectedLanguage: "")
            }
            code = detected
        }
        guard Self.languages.contains(code) else {
            throw TinyASRError.unsupportedLanguage(code)
        }
        let text = try recognize(samples: samples, language: code)
        return Transcript(text: text, detectedLanguage: code)
    }

    // MARK: - Language identification (tinylid)

    /// Spoken language of the phrase among the shipped pack's languages,
    /// or nil when tinylid finds no speech / is not loaded.
    public func detectLanguage(samples: [Float]) -> String? {
        guard let lid = lock.withLock({ self.lid }) else { return nil }
        var speech = [Float](repeating: 0, count: samples.count)
        let speechCount = samples.withUnsafeBufferPointer { src in
            speech.withUnsafeMutableBufferPointer { dst in
                tinylid_speech(lid, src.baseAddress, samples.count, dst.baseAddress)
            }
        }
        guard speechCount > 0 else { return nil }
        let candidates = Self.languages.joined(separator: ",")
        var code = [CChar](repeating: 0, count: 32)
        var probability: Float = 0
        let ok = speech.withUnsafeBufferPointer { buf in
            candidates.withCString { cand in
                tinylid_detect(
                    lid, buf.baseAddress, Int(speechCount), cand,
                    &code, code.count, &probability
                )
            }
        }
        guard ok == 1 else { return nil }
        return Self.string(code)
    }

    // MARK: - Recognition (file mode, full-context pass)

    private func recognize(samples: [Float], language: String) throws -> String {
        guard let models = lock.withLock({ self.models }) else {
            throw TinyASRError.loadFailed("model is not loaded")
        }
        var err = [CChar](repeating: 0, count: 512)
        let file: OpaquePointer? = language.withCString { lang in
            tinyasr_file_new(models, lang, 4, &err, err.count)
        }
        guard let file else {
            throw TinyASRError.recognitionFailed(Self.string(err))
        }
        defer { tinyasr_file_free(file) }

        var pieces: [String] = []
        func drain() {
            while let json = tinyasr_file_next(file) {
                pieces.append(Self.textFromEvents(String(cString: json)))
            }
        }
        let chunk = 16_000
        samples.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else { return }
            var offset = 0
            while offset < samples.count {
                let take = min(chunk, samples.count - offset)
                tinyasr_file_push(file, base + offset, take)
                drain()
                offset += take
            }
        }
        tinyasr_file_finish(file)
        drain()

        // Pieces are sentences (each ends with its punctuation) — join
        // consecutive pieces with a space when punctuation is missing.
        var text = ""
        for piece in pieces where !piece.isEmpty {
            if text.isEmpty { text = piece } else { text += " " + piece }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// `[{"text":"Привет,","start":0.0,"end":0.3}, …]` → "Привет, …".
    static func textFromEvents(_ json: String) -> String {
        guard let data = json.data(using: .utf8),
              let items = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return ""
        }
        return items.compactMap { $0["text"] as? String }.joined(separator: " ")
    }

    // MARK: - Helpers

    private static func string(_ chars: [CChar]) -> String {
        String(cString: chars)
    }

    /// Performance cores (`hw.perflevel0.physicalcpu`), as the TinyASR
    /// header recommends; fall back to 4.
    static func recommendedThreads() -> UInt32 {
        var value: UInt32 = 0
        var size = MemoryLayout<UInt32>.size
        if sysctlbyname("hw.perflevel0.physicalcpu", &value, &size, nil, 0) == 0, value > 0 {
            return value
        }
        return 4
    }

    /// Whether the model files are present in `dir`.
    public static func modelsInstalled(in dir: URL = AppPaths.tinyasrModelsDir) -> Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: dir.appendingPathComponent(packFileName).path)
            && fm.fileExists(atPath: dir.appendingPathComponent(vadFileName).path)
            && fm.fileExists(atPath: dir.appendingPathComponent(lidFileName).path)
    }
}
#endif
