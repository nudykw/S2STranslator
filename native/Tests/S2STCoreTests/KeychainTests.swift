import Testing
@testable import S2STCore

struct KeychainTests {
    @Test("KeychainAPIKeyStore roundtrip")
    func roundtrip() throws {
        let store = KeychainAPIKeyStore(
            service: "local.s2st.translator.test", account: "roundtrip"
        )
        try? store.delete()
        defer { try? store.delete() }
        #expect(store.key() == nil)
        try store.save("test-key-123")
        #expect(store.key() == "test-key-123")
        #expect(store.hasKey)
        // Re-save goes through the SecItemUpdate path.
        try store.save("test-key-456")
        #expect(store.key() == "test-key-456")
        try store.delete()
        #expect(store.key() == nil)
    }
}