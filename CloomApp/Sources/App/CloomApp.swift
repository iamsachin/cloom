import SwiftUI
import SwiftData
import UserNotifications
import GoogleSignIn

@main
struct CloomApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var appState = AppState()
    @StateObject private var permissionChecker = PermissionChecker()
    @StateObject private var sparkleUpdater = SparkleUpdater()
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding: Bool = false

    var body: some Scene {
        MenuBarExtra("Cloom", image: "MenuBarIcon") {
            MenuBarView(sparkleUpdater: sparkleUpdater)
                .environmentObject(appState)
                .environmentObject(permissionChecker)
        }
        .menuBarExtraStyle(.menu)

        Window("Welcome to Cloom", id: "onboarding") {
            OnboardingView(permissionChecker: permissionChecker)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        .defaultLaunchBehavior(hasCompletedOnboarding && permissionChecker.requiredGranted ? .automatic : .presented)

        Window("Cloom Library", id: LibraryWindow.id) {
            MainWindowView()
                .environmentObject(appState)
                .environmentObject(permissionChecker)
                .modelContainer(appState.modelContainer)
                .onOpenURL { url in
                    GIDSignIn.sharedInstance.handle(url)
                }
        }
        .defaultSize(width: 1100, height: 700)

        Window("About Cloom", id: "about") {
            AboutView().environmentObject(sparkleUpdater)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        .defaultLaunchBehavior(.suppressed)
        .commands {
            CommandGroup(replacing: .appInfo) { OpenAboutButton() }
        }

        Window("Cloom Features", id: "features") {
            FeaturesView()
        }
        .defaultSize(
            width: (NSScreen.main?.visibleFrame.width ?? 1200) * 0.8,
            height: (NSScreen.main?.visibleFrame.height ?? 800) * 0.8
        )
        .defaultPosition(.center)

        Settings {
            SettingsView()
                .environmentObject(permissionChecker)
                .environmentObject(sparkleUpdater)
        }
    }
}

struct MenuBarView: View {
    @ObservedObject var sparkleUpdater: SparkleUpdater
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var permissionChecker: PermissionChecker
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @AppStorage("showPostOnboardingHint") private var showPostOnboardingHint: Bool = false

    var body: some View {
        if !permissionChecker.requiredGranted {
            Button("Complete Setup...") {
                NSApp.activate()
                openWindow(id: "onboarding")
            }

            Divider()
        }

        Button("Open Library") {
            NSApp.activate()
            openWindow(id: LibraryWindow.id)
        }
        .keyboardShortcut("l", modifiers: [.command])

        Divider()

        if appState.recordingState.isIdle && permissionChecker.requiredGranted {
            if showPostOnboardingHint {
                Text("You're all set! Start your first recording below.")
                    .font(.caption)
            }

            Menu("Start Recording") {
                RecordMenuItems()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])

        } else if appState.recordingState.isIdle && !permissionChecker.requiredGranted {
            Text("Screen Recording permission is needed to record")

        } else if appState.recordingState.isCountingDown {
            Text(menuStatusText)
            Button("Cancel Countdown") {
                appState.cancelCountdown()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])

        } else if appState.recordingState.isReady {
            Button("Start Recording") {
                appState.confirmRecording()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])

            Button("Cancel Setup") {
                appState.cancelReadyState()
            }

        } else if appState.recordingState.isRecording || appState.recordingState.isPaused {
            Button("Stop Recording") {
                appState.stopRecording()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])

            if appState.recordingState.isRecording {
                Button("Pause Recording") {
                    appState.pauseRecording()
                }
            } else {
                Button("Resume Recording") {
                    appState.resumeRecording()
                }
            }

            Divider()

            Button("Discard Recording") {
                appState.discardRecording()
            }
        } else {
            Text(menuStatusText)
                .font(.caption)
        }

        Divider()

        Button("Features") {
            NSApp.activate()
            openWindow(id: "features")
        }

        OpenAboutButton()

        Button("Check for Updates...") {
            sparkleUpdater.checkForUpdates()
        }
        .disabled(!sparkleUpdater.canCheckForUpdates)

        Button("Settings...") {
            NSApp.activate()
            openSettings()
        }
        .keyboardShortcut(",", modifiers: [.command])

        Button("Quit Cloom") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private var menuStatusText: String {
        switch appState.recordingState {
        case .ready: "Ready to record..."
        case .countdown(let n): "Starting in \(n)..."
        case .stopping: "Stopping..."
        case .selectingContent: "Selecting content..."
        case .paused: "Paused"
        default: ""
        }
    }
}

// MARK: - Full Screen Display Menu

private struct OpenAboutButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("About Cloom") {
            NSApp.activate()
            openWindow(id: "about")
        }
    }
}

// MARK: - App Delegate (Notifications)

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Apply saved appearance mode
        let mode = UserDefaults.standard.string(forKey: UserDefaultsKeys.appearanceMode) ?? "system"
        switch mode {
        case "light":
            NSApp.appearance = NSAppearance(named: .aqua)
        case "dark":
            NSApp.appearance = NSAppearance(named: .darkAqua)
        default:
            break
        }

        // Google session restored lazily — see GoogleAuthService.restoreSessionIfNeeded()

        let center = UNUserNotificationCenter.current()
        center.delegate = self

        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }

        // Register "Open Library" action for recording-complete notifications
        let openAction = UNNotificationAction(identifier: "OPEN_LIBRARY", title: "Open Library")
        let category = UNNotificationCategory(
            identifier: "RECORDING_COMPLETE",
            actions: [openAction],
            intentIdentifiers: []
        )
        center.setNotificationCategories([category])
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let coordinator = RecordingCoordinator.current,
              coordinator.state.isActiveOrPaused || coordinator.state == .stopping else { return .terminateNow }
        if coordinator.state.isActiveOrPaused, !RecordingCoordinator.confirmQuit() { return .terminateCancel }
        Task {
            await coordinator.finishBeforeQuit()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        await MainActor.run {
            LibraryWindow.show()
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
