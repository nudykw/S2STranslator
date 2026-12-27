import Foundation

/// Source-language stability rules (grill P02_03):
/// * detections on phrases shorter than `minPhraseDuration` are ignored;
/// * the stable language changes only after `requiredConsecutive`
///   consecutive detections of the new language;
/// * before the first stable language `stableLanguage` stays `nil`
///   ("detecting language" — do not translate yet);
/// * a pinned language (`source.language != auto`) disables detection.
public struct LanguageTracker: Sendable {
    public static let minPhraseDuration: Double = 1.5
    public static let requiredConsecutive: Int = 2

    public private(set) var stableLanguage: String?
    private let pinnedLanguage: String?
    private var pending: (language: String, count: Int)?

    public init(pinnedLanguage: String? = nil) {
        let normalized = pinnedLanguage?.lowercased()
        if let normalized, !normalized.isEmpty, normalized != "auto" {
            self.pinnedLanguage = normalized
            self.stableLanguage = normalized
        } else {
            self.pinnedLanguage = nil
            self.stableLanguage = nil
        }
    }

    public var isPinned: Bool { pinnedLanguage != nil }

    /// Feed one detection; returns the stable language after the update
    /// (`nil` while the language is not determined yet).
    @discardableResult
    public mutating func observe(language: String, duration: Double) -> String? {
        if isPinned {
            return pinnedLanguage
        }
        let code = language.lowercased()
        guard !code.isEmpty, code != "auto" else { return stableLanguage }
        guard duration >= Self.minPhraseDuration else { return stableLanguage }

        if code == stableLanguage {
            pending = nil
            return stableLanguage
        }
        if var current = pending, current.language == code {
            current.count += 1
            pending = current
        } else {
            pending = (code, 1)
        }
        if let current = pending, current.count >= Self.requiredConsecutive {
            stableLanguage = current.language
            pending = nil
        }
        return stableLanguage
    }

    public mutating func reset() {
        pending = nil
        stableLanguage = pinnedLanguage
    }
}
