import AppKit
import S2STCore
import SwiftUI

/// First-run onboarding: welcome → permissions → downloads → ready.
struct OnboardingView: View {
    @ObservedObject var state: AppState
    @State private var step = 0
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
                case 2: downloadStep
                default: doneStep
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer()

            HStack {
                if step > 0 && step < 3 {
                    Button(String(localized: "Назад")) { step -= 1 }
                }
                Spacer()
                if step < 3 {
                    Button(String(localized: "Пропустить")) { step = 3 }
                    Button(String(localized: "Далее")) { step += 1 }
                        .keyboardShortcut(.defaultAction)
                        .disabled(step == 2 && downloading)
                } else {
                    Button(String(localized: "Готово")) {
                        NSApp.keyWindow?.close()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 520, height: 360)
    }

    private var title: String {
        switch step {
        case 0: return String(localized: "Добро пожаловать")
        case 1: return String(localized: "Разрешения")
        case 2: return String(localized: "Компоненты")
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

    private var downloadStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(String(localized: "Модель распознавания речи"))
                .font(.headline)
            HStack {
                Text(state.config.engine.sttModel)
                Spacer()
                if downloading {
                    ProgressView().controlSize(.small)
                } else if modelDownloaded {
                    Label(String(localized: "Готово"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Button(String(localized: "Скачать")) {
                        Task { await downloadModel() }
                    }
                }
            }
            if let modelStatus {
                Text(modelStatus).font(.caption).foregroundStyle(.secondary)
            }
            Text(LocalizedStringKey("Пакет перевода для выбранных языков скачивается в Системных настройках → Язык и регион → Перевод. Если пакет отсутствует, приложение подскажет при первом запуске."))
                .font(.caption)
                .foregroundStyle(.secondary)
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
