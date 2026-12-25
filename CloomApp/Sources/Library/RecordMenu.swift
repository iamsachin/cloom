import SwiftUI

/// The three ways to start a recording, for menus and for the empty library.
struct RecordMenuItems: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var permissionChecker: PermissionChecker
    @Environment(\.openWindow) private var openWindow
    @AppStorage("showPostOnboardingHint") private var showPostOnboardingHint = false

    var body: some View {
        if permissionChecker.requiredGranted {
            Group {
                fullScreen
                Button("Window or Display…") { start(appState.startRecordingWithPicker) }
                Button("Region…") {
                    start {
                        appState.cancelContentSelection()
                        appState.startRegionSelection()
                    }
                }
            }
            .disabled(!appState.recordingState.isIdle)
        } else {
            Button("Allow Screen Recording…") {
                NSApp.activate()
                openWindow(id: "onboarding")
            }
        }
    }

    @ViewBuilder
    private var fullScreen: some View {
        let screens = NSScreen.screens
        if screens.count > 1 {
            Menu("Full Screen") {
                ForEach(screens, id: \.displayID) { screen in
                    Button(screen.displayLabel) {
                        start { appState.startRecording(displayID: screen.displayID) }
                    }
                }
            }
        } else {
            Button("Full Screen") { start(appState.startRecording) }
        }
    }

    private func start(_ action: () -> Void) {
        showPostOnboardingHint = false
        action()
    }
}

/// The library's Record button.
struct RecordMenu: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Menu {
            RecordMenuItems()
        } label: {
            Label("Record", systemImage: "record.circle").labelStyle(.titleAndIcon)
        }
        .disabled(!appState.recordingState.isIdle)
        .help(appState.recordingState.isIdle ? "Start a recording" : "A recording is in progress")
    }
}
