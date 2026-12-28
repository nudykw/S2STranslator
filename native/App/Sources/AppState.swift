import AppKit
import Foundation
import OSLog
import ServiceManagement
import S2STCore
import SwiftUI

/// Observable state shared by the menu-bar popover, settings and onboarding.
@MainActor
final class AppState: ObservableObject {
    enum Status: Equatable {
        case idle
        case starting
        case running
        case paused
        case failed(String)

        var label: String {
            switch self {
            case .idle: return String(localized: "Остановлено")
            case .starting: return String(localized: "Запуск…")
            case .running: return String(localized: "Перевод идёт")
            case .paused: return String(localized: "Пауза")
            case .failed(let message): return message
            }
        }
    }

    @Published var config: Config {
        didSet { persist() }
    }
    @Published var status: Status = .idle
    @Published var lastPhrase: String = ""
    @Published var lastTranslation: String = ""
    @Published var sourceLanguage: String = ""
    @Published var errorMessage: String?

    @Published var permissionGranted: Bool = SystemPermissions.hasScreenRecording
    @Published var availableApps: [AudioApp] = []
    @Published var targetLanguages: [String] = ["ru", "uk"]
    @Published var sttModels: [String] = ["tiny", "base", "small", "large-v3", "turbo"]
    @Published var pairStatus: [String: String] = [:]
    @Published var downloading = false
    @Published var packStatuses: [String: String] = [:]
    @Published var downloadingPack: String?
    @Published var voicesRevision = 0
    @Published var voiceDownloadProgress: [String: Double] = [:]
    @Published var voiceCatalogFilter: VoiceCatalogFilter = .target
    @Published var previewing = false

    /// Which languages the Piper voice catalog list shows: the translation
    /// language (default), one explicit language, or all of them.
    enum VoiceCatalogFilter: Hashable {
        case target
        case language(String)
        case all
    }
    let translationHost = TranslationHostModel()

    private var pipeline: Pipeline?
    private var piperInstance: PiperTTS?
    private var previewOutput: AudioOutput?
    private let hotkey = HotkeyManager()
    @Published var needsOnboarding = false
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled

