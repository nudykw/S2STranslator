import Foundation
import Testing
@testable import S2STCore

struct UpdateCheckerTests {
    private func payload(tag: String, draft: Bool = false, prerelease: Bool = false) -> Data {
        let json = """
        {"tag_name": "\(tag)", "name": "Release \(tag)",
         "html_url": "https://github.com/nudykw/S2STranslator/releases/tag/\(tag)",
         "draft": \(draft), "prerelease": \(prerelease)}
        """
        return Data(json.utf8)
    }

    @Test("Version comparison is numeric and dotted")
    func versionComparison() {
        #expect(UpdateChecker.isNewer("0.4.0", than: "0.3.0"))
        #expect(UpdateChecker.isNewer("0.10.0", than: "0.9.1"))
        #expect(UpdateChecker.isNewer("1.0", than: "0.9.9"))
        #expect(UpdateChecker.isNewer("0.3.1", than: "0.3.0"))

        #expect(!UpdateChecker.isNewer("0.3.0", than: "0.3.0"))
        #expect(!UpdateChecker.isNewer("0.3.0", than: "0.4.0"))
        #expect(!UpdateChecker.isNewer("0.9.1", than: "0.10.0"))
    }

    @Test("A leading v is stripped")
    func normalizedVersion() {
        #expect(UpdateChecker.normalizedVersion("v0.4.0") == "0.4.0")
        #expect(UpdateChecker.normalizedVersion(" 0.4.0 ") == "0.4.0")
    }

    @Test("Latest release JSON is parsed and drafts/prereleases ignored")
    func parseRelease() throws {
        let info = try #require(UpdateChecker.latestRelease(from: payload(tag: "v0.4.0")))
        #expect(info.version == "0.4.0")
        #expect(info.pageURL?.absoluteString == "https://github.com/nudykw/S2STranslator/releases/tag/v0.4.0")

        #expect(UpdateChecker.latestRelease(from: payload(tag: "v0.4.0", draft: true)) == nil)
        #expect(UpdateChecker.latestRelease(from: payload(tag: "v0.4.0", prerelease: true)) == nil)
        #expect(UpdateChecker.latestRelease(from: Data("not json".utf8)) == nil)
        #expect(UpdateChecker.latestRelease(from: payload(tag: "v")) == nil)
    }

    @Test("An update is offered only when the release is newer")
    func availableUpdate() throws {
        let newer = try #require(UpdateChecker.availableUpdate(from: payload(tag: "v0.4.0"), currentVersion: "0.3.0"))
        #expect(newer.version == "0.4.0")

        #expect(UpdateChecker.availableUpdate(from: payload(tag: "v0.3.0"), currentVersion: "0.3.0") == nil)
        #expect(UpdateChecker.availableUpdate(from: payload(tag: "v0.2.0"), currentVersion: "0.3.0") == nil)
    }
}
