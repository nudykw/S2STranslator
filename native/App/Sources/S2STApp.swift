import AppKit
import S2STCore
import SwiftUI

struct MenuBarLabel: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(systemName: state.status == .running ? "captions.bubble.fill" : "captions.bubble")
            .task {
                state.bootstrap()
                if state.needsOnboarding {
                    openWindow(id: "onboarding")
                }
            }
    }
}

@main
struct S2STApp: App {
    @StateObject private var state = AppState()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(state: state)
        } label: {
            MenuBarLabel(state: state)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(state: state)
        }

        Window(String(localized: "Добро пожаловать"), id: "onboarding") {
            OnboardingView(state: state)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)

        Window(String(localized: "Voice setup wizard"), id: "voice-wizard") {
            VoiceWizardView(state: state)
                .id(state.wizardSession)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}
