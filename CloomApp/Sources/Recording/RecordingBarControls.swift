import SwiftUI

/// Mic, system audio and camera switches, shared by the ready and recording bars.
struct DeviceToggles: View {
    @ObservedObject var coordinator: RecordingCoordinator

    var body: some View {
        ToolbarToggleButton(
            icon: "mic.fill", offIcon: "mic.slash.fill", isActive: coordinator.micEnabled,
            help: coordinator.micEnabled ? "Mute microphone" : "Unmute microphone",
            action: coordinator.toggleMic
        )
        ToolbarToggleButton(
            icon: "speaker.wave.2.fill", offIcon: "speaker.slash.fill", isActive: coordinator.systemAudioEnabled,
            help: coordinator.systemAudioEnabled ? "Mute system audio" : "Unmute system audio",
            action: coordinator.toggleSystemAudio
        )
        ToolbarToggleButton(
            icon: "video.fill", offIcon: "video.slash.fill", isActive: coordinator.cameraEnabled,
            help: coordinator.cameraEnabled ? "Turn off camera" : "Turn on camera",
            action: coordinator.toggleCamera
        )
    }
}

struct DrawToggle: View {
    @ObservedObject var coordinator: RecordingCoordinator

    var body: some View {
        ToolbarToggleButton(
            icon: "pencil.tip.crop.circle", isActive: coordinator.annotationsEnabled, style: .filled,
            help: coordinator.annotationsEnabled ? "Stop drawing" : "Draw on screen",
            action: coordinator.toggleAnnotations
        )
    }
}

/// On-screen effects in one menu, with a count of those that are on.
struct EffectsMenu: View {
    @ObservedObject var coordinator: RecordingCoordinator
    var includesZoom = true

    var body: some View {
        Menu {
            toggle("Click Emphasis", "cursorarrow.click.2", coordinator.clickEmphasisEnabled, coordinator.toggleClickEmphasis)
            toggle("Cursor Spotlight", "light.max", coordinator.cursorSpotlightEnabled, coordinator.toggleCursorSpotlight)
            if includesZoom {
                toggle("Zoom on Click", "plus.magnifyingglass", coordinator.zoomEnabled, coordinator.toggleZoom)
            }
            toggle("Keystrokes", "keyboard", coordinator.keystrokeEnabled, coordinator.toggleKeystroke)
            toggle("Teleprompter", "doc.text", coordinator.teleprompterEnabled, coordinator.toggleTeleprompter)
        } label: {
            Text(activeCount > 0 ? "Effects · \(activeCount)" : "Effects")
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(activeCount > 0 ? Color.accentColor : .white.opacity(0.15), in: .rect(cornerRadius: 6))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Effects")
        .accessibilityLabel("Effects, \(activeCount) on")
    }

    private var activeCount: Int {
        [coordinator.clickEmphasisEnabled, coordinator.cursorSpotlightEnabled, coordinator.zoomEnabled,
         coordinator.keystrokeEnabled, coordinator.teleprompterEnabled].count { $0 }
    }

    private func toggle(_ title: String, _ icon: String, _ isOn: Bool, _ action: @escaping () -> Void) -> some View {
        Toggle(isOn: Binding(get: { isOn }, set: { _ in action() })) {
            Label(title, systemImage: icon)
        }
    }
}

/// Small bars that move with the voice, so a dead microphone is noticed before recording.
struct MicLevelBars: View {
    @ObservedObject var monitor: MicLevelMonitor
    private let weights: [CGFloat] = [0.5, 0.8, 1, 0.7, 0.45]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(weights.enumerated()), id: \.offset) { _, weight in
                Capsule()
                    .fill(.green)
                    .frame(width: 3, height: 3 + 15 * CGFloat(min(1, monitor.level * 2)) * weight)
            }
        }
        .frame(height: 18)
        .animation(.linear(duration: 0.05), value: monitor.level)
        .help("Microphone level")
        .accessibilityHidden(true)
    }
}
