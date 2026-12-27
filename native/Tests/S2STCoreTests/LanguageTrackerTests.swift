import Testing
@testable import S2STCore

struct LanguageTrackerTests {
    @Test("Short phrases are ignored")
    func shortPhrasesIgnored() {
        var tracker = LanguageTracker()
        #expect(tracker.observe(language: "ru", duration: 1.0) == nil)
        #expect(tracker.observe(language: "ru", duration: 1.0) == nil)
        #expect(tracker.stableLanguage == nil)
    }

    @Test("Stable language requires two consecutive detections")
    func twoConsecutiveDetections() {
        var tracker = LanguageTracker()
        #expect(tracker.observe(language: "en", duration: 2.0) == nil)
        #expect(tracker.observe(language: "en", duration: 1.5) == "en")
    }

    @Test("A single different detection does not flip the language")
    func singleDiffDoesNotFlip() {
        var tracker = LanguageTracker()
        _ = tracker.observe(language: "en", duration: 2.0)
        _ = tracker.observe(language: "en", duration: 2.0)
        #expect(tracker.observe(language: "de", duration: 2.0) == "en")
        #expect(tracker.observe(language: "en", duration: 2.0) == "en")
    }

    @Test("Two consecutive new detections flip the language")
    func twoDiffFlips() {
        var tracker = LanguageTracker()
        _ = tracker.observe(language: "en", duration: 2.0)
        _ = tracker.observe(language: "en", duration: 2.0)
        _ = tracker.observe(language: "de", duration: 2.0)
        #expect(tracker.observe(language: "de", duration: 2.0) == "de")
    }

    @Test("Pinned language bypasses detection")
    func pinnedLanguage() {
        var tracker = LanguageTracker(pinnedLanguage: "de")
        #expect(tracker.observe(language: "en", duration: 2.0) == "de")
        #expect(tracker.observe(language: "en", duration: 2.0) == "de")
    }
}
