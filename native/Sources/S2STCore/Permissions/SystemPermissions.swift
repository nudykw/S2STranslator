import AppKit
import CoreGraphics
import Foundation

/// System permission helpers (P02_02): one card — "Screen Recording &
/// System Audio" — with a deep-link into System Settings and a re-check.
public enum SystemPermissions {
    public static var hasScreenRecording: Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Triggers the system prompt once; afterwards the user has to flip
    /// the toggle in System Settings (deep-link below).
    @discardableResult
    public static func requestScreenRecording() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    /// System Settings → Language & Region (where "Translation Languages…" lives).
    public static func openTranslationSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.Localization-Settings.extension"
        ) else { return }
        NSWorkspace.shared.open(url)
    }

    /// System Settings → Accessibility → Spoken Content (voice downloads).
    public static func openSpokenContentSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.universalaccess?SpokenContent"
        ) else { return }
        NSWorkspace.shared.open(url)
    }

    public static func openScreenRecordingSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        ) else { return }
        NSWorkspace.shared.open(url)
    }

    /// macOS 14.2+ is required for Core Audio process taps.
    public static var isProcessTapSupported: Bool {
        if #available(macOS 14.2, *) { return true }
        return false
    }
}
