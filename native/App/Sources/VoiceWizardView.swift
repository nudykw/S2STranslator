import AppKit
import S2STCore
import SwiftUI

/// The three voice-mode cards, shared by the voice setup wizard (step 2)
/// and the first-run onboarding step (P04_01, D28): the copy exists once.
struct VoiceModeChooser: View {
    @Binding var mode: VoiceSetupMode
    @Binding var cloudConsent: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(VoiceSetupMode.allCases, id: \.self) { candidate in
                card(candidate)
            }
        }
    }

    @ViewBuilder
    private func card(_ candidate: VoiceSetupMode) -> some View {
        let selected = mode == candidate
        VStack(alignment: .leading, spacing: 4) {
            Button {
                mode = candidate
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                        .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                    Text(Self.title(candidate))
                        .font(.headline)
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Self.summary(candidate))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(Self.downloadNote(candidate))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(Self.privacy(candidate))
                        .font(.caption2)
                        .foregroundStyle(candidate == .cloudDirect ? Color.red : Color.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    Text(Self.pluses(candidate))
                        .font(.caption2)
                    Text(Self.minuses(candidate))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if candidate == .cloudDirect && selected {
                Toggle(isOn: $cloudConsent) {
                    Text(String(localized: "I understand that all captured audio goes to Google's cloud"))
                        .font(.caption)
                }
                .toggleStyle(.checkbox)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(selected ? Color.accentColor.opacity(0.08) : Color.secondary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(selected ? Color.accentColor : Color.clear, lineWidth: 1)
        )
    }

    // MARK: - Canonical copy (D24: English values are the source)

    static func title(_ mode: VoiceSetupMode) -> String {
        switch mode {
        case .systemVoice: return String(localized: "System voice (local)")
        case .piper: return String(localized: "Piper neural voice (local)")
        case .cloudDirect: return String(localized: "Cloud speech-to-speech (Gemini)")
        }
    }

    static func summary(_ mode: VoiceSetupMode) -> String {
        switch mode {
        case .systemVoice:
            return String(localized: "macOS built-in AVSpeech voices; works immediately.")
        case .piper:
            return String(localized: "Local neural TTS (Piper ONNX + espeak-ng bundled); voices download in-app.")
        case .cloudDirect:
            return String(localized: "Gemini Live Translate: speech in → translated speech out.")
        }
    }

    /// P04_04: what has to be downloaded for the mode (same copy as the
    /// README output-modes table, D24).
    static func downloadNote(_ mode: VoiceSetupMode) -> String {
        switch mode {
        case .systemVoice:
            return String(localized: "Download: nothing (macOS built-in).")
        case .piper:
            return String(localized: "Download: ~63 MB per Piper voice.")
        case .cloudDirect:
            return String(localized: "Download: nothing — an API key is all you need.")
        }
    }

    static func pluses(_ mode: VoiceSetupMode) -> String {
        switch mode {
        case .systemVoice:
            return String(localized: "Pluses: nothing to download, no key, no network, low CPU/RAM.")
        case .piper:
            return String(localized: "Pluses: more natural than compact system voices, offline, speed adapted to the phrase, preview.")
        case .cloudDirect:
            return String(localized: "Pluses: most convenient — nothing to choose or download, natural voice-to-voice, free tier needs no card.")
        }
    }

    static func minuses(_ mode: VoiceSetupMode) -> String {
        switch mode {
        case .systemVoice:
            return String(localized: "Minuses: compact quality unless Enhanced/Premium voices are added in System Settings; fewer voices; more robotic.")
        case .piper:
            return String(localized: "Minuses: ~63 MB per voice, a matching voice must be downloaded, a bit more CPU/RAM.")
        case .cloudDirect:
            return String(localized: "Minuses: Gemini API key required, internet, free-tier limits; no transcript control; no offline.")
        }
    }

    static func privacy(_ mode: VoiceSetupMode) -> String {
        switch mode {
        case .systemVoice, .piper:
            return String(localized: "Privacy: local — audio never leaves the Mac.")
        case .cloudDirect:
            return String(localized: "Privacy: NOT anonymous — everything the app captures (all audio) is sent to Google's cloud.")
        }
    }
}

/// Voice setup wizard (P04_01, D20/D24): intro → choose a mode → configure
/// it → summary/apply. Edits a draft config; Cancel/close changes nothing.
struct VoiceWizardView: View {
    @ObservedObject var state: AppState
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var step = 0
    @State private var mode: VoiceSetupMode = .systemVoice
    @State private var voice = ""
    @State private var cloudConsent = false
    @State private var allLanguages = false
    @State private var errorText: String?

    private var targetLanguage: String { state.targetVoiceLanguage }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(stepTitle)
                .font(.title2.bold())

            ScrollView {
                stepContent
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: .infinity)

            if let errorText {
                Text(errorText)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                if step > 0 {
                    Button(String(localized: "Back")) { step -= 1 }
                }
                Spacer()
                Button(String(localized: "Cancel")) { closeWindow() }
                if step < 3 {
                    Button(String(localized: "Next")) { step += 1 }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!canAdvance)
                } else {
                    Button(String(localized: "Apply")) { apply() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(20)
        .frame(width: 620, height: 560)
        .onAppear { loadCurrent() }
        .onChange(of: mode) { _, newMode in normalizeVoice(for: newMode) }
        .onChange(of: state.voicesRevision) { _, _ in
            if mode == .piper && voice.isEmpty {
                voice = state.piperVoiceIDs(for: targetLanguage).first ?? ""
            }
        }
    }

    // MARK: - Steps

    private var stepTitle: String {
        switch step {
        case 0: return String(localized: "Voice setup wizard")
        case 1: return String(localized: "Voice mode")
        case 2: return VoiceModeChooser.title(mode)
        default: return String(localized: "Summary")
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case 0: introStep
        case 1: VoiceModeChooser(mode: $mode, cloudConsent: $cloudConsent)
        case 2: configureStep
        default: summaryStep
        }
    }

    private var introStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey("This wizard configures how S2STranslator voices the translation."))
            Text(String(localized: "Current mode:") + " " + currentModeSummary)
                .foregroundStyle(.secondary)
            Text(LocalizedStringKey("Reopen the wizard any time from Settings or the menu-bar popover."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var currentModeSummary: String {
        let current = VoiceSetupMode.current(for: state.config)
        switch current {
        case .systemVoice:
            return VoiceModeChooser.title(.systemVoice) + " · AVSpeech"
        case .piper:
            return VoiceModeChooser.title(.piper) + " · " + state.config.target.voice
        case .cloudDirect:
            return VoiceModeChooser.title(.cloudDirect)
        }
    }

    @ViewBuilder
    private var configureStep: some View {
        switch mode {
        case .systemVoice: systemVoiceSection
        case .piper: piperSection
        case .cloudDirect: cloudSection
        }
    }

    // MARK: - Configure: system voice

    private var systemVoiceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(String(localized: "Voice"), selection: $voice) {
                Text(String(localized: "Best (automatic)")).tag("")
                ForEach(state.voicesForTarget) { candidate in
                    Text("\(candidate.name) (\(candidate.quality.label))").tag(candidate.id)
                }
            }
            Button {
                state.previewVoice(engine: "avspeech", voice: voice)
            } label: {
                Label(String(localized: "Listen to voice"), systemImage: "play.circle")
            }
            .disabled(state.previewing)
            if let best = SystemVoices.bestVoice(for: targetLanguage) {
                Text(String(localized: "Currently available:") + " \(best.name) (\(best.quality.label))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Button(String(localized: "Set up voices in the system…")) {
                    state.openSpokenContentSettings()
                }
                Button(String(localized: "Refresh list")) {
                    state.refreshVoices()
                }
            }
            Text(LocalizedStringKey("Basic voices are already in the system. Enhanced/Premium voices are downloaded in System Settings → Spoken Content → Manage Voices, then press «Refresh list»."))
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(VoiceModeChooser.privacy(.systemVoice))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Configure: Piper

    private var piperSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            let installedForLanguage = state.piperVoiceIDs(for: targetLanguage)
            if installedForLanguage.isEmpty {
                Text(LocalizedStringKey("No installed Piper voices for the target language yet — download one below."))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Picker(String(localized: "Voice"), selection: $voice) {
                Text("—").tag("")
                ForEach(installedForLanguage, id: \.self) { id in
                    Text(id).tag(id)
                }
            }
            Button {
                state.previewVoice(engine: "piper", voice: voice)
            } label: {
                Label(String(localized: "Listen to voice"), systemImage: "play.circle")
            }
            .disabled(voice.isEmpty || state.previewing || !installedForLanguage.contains(voice))

            Divider()
            Toggle(String(localized: "All languages"), isOn: $allLanguages)
            Text(String(localized: "Voices are downloaded from huggingface.co/rhasspy/piper-voices."))
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(allLanguages ? PiperVoiceCatalog.all : PiperVoiceCatalog.voices(for: targetLanguage)) { candidate in
                piperCatalogRow(candidate)
            }
        }
    }

    @ViewBuilder
    private func piperCatalogRow(_ candidate: PiperVoiceCatalog.Voice) -> some View {
        let installed = state.isPiperVoiceInstalled(candidate)
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(candidate.id)
                Text(candidate.quality)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if installed {
                Label(String(localized: "Downloaded"), systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
            } else if let progress = state.voiceDownloadProgress[candidate.id] {
                ProgressView(value: progress)
                    .frame(width: 80)
                Text("\(Int(progress * 100))%")
                    .font(.caption.monospacedDigit())
                    .frame(width: 36, alignment: .trailing)
            } else {
                Button(String(localized: "Download")) {
                    state.downloadPiperVoice(candidate.id)
                }
                .controlSize(.small)
            }
        }
    }

    // MARK: - Configure: cloud direct

    private var cloudSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey("Cloud mode translates voice to voice through Gemini Live Translate. Audio is sent to Google's cloud. The free tier is available in Google AI Studio — no card needed."))
                .font(.caption)
                .foregroundStyle(.secondary)
            Button(String(localized: "Get an API key…")) {
                state.openGeminiApiKeyPage()
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(String(localized: "API key"))
                TextField(String(localized: "Paste the API key here"), text: $state.geminiKeyField)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button(String(localized: "Paste from clipboard")) {
                        state.pasteGeminiKeyFromClipboard()
                    }
                    Button(String(localized: "Save")) {
                        state.saveGeminiKey()
                    }
                    .disabled(state.geminiKeyField.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            HStack {
                Text(state.hasGeminiKey
                     ? String(localized: "Key stored in the Keychain")
                     : String(localized: "No key stored"))
                Spacer()
                if state.validatingGeminiKey {
                    ProgressView().controlSize(.small)
                } else {
                    Button(String(localized: "Validate key")) {
                        Task { await state.validateGeminiKey() }
                    }
                    .disabled(!state.hasGeminiKey)
                }
                if let validated = state.geminiKeyValidated {
                    Text(validated
                         ? String(localized: "Key works")
                         : String(localized: "Key failed validation"))
                        .foregroundStyle(validated ? .green : .red)
                }
            }
            if state.hasGeminiKey {
                Button(String(localized: "Delete key"), role: .destructive) {
                    state.deleteGeminiKey()
                }
            }
            Text(VoiceModeChooser.privacy(.cloudDirect))
                .font(.caption2)
                .foregroundStyle(.red)
        }
    }

    // MARK: - Summary / apply

    private var summaryStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(String(localized: "Now:") + " " + summaryText)
                .font(.headline)
            if mode == .cloudDirect {
                Text(VoiceModeChooser.privacy(.cloudDirect))
                    .font(.caption)
                    .foregroundStyle(.red)
                if state.validatingGeminiKey {
                    ProgressView().controlSize(.small)
                } else {
                    Button(String(localized: "Validate key")) {
                        Task { await state.validateGeminiKey() }
                    }
                    .disabled(!state.hasGeminiKey)
                }
                if state.geminiKeyValidated == true {
                    Text(String(localized: "Key works"))
                        .font(.caption)
                        .foregroundStyle(.green)
                }
                if state.geminiKeyValidated == false {
                    Text(String(localized: "Key failed validation"))
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            } else {
                Button {
                    state.previewVoice(engine: mode == .piper ? "piper" : "avspeech", voice: voice)
                } label: {
                    Label(String(localized: "Listen to voice"), systemImage: "play.circle")
                }
                .disabled(state.previewing)
            }
            Text(VoiceModeChooser.minuses(mode))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var summaryText: String {
        switch mode {
        case .systemVoice:
            let voiceLabel = voice.isEmpty ? String(localized: "Best (automatic)") : voice
            return String(localized: "Cascade (local)") + " · AVSpeech · " + voiceLabel
        case .piper:
            return String(localized: "Cascade (local)") + " · Piper · " + voice
        case .cloudDirect:
            return String(localized: "Direct speech-to-speech (cloud)")
        }
    }

    // MARK: - Logic

    private var canAdvance: Bool {
        switch step {
        case 0: return true
        case 1: return mode != .cloudDirect || cloudConsent
        case 2:
            switch mode {
            case .systemVoice: return true
            case .piper: return !voice.isEmpty
            case .cloudDirect: return state.hasGeminiKey
            }
        default: return true
        }
    }

    private func loadCurrent() {
        if let pending = state.pendingWizardMode {
            mode = pending
            state.pendingWizardMode = nil
        } else {
            mode = VoiceSetupMode.current(for: state.config)
        }
        normalizeVoice(for: mode)
    }

    /// Keep `voice` valid for the chosen mode (a Piper id is not a system
    /// voice and vice versa).
    private func normalizeVoice(for newMode: VoiceSetupMode) {
        errorText = nil
        switch newMode {
        case .systemVoice:
            if !voice.isEmpty && !voice.hasPrefix("com.apple.") { voice = "" }
        case .piper:
            let installed = state.installedPiperVoiceIDs
            if !installed.contains(voice) {
                voice = state.piperVoiceIDs(for: targetLanguage).first ?? ""
            }
        case .cloudDirect:
            break
        }
    }

    private func apply() {
        errorText = nil
        do {
            let next = try VoiceSetupMode.apply(
                mode: mode,
                to: state.config,
                voice: voice,
                cloudConsent: cloudConsent,
                hasGeminiKey: state.hasGeminiKey,
                installedPiperVoices: state.installedPiperVoiceIDs
            )
            // didSet persists the config and restarts a running pipeline
            // when a start-only setting changed (incl. target.voice).
            state.config = next
            closeWindow()
        } catch {
            errorText = message(for: error)
        }
    }

    /// Closes the wizard window by its scene id — `NSApp.keyWindow` is nil
    /// when the app is not frontmost, so the previous implementation
    /// silently did nothing then.
    private func closeWindow() {
        dismissWindow(id: "voice-wizard")
    }

    private func message(for error: Error) -> String {
        guard let setupError = error as? VoiceSetupError else {
            return error.localizedDescription
        }
        switch setupError {
        case .cloudConsentMissing:
            return String(localized: "Cloud mode requires the consent checkbox.")
        case .cloudKeyMissing:
            return String(localized: "Cloud mode requires a saved Gemini API key.")
        case .piperVoiceMissing, .piperVoiceNotInstalled, .piperVoiceWrongLanguage:
            return String(localized: "Choose an installed Piper voice matching the target language.")
        case .systemVoiceInvalid:
            return String(localized: "Choose a system voice (AVSpeech) or «best automatically».")
        }
    }
}