    init() {
        if let url = try? AppPaths.configURL,
           let loaded = try? Config.load(from: url) {
            config = loaded
        } else {
            config = Config()
        }
        try? AppPaths.ensureDirectories()
        refreshPermission()
        refreshApps()
        needsOnboarding = !permissionGranted
        hotkey.onPress = { [weak self] in
            Task { @MainActor [weak self] in self?.togglePause() }
        }
        hotkey.register()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.applicationDidBecomeActive() }
        }
        Task { await refreshLanguages() }
    }

    /// Called when the app becomes active again (e.g. returned from System
    /// Settings after toggling the permission): re-check and auto-start.
    func applicationDidBecomeActive() {
        let wasGranted = permissionGranted
        refreshPermission()
        guard permissionGranted else { return }
        needsOnboarding = permissionGranted && !needsOnboarding ? false : false
        if !wasGranted || status == .idle || isPermissionFailure {
            needsOnboarding = false
            if status == .idle || isPermissionFailure {
                startPipeline()
            }
        }
    }

    private var isPermissionFailure: Bool {
        if case .failed = status { return true }
        return false
    }

    /// Called once the UI is up: start automatically if the app is ready
    /// (decision Q4), otherwise open the onboarding window.
    func bootstrap() {
        refreshPermission()
        Self.log.info("bootstrap: permissionGranted=\(self.permissionGranted)")
        if permissionGranted {
            if status == .idle { startPipeline() }
        } else {
            needsOnboarding = true
            // Register the app in the TCC list and show the system prompt
            // (macOS only adds the app to "Screen Recording" after a request).
            _ = SystemPermissions.requestScreenRecording()
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = enabled
        } catch {
            errorMessage = error.localizedDescription
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    // MARK: - Config

    private func persist() {
        do {
            try AppPaths.ensureDirectories()
            try config.save(to: AppPaths.configURL)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Permissions / environment

    func refreshPermission() {
        permissionGranted = SystemPermissions.hasScreenRecording
    }

    func requestPermission() {
        if !SystemPermissions.hasScreenRecording {
            _ = SystemPermissions.requestScreenRecording()
        }
        SystemPermissions.openScreenRecordingSettings()
        refreshPermission()
    }

    func refreshApps() {
        availableApps = AudioApps.runningOutputProcesses()
    }

    func refreshLanguages() async {
        let supported = await AppleTranslator.supportedBaseLanguages()
        let withVoice = supported.filter { SystemVoices.hasVoice(for: $0) }
        targetLanguages = withVoice
        var statuses: [String: String] = [:]
        for language in withVoice {
            let status = await AppleTranslator.status(from: "en", to: language)
            statuses[language] = String(describing: status)
        }
        pairStatus = statuses
    }

    // MARK: - Translation packs & voices

    var targetVoiceLanguage: String {
        config.target.language.lowercased() == "auto" ? "ru" : config.target.language
    }

    /// Piper voice ids found in AppPaths.voicesDir for a language.
    func piperVoiceIDs(for language: String) -> [String] {
        if piperInstance == nil {
            piperInstance = try? PiperTTS()
        }
        return piperInstance?.voices(for: language).map(\.id) ?? []
    }

    /// Catalog voices (huggingface.co/rhasspy/piper-voices) for a language.
    func piperCatalogVoices(for language: String) -> [PiperVoiceCatalog.Voice] {
        PiperVoiceCatalog.voices(for: language)
    }

    /// Languages that have at least one Piper voice (sorted).
    var voiceCatalogLanguageCodes: [String] {
        Array(Set(PiperVoiceCatalog.all.map(\.language))).sorted()
    }

    /// Voices shown in the download list for the current filter.
    var voiceCatalogVoices: [PiperVoiceCatalog.Voice] {
        switch voiceCatalogFilter {
        case .target: return PiperVoiceCatalog.voices(for: targetVoiceLanguage)
        case .language(let code): return PiperVoiceCatalog.voices(for: code)
        case .all: return PiperVoiceCatalog.all
        }
    }

    /// True when this catalog voice is already downloaded into the voices folder.
    func isPiperVoiceInstalled(_ voice: PiperVoiceCatalog.Voice) -> Bool {
        piperVoiceIDs(for: voice.language).contains(voice.id)
    }

    private func piperOrCreate() throws -> PiperTTS {
        if let piperInstance { return piperInstance }
        let piper = try PiperTTS()
        piperInstance = piper
        return piper
    }

    /// Speak a short sample phrase with the selected voice (Piper or the
    /// system AVSpeech voice of the current target language).
    func previewSelectedVoice() {
        guard !previewing else { return }
        previewing = true
        let language = targetVoiceLanguage
        let voiceID = config.target.voice
        let engine = config.engine.tts.lowercased()
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.previewing = false }
            do {
                let text = VoiceSample.text(for: language)
                let samples: [Float]
                if engine == "piper" {
                    let piper = try self.piperOrCreate()
                    samples = try await piper.synthesize(
                        text: text, language: language, voiceID: voiceID
                    )
                } else {
                    let tts = SpeechSynthesizerTTS()
                    samples = try await tts.synthesize(
                        text: text, language: language, voiceID: voiceID
                    )
                }
                Self.log.info("preview: engine=\(engine, privacy: .public) voice=\(voiceID, privacy: .public) samples=\(samples.count)")
                try self.playPreview(samples)
            } catch {
                self.errorMessage = error.localizedDescription
            }
        }
    }

    private func playPreview(_ samples: [Float]) throws {
        guard !samples.isEmpty else { return }
        let output: AudioOutput
        if let previewOutput {
            output = previewOutput
        } else {
            output = try AudioOutput(deviceName: config.audio.outputDevice)
            previewOutput = output
        }
        try output.start()
        output.enqueue(samples)
    }

    /// User-initiated download of a Piper voice: progress in
    /// `voiceDownloadProgress`, then the voice is reloaded into the picker
    /// and selected.
    func downloadPiperVoice(_ id: String) {
        guard voiceDownloadProgress[id] == nil else { return }
        voiceDownloadProgress[id] = 0
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await PiperVoiceDownloader.download(voiceID: id, into: AppPaths.voicesDir) { fraction in
                    Task { @MainActor [weak self] in
                        self?.voiceDownloadProgress[id] = fraction
                    }
                }
                self.voiceDownloadProgress[id] = nil
                self.piperInstance?.reloadVoices()
                self.voicesRevision += 1
                // Select the new voice only when it belongs to the current
                // target language (the catalog can show all languages).
                if PiperVoiceCatalog.voice(id: id)?.language == self.targetVoiceLanguage {
                    self.config.target.voice = id
                }
            } catch {
                self.voiceDownloadProgress[id] = nil
                self.errorMessage = error.localizedDescription
            }
        }
    }

    var voicesForTarget: [SpeechVoice] {
        _ = voicesRevision  // re-read after the user downloads voices in Settings
        return SystemVoices.voices(for: targetVoiceLanguage)
    }

    func refreshVoices() {
        voicesRevision += 1
    }

    func openTranslationSettings() {
        SystemPermissions.openTranslationSettings()
    }

    func openSpokenContentSettings() {
        SystemPermissions.openSpokenContentSettings()
    }

    /// Pairs to check/offer for download: en→target and (if pinned) source→target.
    var packPairs: [(source: String, target: String)] {
        guard config.target.language.lowercased() != "auto" else { return [] }
        let target = config.target.language.lowercased()
        var pairs = [("en", target)]
        let source = config.source.language.lowercased()
        if source != "auto", source != "en", source != target {
            pairs.append((source, target))
        }
        return pairs.filter { $0.0 != $0.1 }
    }

    func refreshPackStatus() async {
        var result: [String: String] = [:]
        for pair in packPairs {
            let status = await AppleTranslator.status(from: pair.source, to: pair.target)
            switch status {
            case .installed: result["\(pair.source)>\(pair.target)"] = "installed"
            case .supported: result["\(pair.source)>\(pair.target)"] = "supported"
            default: result["\(pair.source)>\(pair.target)"] = "unsupported"
            }
        }
        packStatuses = result
    }

    /// User-initiated download (never automatic): SwiftUI `.translationTask`
    /// gives a session with `prepareTranslation()`; macOS shows its own
    /// download prompt.
    func downloadPack(source: String, target: String) async {
        let key = "\(source)>\(target)"
        downloadingPack = key
        do {
            try await translationHost.prepareAndWait(source: source, target: target, timeout: 600)
            await refreshPackStatus()
        } catch {
            errorMessage = error.localizedDescription
        }
        downloadingPack = nil
    }

    // MARK: - Pipeline

    func startPipeline() {
        guard pipeline == nil else {
            Self.log.info("startPipeline: already have a pipeline instance")
            return
        }
        refreshPermission()
        guard permissionGranted else {
            Self.log.error("startPipeline: no screen-recording permission (CGPreflightScreenCaptureAccess=false)")
            status = .failed(String(localized: "Нет разрешения на запись системного звука"))
            return
        }
        Self.log.info("startPipeline: permission granted, starting")
        errorMessage = nil
        let pipe = Pipeline(config: config)
        pipe.onEvent = { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handle(event)
            }
        }
        pipeline = pipe
        status = .starting
        Task {
            do {
                try await pipe.start()
                status = .running
            } catch {
                Self.log.error("startPipeline failed: \(error.localizedDescription, privacy: .public)")
                pipeline = nil
                status = .failed(error.localizedDescription)
            }
        }
    }

    func stopPipeline() {
        pipeline?.stop()
        pipeline = nil
        status = .idle
        errorMessage = nil
    }

    func togglePause() {
        guard let pipeline else { return }
        if status == .paused {
            pipeline.setPaused(false)
            status = .running
        } else if status == .running {
            pipeline.setPaused(true)
            status = .paused
        }
    }

    private static let log = Logger(subsystem: "local.s2st.translator", category: "pipeline")

    private func handle(_ event: PipelineEvent) {
        switch event {
        case .started(let source):
            Self.log.info("event started source=\(source, privacy: .public)")
        case .languageDetected(let code):
            Self.log.info("event language=\(code, privacy: .public)")
        case .transcript(let text, let language, let duration):
            Self.log.info("event transcript lang=\(language, privacy: .public) dur=\(duration) text=\(text, privacy: .public)")
        case .translation(_, let translated, let target):
            Self.log.info("event translation target=\(target, privacy: .public) text=\(translated, privacy: .public)")
        case .spoke(let duration, let latency):
            Self.log.info("event spoke dur=\(duration) latency=\(latency)")
        case .warning(let message):
            Self.log.warning("event warning \(message, privacy: .public)")
        case .error(let message):
            Self.log.error("event error \(message, privacy: .public)")
        case .stopped:
            Self.log.info("event stopped")
        }
        switch event {
        case .started:
            status = .running
        case .languageDetected(let code):
            sourceLanguage = code
        case .transcript(let text, _, _):
            lastPhrase = text
        case .translation(_, let translated, _):
            lastTranslation = translated
        case .warning, .spoke:
            break
        case .error(let message):
            errorMessage = message
        case .stopped:
            status = .idle
        }
    }

    // MARK: - Misc helpers

    var targetTitle: String {
        config.target.language.lowercased() == "auto"
            ? String(localized: "Авто")
            : config.target.language.uppercased()
    }

    var sourceTitle: String {
        switch config.source.language.lowercased() {
        case "auto": return String(localized: "Авто")
        default: return config.source.language.uppercased()
        }
    }

    func revealConfigInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([AppPaths.configURL])
    }
}
