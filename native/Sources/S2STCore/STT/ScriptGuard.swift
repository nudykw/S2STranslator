import Foundation

/// Guards against Whisper language misdetection (seen in practice: a short
/// Russian phrase was detected as "pt", which then triggered a missing
/// pt→ru pack error). If the transcript's script contradicts the detected
/// language, the detection is ignored.
public enum ScriptGuard {
    private static let cyrillicLanguages: Set<String> = [
        "ru", "uk", "be", "bg", "sr", "mk", "kk", "ky", "mn", "tg", "tt", "ba",
    ]
    private static let cjkLanguages: Set<String> = ["zh", "ja", "ko"]
    private static let arabicLanguages: Set<String> = ["ar", "fa", "ur", "he"]

    private static func script(_ scalar: Unicode.Scalar) -> String {
        switch scalar.value {
        case 0x0400...0x04FF: return "cyrillic"
        case 0x4E00...0x9FFF, 0x3040...0x30FF, 0xAC00...0xD7AF: return "cjk"
        case 0x0600...0x06FF, 0x0590...0x05FF: return "arabic"
        case 0x0041...0x005A, 0x0061...0x007A, 0x00C0...0x024F: return "latin"
        default: return "other"
        }
    }

    public static func isPlausible(language: String, text: String) -> Bool {
        let code = language.lowercased()
        var counts: [String: Int] = [:]
        for scalar in text.unicodeScalars {
            let kind = script(scalar)
            if kind == "other" { continue }
            counts[kind, default: 0] += 1
        }
        guard let dominant = counts.max(by: { $0.value < $1.value })?.key else {
            return true  // no letters at all — nothing to contradict
        }
        let total = counts.values.reduce(0, +)
        guard total >= 3 else { return true }  // too short to judge
        switch dominant {
        case "cyrillic":
            return cyrillicLanguages.contains(code)
        case "cjk":
            return cjkLanguages.contains(code)
        case "arabic":
            return arabicLanguages.contains(code)
        case "latin":
            return !cyrillicLanguages.contains(code)
                && !cjkLanguages.contains(code)
                && !arabicLanguages.contains(code)
        default:
            return true
        }
    }
}
