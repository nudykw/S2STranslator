import Foundation

#if canImport(Translation)
import Translation

public enum TranslationError: Error, LocalizedError, Sendable {
    case emptyText
    case unsupportedPair(String, String)
    case languagePackNotInstalled(String, String)
    case unsupportedSourceCode(String)
    case sessionUnavailable(String)
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .emptyText:
            return "Empty text to translate."
        case .unsupportedPair(let source, let target):
            return "Language pair \(source)→\(target) is not supported by system translation."
        case .languagePackNotInstalled(let source, let target):
            return "Translation pack \(source)→\(target) is not downloaded. Open Settings → Languages → \"Translation packs\" and click \"Download pack\"."
        case .unsupportedSourceCode(let code):
            return "Source language \"\(code)\" is not recognized by the system as a supported translation language."
        case .sessionUnavailable(let why):
            return "Translation session unavailable: \(why)"
        case .failed(let why):
            return "Translation error: \(why)"
        }
    }
}

/// Protocol for the translation stage (mirrors the MVP `Translator`).
public protocol Translator: Sendable {
    func translate(text: String, source: String, target: String) async throws -> String
}

/// Apple Translation framework wrapper (P02_04).
///
/// Observable facts (spike 2026-12-26, macOS 27.3):
/// * `LanguageAvailability` supports 47 locales (~24 languages);
///   en→ru/uk, de→ru/uk, ru↔uk are `supported`, `ru→en` was `installed`.
/// * A session for an installed pair translates in ~0.07 s warm
///   (0.58 s on the very first call).
/// * Downloading a missing pack is only possible through the SwiftUI
///   `.translationTask` host (`prepareTranslation()`); there is no headless
///   download API. The host view for that lives in `TranslationHost.swift`
///   and is mounted by the UI (P02_06).
public actor AppleTranslator: Translator {
    public init() {}

    /// Translate `text`; identity when source == target (no session call),
    /// long texts are chunked by sentences (limit 800 chars).
    public func translate(text: String, source: String, target: String) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TranslationError.emptyText }
        let src = Self.baseCode(source)
        let tgt = Self.baseCode(target)
        guard !src.isEmpty, !tgt.isEmpty else {
            throw TranslationError.unsupportedSourceCode(source)
        }
        if src == tgt { return trimmed }

        let availability = LanguageAvailability()
        let sourceLanguage = Locale.Language(identifier: src)
        let targetLanguage = Locale.Language(identifier: tgt)
        let status = await availability.status(from: sourceLanguage, to: targetLanguage)
        switch status {
        case .installed:
            break
        case .supported:
            throw TranslationError.languagePackNotInstalled(src, tgt)
        case .unsupported:
            throw TranslationError.unsupportedPair(src, tgt)
        @unknown default:
            throw TranslationError.unsupportedPair(src, tgt)
        }

        guard #available(macOS 26.0, *) else {
            throw TranslationError.sessionUnavailable(
                "requires a SwiftUI .translationTask host (macOS < 26)"
            )
        }
        // NOTE: a fresh session per call; TranslationSession is not Sendable
        // and cannot be stored/cached across actor boundaries in Swift 6.
        // Warm latency is ~0.07 s regardless (spike 2026-12-26).
        let session = TranslationSession(installedSource: sourceLanguage, target: targetLanguage)
        var translated: [String] = []
        for chunk in TextChunker.chunk(trimmed, maxLength: 800) {
            var lastError: Error?
            var done = false
            // `translationd` can be interrupted (restart, pack install):
            // retry once before giving up on the phrase.
            for attempt in 0..<2 {
                do {
                    let response = try await session.translate(chunk)
                    translated.append(response.targetText)
                    done = true
                    break
                } catch {
                    lastError = error
                    if attempt == 0 {
                        try? await Task.sleep(nanoseconds: 200_000_000)
                    }
                }
            }
            if !done {
                throw TranslationError.failed(lastError?.localizedDescription ?? "unknown")
            }
        }
        return translated.joined(separator: " ")
    }

    /// Language pack status for a pair ("installed" / "supported" / "unsupported").
    public static func status(from source: String, to target: String) async -> LanguageAvailability.Status {
        let src = baseCode(source)
        let tgt = baseCode(target)
        // Same-language pairs are not a translation and make the framework
        // log an error ("pairing isn't supported: en_US-en_US").
        if src == tgt { return .unsupported }
        let availability = LanguageAvailability()
        return await availability.status(
            from: Locale.Language(identifier: src),
            to: Locale.Language(identifier: tgt)
        )
    }

    /// Base language codes supported by Apple Translation (e.g. "en", "ru", "uk").
    public static func supportedBaseLanguages() async -> [String] {
        let availability = LanguageAvailability()
        let languages = await availability.supportedLanguages
        var codes = Set<String>()
        for language in languages {
            let code = String(language.minimalIdentifier.split(separator: "-").first ?? "")
            if !code.isEmpty { codes.insert(code.lowercased()) }
        }
        return codes.sorted()
    }

    /// Whisper gives "en"/"ru"; Apple IDs use e.g. "ru-Cyrl-RU". Compare
    /// on the base code only.
    public static func baseCode(_ identifier: String) -> String {
        let first = identifier.lowercased().split(separator: "-").first ?? ""
        return String(first)
    }

}

/// Sentence-boundary chunking for long texts (limit 800 chars).
public enum TextChunker {
    public static func chunk(_ text: String, maxLength: Int) -> [String] {
        guard maxLength > 0 else { return [text] }
        if text.count <= maxLength { return [text] }

        var chunks: [String] = []
        var current = ""
        let sentenceEnders: Set<Character> = [".", "!", "?", "…", "。", "！", "？"]

        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            current.append(character)
            let isBoundary = sentenceEnders.contains(character)
                && (text.index(after: index) == text.endIndex
                    || text[text.index(after: index)] == " "
                    || text[text.index(after: index)] == "\n")
            if (isBoundary && current.count >= maxLength / 2) || current.count >= maxLength {
                chunks.append(current.trimmingCharacters(in: .whitespacesAndNewlines))
                current = ""
            }
            index = text.index(after: index)
        }
        let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { chunks.append(tail) }
        return chunks.filter { !$0.isEmpty }
    }
}
#endif
