import Foundation

/// Information about the latest published GitHub release (P04_07).
public struct ReleaseInfo: Equatable, Sendable {
    /// Version without the leading "v" (e.g. "0.4.0").
    public let version: String
    public let pageURL: URL?
    public let name: String?

    public init(version: String, pageURL: URL? = nil, name: String? = nil) {
        self.version = version
        self.pageURL = pageURL
        self.name = name
    }
}

/// Lightweight update check against GitHub Releases (P04_07, D29).
///
/// Deliberately NOT Sparkle: the app is ad-hoc signed (D19), so every update
/// needs the user to re-grant TCC permissions anyway. This just reads
/// `releases/latest` and compares versions; the user opens the release page
/// and installs the dmg manually.
public enum UpdateChecker {
    public static let latestReleaseURL = URL(
        string: "https://api.github.com/repos/nudykw/S2STranslator/releases/latest"
    )!
    public static let releasesPageURL = URL(
        string: "https://github.com/nudykw/S2STranslator/releases/latest"
    )!

    struct GitHubRelease: Decodable {
        let tagName: String
        let name: String?
        let htmlURL: String?
        let draft: Bool?
        let prerelease: Bool?

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case name
            case htmlURL = "html_url"
            case draft
            case prerelease
        }
    }

    /// "v0.4.0" → "0.4.0".
    public static func normalizedVersion(_ tag: String) -> String {
        var value = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.lowercased().hasPrefix("v") { value.removeFirst() }
        return value
    }

    /// Numeric dotted comparison: `isNewer("0.10.0", than: "0.9.1")` is true,
    /// equal versions are not newer, missing components count as 0.
    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        func parts(_ value: String) -> [Int] {
            normalizedVersion(value).split(separator: ".").map { component in
                Int(component.prefix(while: { $0.isNumber })) ?? 0
            }
        }
        let a = parts(candidate)
        let b = parts(current)
        for index in 0..<max(a.count, b.count) {
            let lhs = index < a.count ? a[index] : 0
            let rhs = index < b.count ? b[index] : 0
            if lhs != rhs { return lhs > rhs }
        }
        return false
    }

    /// Parse a GitHub "latest release" payload; drafts and prereleases are
    /// ignored (the API normally lists only the latest published release,
    /// this is a safety net for fixtures and future switches to `/releases`).
    public static func latestRelease(from data: Data) -> ReleaseInfo? {
        guard let release = try? JSONDecoder().decode(GitHubRelease.self, from: data) else {
            return nil
        }
        if release.draft == true || release.prerelease == true { return nil }
        let version = normalizedVersion(release.tagName)
        guard !version.isEmpty else { return nil }
        return ReleaseInfo(
            version: version,
            pageURL: release.htmlURL.flatMap { URL(string: $0) },
            name: release.name
        )
    }

    /// The newer release, or nil when the app is up to date (or the payload
    /// is unusable).
    public static func availableUpdate(from data: Data, currentVersion: String) -> ReleaseInfo? {
        guard let release = latestRelease(from: data),
              isNewer(release.version, than: currentVersion) else { return nil }
        return release
    }
}
