import Testing
@testable import S2STCore

struct TranslationTests {
    @Test("Base code strips region/script")
    func baseCode() {
        #expect(AppleTranslator.baseCode("ru-Cyrl-RU") == "ru")
        #expect(AppleTranslator.baseCode("EN-us") == "en")
        #expect(AppleTranslator.baseCode("uk") == "uk")
    }

    @Test("Short text is a single chunk")
    func shortChunk() {
        #expect(TextChunker.chunk("Привет мир.", maxLength: 800) == ["Привет мир."])
    }

    @Test("Long text splits on sentence boundaries")
    func longChunks() {
        let sentence = "Это довольно длинное предложение для проверки чанкинга текста. "
        let text = String(repeating: sentence, count: 20)  // ~1300 chars
        let chunks = TextChunker.chunk(text, maxLength: 800)
        #expect(chunks.count >= 2)
        #expect(chunks.allSatisfy { $0.count <= 800 })
        #expect(chunks.joined(separator: " ").replacingOccurrences(of: "  ", with: " ").count >= 1200)
        #expect(chunks.allSatisfy { $0.hasSuffix(".") })
    }

    @Test("Hard split when there is no sentence boundary")
    func hardSplit() {
        let text = String(repeating: "а", count: 1700)
        let chunks = TextChunker.chunk(text, maxLength: 800)
        #expect(chunks.count == 3)
        #expect(chunks.allSatisfy { $0.count <= 800 })
    }

    @Test("Identity translation returns trimmed text")
    func identity() async throws {
        let translator = AppleTranslator()
        let result = try await translator.translate(
            text: "  Привет, мир!  ", source: "ru", target: "ru-Cyrl-RU"
        )
        #expect(result == "Привет, мир!")
    }

    @Test("Empty text is rejected")
    func emptyText() async {
        let translator = AppleTranslator()
        await #expect(throws: TranslationError.self) {
            try await translator.translate(text: "   ", source: "ru", target: "en")
        }
    }

    @Test("Unsupported pair is reported before any request")
    func unsupportedPair() async {
        let translator = AppleTranslator()
        await #expect(throws: TranslationError.self) {
            try await translator.translate(text: "hello", source: "xx", target: "ru")
        }
    }
}
