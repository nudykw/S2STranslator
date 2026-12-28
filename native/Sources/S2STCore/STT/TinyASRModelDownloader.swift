import Foundation

public enum TinyASRDownloadError: Error, LocalizedError, Sendable {
    case httpStatus(Int)
    case emptyResponse
    case gunzipFailed(String)

    public var errorDescription: String? {
        switch self {
        case .httpStatus(let code): return "TinyASR model download failed: HTTP \(code)"
        case .emptyResponse: return "TinyASR model download failed: empty response"
        case .gunzipFailed(let why): return "TinyASR model unzip failed: \(why)"
        }
    }
}

/// Downloads the TinyASR model pack (P03_08) from
/// `huggingface.co/TelegramMessenger/TinyASR` into the app's Models
/// directory. Nothing is automatic: the user presses Download in
/// Settings (D11). Files are gzipped on HF; unpacked with `/usr/bin/gunzip`
/// (the app is not sandboxed).
public enum TinyASRModelDownloader {
    public static let baseURL = "https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models"

    public struct File: Sendable {
        public let name: String     // installed file name
        public let gzName: String   // remote file name
        public let megabytes: Double
    }

    public static let files: [File] = [
        File(name: TinyASRSTT.packFileName, gzName: "en-ru-uk.tzf.gz", megabytes: 33.4),
        File(name: TinyASRSTT.lidFileName, gzName: "tinylid.bin.gz", megabytes: 3.9),
        File(name: TinyASRSTT.vadFileName, gzName: "silero_vad.onnx.gz", megabytes: 1.9),
    ]

    /// Download all files into `dir`, skipping present ones. `progress`
    /// is 0…1 over the total size; partial/inflated files never become
    /// visible under their final name.
    public static func download(
        into dir: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let fm = FileManager.default
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let total = files.reduce(0) { $0 + $1.megabytes }
        var done = 0.0
        progress(0)
        for file in files {
            let dest = dir.appendingPathComponent(file.name)
            if isNonEmpty(dest) {
                done += file.megabytes
                progress(min(1, done / total))
                continue
            }
            guard let url = URL(string: "\(baseURL)/\(file.gzName)") else {
                throw TinyASRDownloadError.emptyResponse
            }
            let (tmpGz, response) = try await URLSession.shared.download(from: url)
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                throw TinyASRDownloadError.httpStatus(http.statusCode)
            }
            let tmpOut = dir.appendingPathComponent(file.name + ".tmp")
            try gunzip(tmpGz, to: tmpOut)
            try replaceItem(at: dest, with: tmpOut)
            guard isNonEmpty(dest) else { throw TinyASRDownloadError.emptyResponse }
            done += file.megabytes
            progress(min(1, done / total))
        }
        progress(1.0)
    }

    private static func gunzip(_ source: URL, to destination: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/gunzip")
        process.arguments = ["-dc", source.path]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
        } catch {
            throw TinyASRDownloadError.gunzipFailed(error.localizedDescription)
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw TinyASRDownloadError.gunzipFailed("exit \(process.terminationStatus)")
        }
        try data.write(to: destination, options: .atomic)
    }

    private static func isNonEmpty(_ url: URL) -> Bool {
        guard let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber else {
            return false
        }
        return size.int64Value > 0
    }

    private static func replaceItem(at dest: URL, with source: URL) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: dest.path) {
            try fm.removeItem(at: dest)
        }
        try fm.moveItem(at: source, to: dest)
    }
}
