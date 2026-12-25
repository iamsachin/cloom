import SwiftUI

struct RecordingToolbarContentView: View {
    @ObservedObject var coordinator: RecordingCoordinator

    private var isPaused: Bool { !coordinator.state.isRecording }

    var body: some View {
        VStack(spacing: 4) {
            mainRow
            if coordinator.annotationsEnabled {
                AnnotationToolRow(coordinator: coordinator)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: coordinator.annotationsEnabled)
        .fixedSize()
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .cloomGlassCapsule()
        .accessibilityValue(isPaused ? "Recording paused" : "Recording in progress")
    }

    private var mainRow: some View {
        HStack(spacing: 10) {
            Button { coordinator.stopRecording() } label: {
                Label("Stop", systemImage: "stop.fill")
                    .foregroundStyle(.white)
            }
            .buttonStyle(.glass(.regular.tint(.red)))
            .help("Stop and save")
            .accessibilityLabel("Stop recording")
            .disabled(coordinator.isCaptureBusy)

            status
            pauseControls

            Divider().frame(height: 20)
            DeviceToggles(coordinator: coordinator)
            Divider().frame(height: 20)
            DrawToggle(coordinator: coordinator)
            EffectsMenu(coordinator: coordinator)
            Divider().frame(height: 20)
            moreMenu
        }
    }

    private var status: some View {
        HStack(spacing: 6) {
            Image(systemName: isPaused ? "pause.circle.fill" : "circle.fill")
                .font(.system(size: isPaused ? 13 : 10))
                .foregroundStyle(isPaused ? .orange : .red)
                .frame(width: 14)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(Int64(coordinator.state.elapsed(at: context.date, minus: coordinator.pausedDuration) * 1000).formattedDuration)
                    .font(.body.monospacedDigit())
                    .foregroundStyle(isPaused ? .orange : .white)
            }
        }
        .help(isPaused ? "Paused" : "Recording")
    }

    @ViewBuilder
    private var pauseControls: some View {
        ToolbarToggleButton(
            icon: isPaused ? "play.fill" : "pause.fill", isActive: false,
            help: isPaused ? "Resume recording" : "Pause recording"
        ) {
            isPaused ? coordinator.resumeRecording() : coordinator.pauseRecording()
        }
        .disabled(coordinator.isCaptureBusy)

        if isPaused {
            ToolbarToggleButton(icon: "backward.fill", isActive: false, help: "Rewind and re-record") {
                coordinator.beginRewind()
            }
            .disabled(coordinator.isCaptureBusy)
        }
    }

    private var moreMenu: some View {
        Menu {
            Button("Discard Recording…", systemImage: "trash", role: .destructive) {
                coordinator.discardRecording()
            }
        } label: {
            Image(systemName: "ellipsis")
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("More")
        .accessibilityLabel("More")
    }
}
