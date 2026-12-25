import AVFoundation
import SwiftUI

struct ReadyToolbarContentView: View {
    @ObservedObject var coordinator: RecordingCoordinator
    let micLevel: MicLevelMonitor

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(.green)
                .frame(width: 10, height: 10)
            Text("Ready")
                .foregroundStyle(.white)

            Divider().frame(height: 20)

            DeviceToggles(coordinator: coordinator)
            if coordinator.micEnabled {
                MicLevelBars(monitor: micLevel)
                Text(micName)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
                    .frame(maxWidth: 140)
                    .fixedSize()
            }

            Divider().frame(height: 20)

            DrawToggle(coordinator: coordinator)
            EffectsMenu(coordinator: coordinator, includesZoom: false)

            Divider().frame(height: 20)

            Button(action: coordinator.confirmRecording) {
                Label("Record", systemImage: "record.circle.fill")
                    .foregroundStyle(.white)
            }
            .buttonStyle(.glass(.regular.tint(.red)))
            .help("Start recording")
            .accessibilityLabel("Start recording")

            Button(action: coordinator.cancelReadyState) {
                Image(systemName: "xmark")
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Cancel")
            .accessibilityLabel("Cancel recording setup")
        }
        .fixedSize()
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .cloomGlassCapsule()
        .accessibilityValue("Ready to record")
    }

    private var micName: String {
        let id = RecordingSettings.fromDefaults().micDeviceID
        let device = id.flatMap(AVCaptureDevice.init(uniqueID:)) ?? AVCaptureDevice.default(for: .audio)
        return device?.localizedName ?? "No microphone"
    }
}
