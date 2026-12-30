import AppKit
import S2STCore
import SwiftUI

/// First-run onboarding: welcome → permissions → voice mode →
/// downloads → ready.
struct OnboardingView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var step = 0
    @State private var voiceMode: VoiceSetupMode = .systemVoice
    @State private var cloudConsent = false
    @State private var modelStatus: String?
    @State private var downloading = false
    @State private var modelDownloaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.title2.bold())

            Group {
                switch step {
                case 0: welcomeStep
                case 1: permissionStep
                case 2: voiceStep
                case 3: downloadStep
                default: doneStep
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer()

            HStack {
                if step > 0 && step < 4 {
                    Button(String(localized: "Назад")) { step -= 1 }
                }
                Spacer()
                if step < 4 {
                    Button(String(localized: "Пропустить")) { step = 4 }
                    Button(String(localized: "Далее")) {
                        // P04_04: leaving the preset chooser confirms it.
                        if step == 2 {
                            state.applyFirstRunPreset(FirstRunPreset(voiceMode: voiceMode))
                        }
                        step += 1
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled((step == 3 && downloading) || !canAdvanceVoiceStep)
                } else {
                    Button(String(localized: "Готово")) {
                        // `NSApp.keyWindow` is nil when the app is not
                        // frontmost (found in the P04_04 live pass).
                        dismissWindow(id: "onboarding")
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 560, height: 440)
    }

    private var canAdvanceVoiceStep: Bool {
        guard step == 2 else { return true }
        if voiceMode == .cloudDirect { return cloudConsent && state.hasGeminiKey }
        return true
    }

    private var title: String {
        switch step {
        case 0: return String(localized: "Добро пожаловать")
        case 1: return String(localized: "Разрешения")
        case 2: return String(localized: "How should the translation be voiced?")
        case 3: return String(localized: "Компоненты")
        default: return String(localized: "Готово")
        }
    }

    // MARK: - Steps

    private var welcomeStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey("S2STranslator переводит звук любого приложения на русский или украинский и озвучивает перевод — локально, без облачных сервисов."))
            Text(LocalizedStringKey("Что понадобится:"))
                .font(.headline)
            VStack(alignment: .leading, spacing: 4) {
                Label(String(localized: "Разрешение на запись системного звука"), systemImage: "lock.shield")
                Label(String(localized: "Модель распознавания речи (скачается автоматически)"), systemImage: "waveform")
                Label(String(localized: "Пакеты перевода Apple (по кнопке в настройках)"), systemImage: "globe")
            }
            .font(.callout)
        }
    }

    private var permissionStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey("Чтобы слышать звук приложений, нужно разрешение «Запись экрана и системного звука». Нажмите кнопку — откроются Системные настройки, включите переключатель для S2STranslator, затем нажмите «Проверить»."))
            Text(LocalizedStringKey("В macOS 26 есть два списка: «Screen & System Audio Recording» и ниже «System Audio Recording Only» — S2STranslator должен быть включён в обоих."))
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Button(String(localized: "Открыть настройки")) {
                    state.requestPermission()
                }
                Button(String(localized: "Проверить")) {
                    state.refreshPermission()
                }
                if state.permissionGranted {
                    Label(String(localized: "Разрешено"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Label(String(localized: "Не разрешено"), systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    /// P04_01/D28: the shared three-cards chooser. Choosing a card here
    /// writes nothing — the config is written only by the wizard's Apply.
    private var voiceStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            VoiceModeChooser(mode: $voiceMode, cloudConsent: $cloudConsent)
            HStack {
                Button(String(localized: "Configure now")) {
                    state.pendingWizardMode = voiceMode
                    state.wizardSession += 1
                    openWindow(id: "voice-wizard")
                    NSApp.activate(ignoringOtherApps: true)
                }
                if voiceMode == .cloudDirect && !state.hasGeminiKey {
                    Text(LocalizedStringKey("Cloud mode needs a Gemini API key — the wizard walks you through it."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// P04_04: the components step depends on the chosen preset.
    @ViewBuilder
    private var downloadStep: some View {
        switch FirstRunPreset(voiceMode: voiceMode) {
        case .fastStart: fastStartStep
        case .bestQuality: bestQualityStep
        case .cloud: cloudPresetStep
        }
    }

    /// Fast start (D21): TinyASR pack (~39 MB) + the Apple translation pack.
    private var fastStartStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(String(localized: "Speech recognition"))
                .font(.headline)
            HStack {
                Text("TinyASR")
                Spacer()
                if let progress = state.tinyasrDownloadProgress {
                    ProgressView(value: progress)
                        .frame(width: 120)
                    Text("\(Int(progress * 100))%")
                        .monospacedDigit()
                } else if state.tinyasrModelsPresent {
                    Label(String(localized: "TinyASR models are downloaded"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Button(String(localized: "Download (39 MB)")) {
                        Task { await state.downloadTinyASRModels() }
                    }
                }
            }
            Text(LocalizedStringKey("The translation pack for the chosen languages is downloaded in System Settings → Language & Region → Translation. If it is missing, the app will prompt you on the first run."))
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(state.packPairs, id: \.target) { pair in
                let key = "\(pair.source)>\(pair.target)"
                HStack {
                    Text("\(pair.source.uppercased()) → \(pair.target.uppercased())")
                    Spacer()
                    switch state.packStatuses[key] {
                    case "installed":
                        Label(String(localized: "Installed"), systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    case "supported":
                        if state.downloadingPack == key {
                            ProgressView().controlSize(.small)
                        } else {
                            Button(String(localized: "Download pack")) {
                                Task { await state.downloadPack(source: pair.source, target: pair.target) }
                            }
                        }
                    case "unsupported":
                        Label(String(localized: "Not supported"), systemImage: "xmark.circle")
                            .foregroundStyle(.red)
                    default:
                        ProgressView().controlSize(.small)
                    }
                }
            }
            Button(String(localized: "Translation settings…")) {
                state.openTranslationSettings()
            }
            .controlSize(.small)
        }
        .task { await state.refreshPackStatus() }
    }

    /// Best quality: WhisperKit model + a Piper voice for the target language.
    private var bestQualityStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(String(localized: "Speech recognition model"))
                .font(.headline)
            HStack {
                Text("WhisperKit " + state.config.engine.sttModel)
                Spacer()
                if downloading {
                    ProgressView().controlSize(.small)
                } else if modelDownloaded {
                    Label(String(localized: "Done"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Button(String(localized: "Download")) {
                        Task { await downloadModel() }
                    }
                }
            }
            if let modelStatus {
                Text(modelStatus).font(.caption).foregroundStyle(.secondary)
            }

            Text(String(localized: "Piper voice"))
                .font(.headline)
            ForEach(state.piperCatalogVoices(for: state.targetVoiceLanguage)) { voice in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(voice.id)
                        Text(voice.quality)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if state.isPiperVoiceInstalled(voice) {
                        Label(String(localized: "Downloaded"), systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    } else if let progress = state.voiceDownloadProgress[voice.id] {
                        ProgressView(value: progress)
                            .frame(width: 80)
                        Text("\(Int(progress * 100))%")
                            .font(.caption.monospacedDigit())
                            .frame(width: 36, alignment: .trailing)
                    } else {
                        Button(String(localized: "Download")) {
                            state.downloadPiperVoice(voice.id)
                        }
                        .controlSize(.small)
                    }
                }
            }
            Text(LocalizedStringKey("Voices are downloaded from huggingface.co/rhasspy/piper-voices."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// Cloud: the key lives in the wizard's cloud step (P04_01).
    private var cloudPresetStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey("Cloud mode needs a Gemini API key — the wizard walks you through it."))
                .font(.caption)
                .foregroundStyle(.secondary)
            Button(String(localized: "Configure now")) {
                state.pendingWizardMode = .cloudDirect
                state.wizardSession += 1
                openWindow(id: "voice-wizard")
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }

    private var doneStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(String(localized: "Всё готово — приложение работает в строке меню."), systemImage: "checkmark.seal")
                .font(.headline)
            Text(LocalizedStringKey("Выберите приложение-источник в попавере и нажмите «Запустить» (или пользуйтесь глобальным хоткеем ⌥⌘T для паузы)."))
        }
    }

    // MARK: - Model download

    private func downloadModel() async {
        downloading = true
        modelStatus = String(localized: "Загрузка модели…")
        do {
            let stt = WhisperKitSTT(model: state.config.engine.sttModel)
            try await stt.load()
            modelDownloaded = true
            modelStatus = nil
        } catch {
            modelStatus = error.localizedDescription
        }
        downloading = false
    }
}
