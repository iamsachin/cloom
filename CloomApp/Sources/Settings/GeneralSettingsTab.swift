import SwiftUI
import LaunchAtLogin

struct GeneralSettingsTab: View {
    @AppStorage(UserDefaultsKeys.notificationsEnabled) private var notificationsEnabled: Bool = true
    @AppStorage(UserDefaultsKeys.appearanceMode) private var appearanceMode: AppearanceMode = .system
    @AppStorage(UserDefaultsKeys.openLibraryAfterRecording) private var openLibraryAfterRecording: Bool = true
    @EnvironmentObject var permissionChecker: PermissionChecker
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Form {
            LaunchAtLogin.Toggle()

            Toggle("Show Notifications", isOn: $notificationsEnabled)

            Toggle("Open the Library When a Recording Stops", isOn: $openLibraryAfterRecording)

            Picker("Appearance", selection: $appearanceMode) {
                ForEach(AppearanceMode.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .onChange(of: appearanceMode) { _, mode in mode.apply() }

            Section("Permissions & Setup") {
                ForEach(PermissionKind.allCases) { kind in
                    HStack {
                        Image(systemName: permissionChecker.statuses[kind] == true
                              ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(permissionChecker.statuses[kind] == true ? .green : .red)

                        Text(kind.displayName)

                        if kind.isOptional {
                            Text("Optional")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(.quaternary, in: Capsule())
                        }

                        Spacer()

                        if permissionChecker.statuses[kind] != true {
                            Button("Grant") {
                                permissionChecker.requestPermission(kind)
                            }
                            .controlSize(.small)
                        }
                    }
                }

                Button("Re-open Welcome Setup...") {
                    NSApp.activate()
                    openWindow(id: "onboarding")
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            permissionChecker.checkAll()
        }
    }
}
