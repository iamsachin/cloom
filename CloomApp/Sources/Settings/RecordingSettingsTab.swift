import SwiftUI
import AVFoundation
import AppKit

struct RecordingSettingsTab: View {
    @AppStorage(UserDefaultsKeys.recordingFPS) private var fps: Int = 30
    @AppStorage(UserDefaultsKeys.recordingQuality) private var qualityRaw: String = VideoQuality.medium.rawValue
    @AppStorage(UserDefaultsKeys.recordingMicDeviceID) private var micDeviceID: String = ""
    @AppStorage(UserDefaultsKeys.micSensitivity) private var micSensitivity: Int = 100
    @AppStorage(UserDefaultsKeys.systemAudioEnabled) private var systemAudioEnabled: Bool = true
    @AppStorage(UserDefaultsKeys.countdownDuration) private var countdownDuration: Int = 3
    @AppStorage(UserDefaultsKeys.defaultSaveLocation) private var defaultSaveLocation: String = ""

    @State private var microphones: [AVCaptureDevice] = []
    @StateObject private var micMonitor = MicLevelMonitor()

    private var quality: Binding<VideoQuality> {
        Binding(
            get: { VideoQuality(rawValue: qualityRaw) ?? .medium },
            set: { qualityRaw = $0.rawValue }
        )
    }

    var body: some View {
        Form {
            Section("Video") {
                Picker("Frame Rate", selection: $fps) {
                    Text("30 FPS").tag(30)
                    Text("60 FPS").tag(60)
                }
                .pickerStyle(.segmented)

                Picker("Quality", selection: quality) {
                    ForEach(VideoQuality.allCases) { q in
                        Text(q.label).tag(q)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Audio and Microphone") {
                Toggle("Capture System Audio", isOn: $systemAudioEnabled)
                    .help("Include system audio (app sounds, music) in recordings")

                Picker("Microphone", selection: $micDeviceID) {
                    Text("System Default").tag("")
                    ForEach(microphones, id: \.uniqueID) { device in
                        Text(device.localizedName).tag(device.uniqueID)
                    }
                }

                HStack {
                    Text("Sensitivity")
                    Slider(value: Binding(
                        get: { Double(micSensitivity) },
                        set: { micSensitivity = Int($0) }
                    ), in: 0...200, step: 1)
                    Text("\(micSensitivity)%")
                        .monospacedDigit()
                        .frame(width: 45, alignment: .trailing)
                        .foregroundStyle(micSensitivity != 100 ? Color.accentColor : .secondary)
                        .onTapGesture { micSensitivity = 100 }
                }
                .help("Microphone input gain — 100% is full volume, lower values attenuate")
                .onChange(of: micSensitivity) {
                    micMonitor.updateSensitivity(micSensitivity)
                }

                MicLevelMeterView(level: micMonitor.level)
            }

            Section("Countdown") {
                Picker("Duration", selection: $countdownDuration) {
                    Text("No Countdown").tag(0)
                    Text("1 second").tag(1)
                    Text("3 seconds").tag(3)
                    Text("5 seconds").tag(5)
                    Text("10 seconds").tag(10)
                }
            }

            Section("Save Location") {
                HStack {
                    Text(defaultSaveLocation.isEmpty ? "Desktop (default)" : abbreviatePath(defaultSaveLocation))
                        .foregroundStyle(defaultSaveLocation.isEmpty ? .secondary : .primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("Choose...") {
                        let panel = NSOpenPanel()
                        panel.canChooseFiles = false
                        panel.canChooseDirectories = true
                        panel.canCreateDirectories = true
                        panel.prompt = "Select"
                        if panel.runModal() == .OK, let url = panel.url {
                            defaultSaveLocation = url.path
                        }
                    }
                    if !defaultSaveLocation.isEmpty {
                        Button("Reset") { defaultSaveLocation = "" }
                            .controlSize(.small)
                    }
                }
                .help("Where recordings are saved — defaults to Desktop")
            }

        }
        .formStyle(.grouped)
        .onAppear {
            refreshDevices()
            micMonitor.start(deviceID: micDeviceID.isEmpty ? nil : micDeviceID, sensitivity: micSensitivity)
        }
        .onDisappear {
            micMonitor.stop()
        }
        .onChange(of: micDeviceID) {
            micMonitor.start(deviceID: micDeviceID.isEmpty ? nil : micDeviceID, sensitivity: micSensitivity)
        }
    }

    private func abbreviatePath(_ path: String) -> String {
        if let home = FileManager.default.homeDirectoryForCurrentUser.path as String? {
            return path.replacingOccurrences(of: home, with: "~")
        }
        return path
    }

    private func refreshDevices() {
        let micDiscovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone, .external],
            mediaType: .audio,
            position: .unspecified
        )
        microphones = micDiscovery.devices
    }
}

// MARK: - Level Meter

private struct MicLevelMeterView: View {
    let level: Float

    var body: some View {
        HStack(spacing: 6) {
            Text("Level")
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.secondary.opacity(0.2))

                    RoundedRectangle(cornerRadius: 3)
                        .fill(barColor)
                        .frame(width: max(0, geo.size.width * CGFloat(level)))
                        .animation(.easeOut(duration: 0.08), value: level)
                }
            }
            .frame(height: 8)
        }
    }

    private var barColor: Color {
        if level > 0.9 { return .red }
        if level > 0.6 { return .yellow }
        return .green
    }
}
