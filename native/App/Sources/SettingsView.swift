import AppKit
import S2STCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow

    private let uiLanguages = ["en", "uk", "ru", "de", "fr", "es", "pt", "zh-Hans", "ja"]

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label(String(localized: "Основные"), systemImage: "gearshape") }
            languagesTab
                .tabItem { Label(String(localized: "Языки"), systemImage: "globe") }
            audioTab
                .tabItem { Label(String(localized: "Звук"), systemImage: "speaker.wave.2") }
            aboutTab
                .tabItem { Label(String(localized: "О программе"), systemImage: "info.circle") }
        }
        .frame(width: 520, height: 380)
        .task { await state.refreshLanguages() }
    }

    // MARK: - General

    private var generalTab: some View {
        Form {
            Section(String(localized: "Интерфейс")) {
                Picker(String(localized: "Язык интерфейса"), selection: uiLanguageBinding) {
                    Text(String(localized: "Системный")).tag(overrideValue(for: nil))
                    ForEach(uiLanguages, id: \.self) { code in
                        Text(Locale(identifier: code).localizedString(forLanguageCode: code) ?? code)
                            .tag(overrideValue(for: code))
                    }
                }
            }
            Section(String(localized: "Запуск")) {
                Toggle(
                    String(localized: "Запускать при входе в систему"),
                    isOn: Binding(
                        get: { state.launchAtLogin },
                        set: { state.setLaunchAtLogin($0) }
                    )
                )
            }
            Section(String(localized: "Режим перевода")) {
                HStack {
                    Text(String(localized: "Now:") + " " + VoiceModeChooser.title(VoiceSetupMode.current(for: state.config)))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(String(localized: "Voice setup wizard…")) {
                        state.pendingWizardMode = nil
                        state.wizardSession += 1
                        openWindow(id: "voice-wizard")
                        NSApp.activate(ignoringOtherApps: true)
                    }
                }
                Picker(String(localized: "Режим"), selection: $state.config.engine.mode) {
                    Text(String(localized: "Каскад (локально)")).tag("cascade")
                    Text(String(localized: "Прямой голос в голос (облако)")).tag("direct")
                }
                Text(LocalizedStringKey("Каскад: распознавание → перевод → озвучка локально. Прямой режим: Gemini Live Translate переводит речь в речь напрямую; аудио уходит в облако Google."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if state.config.engine.mode == "direct" {
                Section(String(localized: "Gemini Live Translate")) {
                    Text(LocalizedStringKey("Прямой перевод голоса в голос через Gemini Live Translate. Аудио отправляется в облако Google. Бесплатный тариф доступен в Google AI Studio — карта не нужна."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button(String(localized: "Получить API-ключ…")) {
                        state.openGeminiApiKeyPage()
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(String(localized: "API-ключ"))
                        TextField(String(localized: "Вставьте API-ключ сюда"), text: $state.geminiKeyField)
                            .textFieldStyle(.roundedBorder)
                            .frame(minWidth: 260)
                        HStack {
                            Button(String(localized: "Вставить из буфера")) {
                                state.pasteGeminiKeyFromClipboard()
                            }
                            Button(String(localized: "Сохранить")) {
                                state.saveGeminiKey()
                            }
                            .disabled(state.geminiKeyField.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                    HStack {
                        Text(state.hasGeminiKey
                             ? String(localized: "Ключ сохранён в Keychain")
                             : String(localized: "Ключ не сохранён"))
                        Spacer()
                        if state.validatingGeminiKey {
                            ProgressView().controlSize(.small)
                        } else {
                            Button(String(localized: "Проверить ключ")) {
                                Task { await state.validateGeminiKey() }
                            }
                            .disabled(!state.hasGeminiKey)
                        }
                        if let validated = state.geminiKeyValidated {
                            Text(validated
                                 ? String(localized: "Ключ рабочий")
                                 : String(localized: "Ключ не прошёл проверку"))
                                .foregroundStyle(validated ? .green : .red)
                        }
                    }
                    if state.hasGeminiKey {
                        Button(String(localized: "Удалить ключ"), role: .destructive) {
                            state.deleteGeminiKey()
                        }
                    }
                }
            }
            Section(String(localized: "Распознавание речи")) {
                Picker(String(localized: "Движок"), selection: $state.config.engine.stt) {
                    Text("WhisperKit (CoreML)").tag("whisperkit")
                    Text("TinyASR (33 МБ)").tag("tinyasr")
                }
                if state.config.engine.stt.lowercased() == TinyASRSTT.engineName {
                    HStack {
                        Text(state.tinyasrModelsPresent
                             ? String(localized: "Модели TinyASR загружены")
                             : String(localized: "Модели TinyASR не загружены"))
                        Spacer()
                        if let progress = state.tinyasrDownloadProgress {
                            ProgressView(value: progress)
                                .frame(width: 120)
                            Text("\(Int(progress * 100))%")
                                .monospacedDigit()
                        } else {
                            Button(String(localized: "Скачать (39 МБ)")) {
                                Task { await state.downloadTinyASRModels() }
                            }
                            .disabled(state.tinyasrModelsPresent)
                        }
                    }
                    Text(LocalizedStringKey("TinyASR — 33 МБ на пакет en-ru-uk, ~40× realtime. Язык (en/ru/uk) определяется автоматически (tinylid). Лицензия GPL-3.0."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Picker(String(localized: "Модель"), selection: $state.config.engine.sttModel) {
                        ForEach(state.sttModels, id: \.self) { model in
                            Text(model).tag(model)
                        }
                    }
                    Text(LocalizedStringKey("Модель скачается при первом запуске. Для English → ru достаточно small."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Section(String(localized: "Движок озвучки")) {
                Picker(String(localized: "Движок"), selection: $state.config.engine.tts) {
                    Text(String(localized: "Системный (AVSpeech)")).tag("avspeech")
                    Text(String(localized: "Piper (как в MVP)")).tag("piper")
                }
                Text(LocalizedStringKey("Piper — нейросетевые голоса как в Python-MVP (лучше звучат); если голоса для языка нет — используется системный."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(String(localized: "Синтез речи")) {
                Toggle(String(localized: "Подбирать скорость под длительность фразы"), isOn: $state.config.engine.ttsAutoSpeed)
                HStack {
                    Text(String(localized: "Ручная скорость"))
                    Slider(value: $state.config.engine.ttsLengthScale, in: 0.5...2.0)
                    Text(String(format: "%.2f", state.config.engine.ttsLengthScale))
                        .monospacedDigit()
                }
                .disabled(state.config.engine.ttsAutoSpeed)
                HStack {
                    Text(String(localized: "Окно фразы, с"))
                    Slider(value: $state.config.engine.chunkSeconds, in: 1...5, step: 0.5)
                    Text(String(format: "%.1f", state.config.engine.chunkSeconds))
                        .monospacedDigit()
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Languages

    private var languagesTab: some View {
        Form {
            Section(String(localized: "Языки")) {
                Text(LocalizedStringKey("Языки отдельно добавлять не нужно. Распознавание речи — одна мультиязычная модель (скачается сама при первом запуске), для перевода скачивается пакет выбранной пары, голос берётся из системных (лучший — автоматически)."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker(String(localized: "Язык оригинала"), selection: $state.config.source.language) {
                    Text(String(localized: "Авто")).tag("auto")
                    ForEach(["en", "de", "fr", "es", "it", "pl", "pt", "ru", "uk"], id: \.self) { code in
                        Text(code.uppercased()).tag(code)
                    }
                }
                Picker(String(localized: "Язык перевода"), selection: $state.config.target.language) {
                    Text(String(localized: "Авто")).tag("auto")
                    ForEach(state.targetLanguages, id: \.self) { code in
                        Text(code.uppercased()).tag(code)
                    }
                }
                .onChange(of: state.config.target.language) { _, _ in
                    state.fixTargetVoice()
                    Task { await state.refreshPackStatus() }
                }
                Text(LocalizedStringKey("«Авто» для источника — определит язык сам (после двух фраз ≥1.5 с). «Авто» для перевода — язык системы, если его пакет уже скачан; иначе ru, иначе uk."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(String(localized: "Распознавание речи")) {
                HStack {
                    Text("Whisper \(state.config.engine.sttModel)")
                    Spacer()
                    Label(String(localized: "Скачивается автоматически"), systemImage: "arrow.down.circle")
                        .foregroundStyle(.secondary)
                }
                Text(LocalizedStringKey("Одна модель понимает ~99 языков (en, de, fr, es, ru, uk и др.) и сама определяет язык — отдельные языки качать не нужно. Другая модель — в «Основные»."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(String(localized: "Пакеты перевода Apple")) {
                if state.packPairs.isEmpty {
                    Text(String(localized: "Выберите язык перевода (не «Авто»), чтобы проверить пакет."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                ForEach(state.packPairs, id: \.target) { pair in
                    let key = "\(pair.source)>\(pair.target)"
                    HStack {
                        Text("\(pair.source.uppercased()) → \(pair.target.uppercased())")
                        Spacer()
                        switch state.packStatuses[key] {
                        case "installed":
                            Label(String(localized: "Установлен"), systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        case "supported":
                            if state.downloadingPack == key {
                                ProgressView().controlSize(.small)
                            } else {
                                Button(String(localized: "Скачать пакет")) {
                                    Task { await state.downloadPack(source: pair.source, target: pair.target) }
                                }
                            }
                        case "unsupported":
                            Label(String(localized: "Не поддерживается"), systemImage: "xmark.circle")
                                .foregroundStyle(.red)
                        default:
                            ProgressView().controlSize(.small)
                        }
                    }
                }
                Text(LocalizedStringKey("Пакет ставится один раз по кнопке «Скачать пакет» (система покажет своё окно). Автоматически не скачивается — этого не позволяет macOS."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button(String(localized: "Настроить перевод в системе…")) {
                    state.openTranslationSettings()
                }
            }
            if state.config.engine.tts == "piper" {
                Section(String(localized: "Голос Piper")) {
                    let ids = state.piperVoiceIDs(for: state.targetVoiceLanguage)
                    Picker(String(localized: "Голос"), selection: piperVoiceBinding) {
                        ForEach(ids, id: \.self) { id in
                            Text(id).tag(id)
                        }
                    }
                    Button {
                        state.previewSelectedVoice()
                    } label: {
                        Label(String(localized: "Прослушать голос"), systemImage: "play.circle")
                    }
                    .disabled(ids.isEmpty || state.previewing)
                    if ids.isEmpty {
                        Text(LocalizedStringKey("Голосов Piper для этого языка нет. Положите файлы <голос>.onnx и <голос>.onnx.json в папку голосов."))
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Text(AppPaths.voicesDir.path + " " + String(localized: "— папка голосов Piper (можно открыть в Finder)."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    Button(String(localized: "Показать папку голосов")) {
                        NSWorkspace.shared.open(AppPaths.voicesDir)
                    }
                    Divider()
                    Text(String(localized: "Доступные голоса Piper") + " (\(state.voiceCatalogVoices.count))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Picker(String(localized: "Язык голосов"), selection: $state.voiceCatalogFilter) {
                        Text(String(localized: "Как язык перевода") + " (\(state.targetVoiceLanguage.uppercased()))")
                            .tag(AppState.VoiceCatalogFilter.target)
                        ForEach(state.voiceCatalogLanguageCodes, id: \.self) { code in
                            Text("\(code.uppercased()) (\(PiperVoiceCatalog.voices(for: code).count))")
                                .tag(AppState.VoiceCatalogFilter.language(code))
                        }
                        Text(String(localized: "Все языки") + " (\(PiperVoiceCatalog.all.count))")
                            .tag(AppState.VoiceCatalogFilter.all)
                    }
                    ForEach(state.voiceCatalogVoices) { voice in
                        piperCatalogRow(voice)
                    }
                    Text(LocalizedStringKey("Голоса скачиваются с huggingface.co/rhasspy/piper-voices."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Section(String(localized: "Голос озвучки (системный)")) {
                    Picker(String(localized: "Голос"), selection: voiceBinding) {
                        Text(String(localized: "Лучший автоматически")).tag("")
                        ForEach(state.voicesForTarget) { voice in
                            Text("\(voice.name) (\(voice.quality.label))").tag(voice.id)
                        }
                    }
                    Button {
                        state.previewSelectedVoice()
                    } label: {
                        Label(String(localized: "Прослушать голос"), systemImage: "play.circle")
                    }
                    .disabled(state.previewing)
                    if let voice = SystemVoices.bestVoice(for: state.targetVoiceLanguage) {
                        Text(String(localized: "Сейчас доступен:") + " \(voice.name) (\(voice.quality.label))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Button(String(localized: "Настроить голоса в системе…")) {
                            state.openSpokenContentSettings()
                        }
                        Button(String(localized: "Обновить список")) {
                            state.refreshVoices()
                        }
                    }
                    Text(LocalizedStringKey("Базовый голос уже в системе. Улучшенные (Enhanced/Premium) докачиваются: Устная речь → Системный голос → Управление голосами, затем «Обновить список»."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .background(TranslationHostView(model: state.translationHost))
        .task { await state.refreshPackStatus() }
    }

    /// One catalog voice: installed → checkmark, downloading → progress,
    /// otherwise a Download button.
    @ViewBuilder
    private func piperCatalogRow(_ voice: PiperVoiceCatalog.Voice) -> some View {
        let installed = state.isPiperVoiceInstalled(voice)
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(voice.id)
                Text(voice.quality)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if installed {
                Label(String(localized: "Скачано"), systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
            } else if let progress = state.voiceDownloadProgress[voice.id] {
                ProgressView(value: progress)
                    .frame(width: 80)
                Text("\(Int(progress * 100))%")
                    .font(.caption.monospacedDigit())
                    .frame(width: 36, alignment: .trailing)
            } else {
                Button(String(localized: "Скачать")) {
                    state.downloadPiperVoice(voice.id)
                }
                .controlSize(.small)
            }
        }
    }

    private var piperVoiceBinding: Binding<String> {
        Binding(
            get: {
                let ids = state.piperVoiceIDs(for: state.targetVoiceLanguage)
                let current = state.config.target.voice
                return ids.contains(current) ? current : (ids.first ?? "")
            },
            set: { state.config.target.voice = $0 }
        )
    }

    private var voiceBinding: Binding<String> {
        Binding(
            get: {
                let id = state.config.target.voice
                return state.voicesForTarget.contains(where: { $0.id == id }) ? id : ""
            },
            set: { state.config.target.voice = $0 }
        )
    }

    // MARK: - Audio

    private var audioTab: some View {
        Form {
            Section(String(localized: "Захват")) {
                Text(String(localized: "Звук приложения или всей системы через Core Audio Taps (без драйверов)."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(String(localized: "Вывод")) {
                TextField(String(localized: "Устройство вывода"), text: $state.config.audio.outputDevice)
                Text(LocalizedStringKey("default — системное устройство. Укажите имя явно, чтобы перевод не попал в захват."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(String(localized: "Микшер")) {
                HStack {
                    Text(String(localized: "Общая"))
                    Slider(value: $state.config.audio.mixer.master, in: 0...1)
                    Text(String(format: "%.2f", state.config.audio.mixer.master)).monospacedDigit()
                }
                HStack {
                    Text(String(localized: "Перевод"))
                    Slider(value: $state.config.audio.mixer.translation, in: 0...1)
                    Text(String(format: "%.2f", state.config.audio.mixer.translation)).monospacedDigit()
                }
                HStack {
                    Text(String(localized: "Оригинал"))
                    Slider(value: $state.config.audio.mixer.source, in: 0...1)
                    Text(String(format: "%.2f", state.config.audio.mixer.source)).monospacedDigit()
                }
                if state.config.audio.mixer.source > 0 {
                    Label(
                        String(localized: "Оригинал уже звучит из приложения — повтор даст двойной звук"),
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - About / config

    private var aboutTab: some View {
        Form {
            Section(String(localized: "Updates")) {
                HStack {
                    Text(String(localized: "Version") + " " + state.appVersion)
                    Spacer()
                    if state.checkingForUpdates {
                        ProgressView().controlSize(.small)
                    } else {
                        Button(String(localized: "Check for updates")) {
                            Task { await state.checkForUpdates() }
                        }
                    }
                }
                if let update = state.availableUpdate {
                    HStack {
                        Text(String(localized: "Update available:") + " " + update.version)
                            .foregroundStyle(.orange)
                        Spacer()
                        Button(String(localized: "Open release page")) {
                            state.openReleasePage()
                        }
                    }
                } else if state.updateCheckFailed && state.updateCheckFinished {
                    Text(LocalizedStringKey("Could not check for updates"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if state.updateCheckFinished {
                    Text(LocalizedStringKey("You have the latest version"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Section(String(localized: "Разрешения")) {
                HStack {
                    Text(String(localized: "Запись экрана и системного звука"))
                    Spacer()
                    Text(state.permissionGranted
                         ? String(localized: "Разрешено")
                         : String(localized: "Не разрешено"))
                        .foregroundStyle(state.permissionGranted ? .green : .orange)
                }
                Text(LocalizedStringKey("В macOS 26 включите S2STranslator в обоих списках: «Screen & System Audio Recording» и ниже «System Audio Recording Only». После включения достаточно вернуться в приложение — оно перепроверит доступ само."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    Button(String(localized: "Открыть настройки")) {
                        state.requestPermission()
                    }
                    Button(String(localized: "Проверить")) {
                        state.refreshPermission()
                    }
                }
            }
            Section(String(localized: "Конфигурация")) {
                Button(String(localized: "Показать в Finder")) {
                    state.revealConfigInFinder()
                }
                Text(AppPaths.configURL.path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Helpers

    private func overrideValue(for code: String?) -> String {
        code ?? ""
    }

    private var uiLanguageBinding: Binding<String> {
        Binding(
            get: {
                let languages = UserDefaults.standard.stringArray(forKey: "AppleLanguages") ?? []
                let current = languages.first ?? ""
                return uiLanguages.contains(current) ? current : ""
            },
            set: { value in
                if value.isEmpty {
                    UserDefaults.standard.removeObject(forKey: "AppleLanguages")
                } else {
                    UserDefaults.standard.set([value], forKey: "AppleLanguages")
                }
                UserDefaults.standard.synchronize()
            }
        )
    }
}
