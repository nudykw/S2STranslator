import Foundation

public enum PiperVoiceDownloadError: Error, LocalizedError, Sendable {
    case unknownVoice(String)
    case httpStatus(Int)
    case emptyResponse

    public var errorDescription: String? {
        switch self {
        case .unknownVoice(let id): return "Unknown Piper voice: \(id)"
        case .httpStatus(let code): return "Voice download failed: HTTP \(code)"
        case .emptyResponse: return "Voice download failed: empty response"
        }
    }
}

/// Downloads a Piper voice (`<id>.onnx` + `<id>.onnx.json`) from
/// `huggingface.co/rhasspy/piper-voices` into the voices directory.
///
/// Nothing here is automatic: the user presses Download in Settings
/// (decision D11 — models and voices are fetched from inside the app with
/// progress).
public enum PiperVoiceDownloader {
    public static let baseURL = "https://huggingface.co/rhasspy/piper-voices/resolve/main"

    /// Remote URL of one voice file (`suffix` is `.onnx` or `.onnx.json`).
    /// The path is percent-encoded — one catalog id contains a non-ASCII
    /// letter (`pt_PT-tugão-medium`).
    public static func url(for voice: PiperVoiceCatalog.Voice, suffix: String) -> URL? {
        let path = voice.repoPath + suffix
        guard let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return nil
        }
        return URL(string: "\(baseURL)/\(encoded)")
    }

    /// Download both files into `dir`. Already-present files are skipped and
    /// `progress` reports 1.0. `progress` is called with 0…1 while the big
    /// `.onnx` file is streamed. Partial files never become visible.
    public static func download(
        voiceID: String,
        into dir: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        guard let voice = PiperVoiceCatalog.voice(id: voiceID) else {
            throw PiperVoiceDownloadError.unknownVoice(voiceID)
        }
        let fm = FileManager.default
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)

        let modelDest = dir.appendingPathComponent("\(voiceID).onnx")
        let configDest = dir.appendingPathComponent("\(voiceID).onnx.json")

        if isNonEmpty(modelDest) && isNonEmpty(configDest) {
            progress(1.0)
            return
        }

        guard let configURL = url(for: voice, suffix: ".onnx.json"),
              let modelURL = url(for: voice, suffix: ".onnx") else {
            throw PiperVoiceDownloadError.unknownVoice(voiceID)
        }

        // 1) The tiny JSON config first: a bad voice id fails fast with 404
        // before a ~60 MB model is fetched.
        let (configData, configResponse) = try await URLSession.shared.data(from: configURL)
        if let http = configResponse as? HTTPURLResponse, http.statusCode != 200 {
            throw PiperVoiceDownloadError.httpStatus(http.statusCode)
        }
        guard !configData.isEmpty else { throw PiperVoiceDownloadError.emptyResponse }
        try writeAtomically(configData, to: configDest)

        // 2) The model, with throttled progress (one callback per 1 %).
        let delegate = ProgressDelegate(onProgress: progress)
        let (tempURL, response) = try await URLSession.shared.download(from: modelURL, delegate: delegate)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw PiperVoiceDownloadError.httpStatus(http.statusCode)
        }
        try replaceItem(at: modelDest, with: tempURL)
        progress(1.0)
    }

    private static func isNonEmpty(_ url: URL) -> Bool {
        guard let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber else {
            return false
        }
        return size.int64Value > 0
    }

    private static func writeAtomically(_ data: Data, to dest: URL) throws {
        let tmp = dest.appendingPathExtension("tmp")
        try data.write(to: tmp, options: .atomic)
        try replaceItem(at: dest, with: tmp)
    }

    private static func replaceItem(at dest: URL, with source: URL) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: dest.path) {
            try fm.removeItem(at: dest)
        }
        try fm.moveItem(at: source, to: dest)
    }

    private final class ProgressDelegate: NSObject, URLSessionTaskDelegate, URLSessionDownloadDelegate, @unchecked Sendable {
        private let onProgress: @Sendable (Double) -> Void
        private var lastReported = 0.0

        init(onProgress: @escaping @Sendable (Double) -> Void) {
            self.onProgress = onProgress
        }

        func urlSession(
            _ session: URLSession,
            downloadTask: URLSessionDownloadTask,
            didWriteData bytesWritten: Int64,
            totalBytesWritten: Int64,
            totalBytesExpectedToWrite: Int64
        ) {
            guard totalBytesExpectedToWrite > 0 else { return }
            let fraction = min(max(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 0), 1)
            guard fraction >= lastReported + 0.01 || fraction >= 1 else { return }
            lastReported = fraction
            onProgress(fraction)
        }

        func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
            // The async `download(from:delegate:)` call delivers the temp URL;
            // this callback only satisfies the protocol.
        }
    }
}
