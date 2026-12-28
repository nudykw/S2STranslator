import Foundation

/// Short sample phrase spoken when the user previews a voice in Settings
/// ("Listen to voice"). One phrase per Apple Translation base language,
/// English as the fallback.
public enum VoiceSample {
    public static let fallback = "Hello! This is how this voice sounds."

    private static let phrases: [String: String] = [
        "ar": "مرحبا! هكذا يبدو هذا الصوت.",
        "de": "Hallo! So klingt diese Stimme.",
        "en": "Hello! This is how this voice sounds.",
        "es": "¡Hola! Así suena esta voz.",
        "fr": "Bonjour ! Voici comment sonne cette voix.",
        "hi": "नमस्ते! यह आवाज़ ऐसी सुनाई देती है।",
        "id": "Halo! Begitulah suara ini terdengar.",
        "it": "Ciao! Ecco come suona questa voce.",
        "ja": "こんにちは！この声はこのように聞こえます。",
        "ko": "안녕하세요! 이 목소리는 이렇게 들립니다.",
        "nl": "Hallo! Zo klinkt deze stem.",
        "pl": "Cześć! Tak brzmi ten głos.",
        "pt": "Olá! É assim que esta voz soa.",
        "ru": "Привет! Так звучит этот голос.",
        "th": "สวัสดี! เสียงนี้ฟังดูเป็นแบบนี้",
        "tr": "Merhaba! Bu ses böyle geliyor.",
        "uk": "Привіт! Так звучить цей голос.",
        "vi": "Xin chào! Giọng này nghe như thế này.",
        "zh": "你好！这个声音听起来是这样的。",
    ]

    /// Sample phrase for a base language code (`ru`, `uk`, `en`, …).
    public static func text(for language: String) -> String {
        let code = language.lowercased()
        if let exact = phrases[code] { return exact }
        let base = String(code.split(separator: "-").first ?? "")
        return phrases[base] ?? fallback
    }
}
