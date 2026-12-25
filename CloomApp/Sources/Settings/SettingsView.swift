import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem { Label("General", systemImage: "gear") }

            RecordingSettingsTab()
                .tabItem { Label("Recording", systemImage: "record.circle") }

            CameraSettingsTab()
                .tabItem { Label("Camera", systemImage: "camera.fill") }

            OnScreenSettingsTab()
                .tabItem { Label("On-screen", systemImage: "macwindow.on.rectangle") }

            CleanUpSettingsTab()
                .tabItem { Label("Clean-up", systemImage: "wand.and.sparkles") }

            AccountsSettingsTab()
                .tabItem { Label("Accounts", systemImage: "person.crop.circle") }

            ShortcutsSettingsTab()
                .tabItem { Label("Shortcuts", systemImage: "keyboard") }
        }
        .frame(width: 600, height: 480)
    }
}
