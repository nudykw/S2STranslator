import AppKit
import S2STCore
import SwiftUI

/// Popover content of the menu-bar icon.
struct MenuBarView: View {
    @ObservedObject var state: AppState
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow

    private func showSettings() {
        openSettings()
        NSApp.activate(ignoringOtherApps: true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(state.status.label)
                    .font(.headline)
                Spacer()
                if state.status == .starting || state.status == .running {
                    ProgressView().controlSize(.small)
                }
            }

            if !state.lastPhrase.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.lastPhrase)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    if !state.lastTranslation.isEmpty {
                        Text(state.lastTranslation)
                            .font(.body)
                            .lineLimit(3)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }

            Divider()

            HStack {
                Text(String(localized: "Источник"))
                Spacer()
                Picker("", selection: sourceAppBinding) {
                    Text(String(localized: "Все приложения")).tag("")
                    ForEach(state.availableApps, id: \.bundleID) { app in
                        Text(app.name).tag(app.bundleID)
                    }
                }
                .labelsHidden()
                .frame(width: 170)
            }

            HStack {
                Text(String(localized: "Язык"))
                Spacer()
                Text("\(state.sourceTitle) → \(state.targetTitle)")
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Громкость"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                slider(String(localized: "Общая"), value: $state.config.audio.mixer.master)
                slider(String(localized: "Перевод"), value: $state.config.audio.mixer.translation)
                slider(String(localized: "Оригинал"), value: $state.config.audio.mixer.source)
                if state.config.audio.mixer.source > 0 {
                    Label(
                        String(localized: "Оригинал уже звучит из приложения — повтор даст двойной звук"),
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)
                }
            }

            Button {
                state.pendingWizardMode = nil
                state.wizardSession += 1
                openWindow(id: "voice-wizard")
                NSApp.activate(ignoringOtherApps: true)
            } label: {
                Label(String(localized: "Voice setup wizard…"), systemImage: "waveform")
            }
            .controlSize(.small)

            Divider()

            HStack {
                Button(state.status == .running || state.status == .paused
                       ? String(localized: "Остановить")
                       : String(localized: "Запустить")) {
                    if state.status == .running || state.status == .paused {
                        state.stopPipeline()
                    } else {
                        state.startPipeline()
                    }
                }
                .keyboardShortcut(.defaultAction)

                Button(state.status == .paused
                       ? String(localized: "Продолжить")
                       : String(localized: "Пауза")) {
                    state.togglePause()
                }
                .disabled(state.status != .running && state.status != .paused)

                Spacer()

                Button {
                    showSettings()
                } label: {
                    Image(systemName: "gearshape")
                }
                .help(String(localized: "Настройки"))

                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Image(systemName: "power")
                }
                .help(String(localized: "Выйти"))
            }

            if let error = state.errorMessage {
                VStack(alignment: .leading, spacing: 4) {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(4)
                    Button(String(localized: "Открыть настройки")) {
                        showSettings()
                    }
                    .controlSize(.small)
                }
            }

            if let update = state.availableUpdate {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundStyle(.orange)
                    Button(String(localized: "Update available:") + " " + update.version) {
                        state.openReleasePage()
                    }
                    .controlSize(.small)
                    Spacer()
                }
            }

            if !state.permissionGranted {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(String(localized: "Нужно разрешение на запись системного звука"))
                        .font(.caption)
                    Spacer()
                    Button(String(localized: "Исправить")) {
                        state.requestPermission()
                    }
                    .controlSize(.small)
                }
            }
        }
        .padding(12)
        .frame(width: 320)
        .onAppear {
            state.refreshPermission()
            state.refreshApps()
            if state.needsOnboarding {
                openWindow(id: "onboarding")
            }
        }
    }

    private var statusColor: Color {
        switch state.status {
        case .running: return .green
        case .paused: return .orange
        case .failed: return .red
        default: return .gray
        }
    }

    private var sourceAppBinding: Binding<String> {
        Binding(
            get: { state.config.source.app ?? "" },
            set: { newValue in
                state.config.source.app = newValue.isEmpty ? nil : newValue
            }
        )
    }

    private func slider(_ title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title).font(.caption).frame(width: 70, alignment: .leading)
            Slider(value: value, in: 0...1)
            Text(String(format: "%.1f", value.wrappedValue))
                .font(.caption.monospacedDigit())
                .frame(width: 28)
        }
    }
}
