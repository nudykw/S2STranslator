import Foundation

/// Application Support layout (D11): config, model and voice stores live
/// under `~/Library/Application Support/S2STranslator/`.
public enum AppPaths {
    public static var root: URL {
        let base = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        ).first ?? URL(fileURLWithPath: NSHomeDirectory())
        return base.appendingPathComponent("S2STranslator", isDirectory: true)
    }

    public static var configURL: URL {
        root.appendingPathComponent("config.yaml")
    }

    public static var modelsDir: URL {
        root.appendingPathComponent("Models", isDirectory: true)
    }

    public static var voicesDir: URL {
        root.appendingPathComponent("Voices", isDirectory: true)
    }

    /// TinyASR model files (P03_08): en-ru-uk.tzf, silero_vad.onnx, tinylid.bin.
    public static var tinyasrModelsDir: URL {
        modelsDir.appendingPathComponent("TinyASR", isDirectory: true)
    }

    public static func ensureDirectories() throws {
        for dir in [root, modelsDir, voicesDir] {
            try FileManager.default.createDirectory(
                at: dir, withIntermediateDirectories: true
            )
        }
    }
}
