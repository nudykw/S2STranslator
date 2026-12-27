#if canImport(SwiftUI) && canImport(Translation)
import SwiftUI
import Translation

/// SwiftUI host for `.translationTask` (grill P02_04, Q2/Q4).
///
/// The system only lets apps download/install translation packs through a
/// `TranslationSession` handed to `.translationTask`; there is no headless
/// download API. The UI (P02_06) mounts this invisible host and calls
/// `prepare(source:target:)` when the user clicks "Download pack".
@available(macOS 15.0, *)
@MainActor
public final class TranslationHostModel: ObservableObject {
    @Published public var configuration: TranslationSession.Configuration?
    /// Session from the task; valid while the host view is mounted.
    public private(set) var session: TranslationSession?
    /// Called after the session becomes available.
    public var onSession: ((TranslationSession) -> Void)?

    public init() {}

    /// Ask SwiftUI to give us a session for the pair.
    public func requestSession(source: String, target: String) {
        configuration = TranslationSession.Configuration(
            source: Locale.Language(identifier: AppleTranslator.baseCode(source)),
            target: Locale.Language(identifier: AppleTranslator.baseCode(target))
        )
    }

    /// Trigger the system download prompt for the pair (user-initiated only).
    public func prepare(source: String, target: String) {
        requestSession(source: source, target: target)
    }

    fileprivate func accept(session: TranslationSession) {
        self.session = session
        onSession?(session)
    }
}

/// Invisible view: put it in the app hierarchy (e.g. behind the menu-bar
/// popover) and never show it.
@available(macOS 15.0, *)
public struct TranslationHostView: View {
    @ObservedObject public var model: TranslationHostModel

    public init(model: TranslationHostModel) {
        self.model = model
    }

    public var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .translationTask(model.configuration) { session in
                model.accept(session: session)
                // Keep the closure (and thus the session) alive while the
                // host is mounted; cancellation happens when the view goes away.
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 60 * 1_000_000_000)
                }
            }
    }
}

@available(macOS 15.0, *)
public extension TranslationHostModel {
    /// Explicit download request (only from a user action).
    func prepareAndWait(source: String, target: String, timeout: TimeInterval = 300) async throws {
        prepare(source: source, target: target)
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let session {
                // TranslationSession is a non-Sendable class; the session
                // belongs to the SwiftUI task and is used only here.
                nonisolated(unsafe) let current = session
                try await current.prepareTranslation()
                return
            }
            try? await Task.sleep(nanoseconds: 50 * 1_000_000)
        }
        throw TranslationError.sessionUnavailable("SwiftUI host did not provide a session within \(Int(timeout)) s")
    }
}
#endif
