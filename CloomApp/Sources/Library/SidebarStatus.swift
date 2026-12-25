import SwiftUI

/// The running recording, or the one being saved. Nothing when Cloom is idle.
struct SidebarStatus: View {
    let isCollapsed: Bool
    @EnvironmentObject private var appState: AppState

    var body: some View {
        let state = appState.recordingState
        if state.isActiveOrPaused {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let elapsed = state.elapsed(
                    at: context.date, minus: appState.recordingCoordinator.pausedDuration
                )
                status(
                    state.isRecording ? "Recording now" : "Recording paused",
                    detail: Int64(elapsed * 1000).formattedDuration,
                    color: state.isRecording ? .red : .orange
                )
            }
        } else if let saving = PostRecordingTracker.shared.activeRecording {
            status(saving.step.rawValue, detail: saving.title, color: .orange)
        }
    }

    private func status(_ title: String, detail: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(color).frame(width: 8, height: 8)
            if !isCollapsed {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.callout.weight(.medium)).foregroundStyle(.secondary)
                    Text(detail).monospacedDigit().lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, isCollapsed ? 0 : 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) { Divider() }
        .help(isCollapsed ? "\(title), \(detail)" : "")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(detail)")
    }
}
