import SwiftUI

/// Playback and editing tools under the video.
struct EditorToolbarView: View {
    let state: EditorState
    @Binding var cutMarkInMs: Int64?
    @Binding var showStitchPanel: Bool
    @Binding var timelineZoom: CGFloat

    @State private var showChapters = false

    static let maxZoom: CGFloat = 16

    var body: some View {
        HStack(spacing: 12) {
            playback
            Divider().frame(height: 20)
            history
            Divider().frame(height: 20)
            if state.isShowingCutPreview {
                AutoCutToolbarView(state: state)
            } else {
                cutControls
                cleanUpMenu
                SpeedControlView(editorState: state).fixedSize()
                stitchButton
            }
            Spacer()
            viewControls
        }
        .lineLimit(1)
    }

    // MARK: - Playback

    @ViewBuilder
    private var playback: some View {
        Button {
            state.togglePlayPause()
        } label: {
            Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                .font(.title2)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 32, height: 32)
        }
        .buttonStyle(.hover)
        .keyboardShortcut(.space, modifiers: [])
        .help(state.isPlaying ? "Pause (Space)" : "Play (Space)")
        .accessibilityLabel(state.isPlaying ? "Pause" : "Play")

        HStack(spacing: 6) {
            Text(formatTime(ms: state.currentTimeMs)).fontWeight(.medium)
            Text("/ \(formatTime(ms: state.durationMs))").foregroundStyle(.secondary)
        }
        .font(.system(.callout, design: .monospaced))
        .fixedSize()
    }

    // MARK: - Undo

    @ViewBuilder
    private var history: some View {
        HStack(spacing: 2) {
            iconButton("Undo", icon: "arrow.uturn.backward", shortcut: "⌘Z", action: state.undo)
                .disabled(!state.undoManager.canUndo)
            iconButton("Redo", icon: "arrow.uturn.forward", shortcut: "⇧⌘Z", action: state.redo)
                .disabled(!state.undoManager.canRedo)
        }
    }

    // MARK: - Editing

    @ViewBuilder
    private var cutControls: some View {
        if let markIn = cutMarkInMs {
            Button("Cut from \(markIn.formattedDuration) to Here", systemImage: "scissors") {
                state.addCut(startMs: markIn, endMs: state.currentTimeMs)
                cutMarkInMs = nil
            }
            .tint(.timelineCut)
            .disabled(state.currentTimeMs <= markIn)
            .help("Remove everything between the start point and the playhead (O)")
            Button("Cancel") { cutMarkInMs = nil }
        } else {
            Button("Cut", systemImage: "scissors") { cutMarkInMs = state.currentTimeMs }
                .help("Start a cut at the playhead (I), then move on and end it (O)")
        }
    }

    private var cleanUpMenu: some View {
        let silences = state.silenceRanges.count
        let fillers = state.transcriptWords.count { $0.isFillerWord }
        return Menu("Clean Up", systemImage: "wand.and.sparkles") {
            Button("Silences (\(silences))…") { state.previewSilenceRemoval() }
                .disabled(silences == 0)
            Button("Filler Words (\(fillers))…") { state.previewFillerRemoval() }
                .disabled(fillers == 0)
        }
        .fixedSize()
        .disabled(silences + fillers == 0)
        .help(silences + fillers == 0
            ? "Transcribe the video first to find silences and filler words"
            : "Suggest cuts for silences or filler words")
    }

    private var stitchButton: some View {
        let count = state.edl.stitchVideoIDs.count
        return Button(count == 0 ? "Stitch" : "Stitch (\(count))", systemImage: "film.stack") {
            showStitchPanel = true
        }
        .help("Join other recordings to the end of this one")
    }

    // MARK: - View

    @ViewBuilder
    private var viewControls: some View {
        if !state.chapters.isEmpty {
            iconButton("Chapters", icon: "list.bullet") { showChapters.toggle() }
                .popover(isPresented: $showChapters) { ChapterNavigationView(editorState: state) }
        }
        if !state.transcriptWords.isEmpty {
            iconButton(
                state.captionsEnabled ? "Hide captions" : "Show captions",
                icon: state.captionsEnabled ? "captions.bubble.fill" : "captions.bubble",
                action: state.toggleCaptions
            )
        }
        HStack(spacing: 2) {
            iconButton("Zoom timeline out", icon: "minus.magnifyingglass") { timelineZoom /= 2 }
                .disabled(timelineZoom <= 1)
            Button("Fit") { timelineZoom = 1 }
                .buttonStyle(.hover)
                .disabled(timelineZoom <= 1)
                .help("Show the whole video on the timeline")
            iconButton("Zoom timeline in", icon: "plus.magnifyingglass") { timelineZoom *= 2 }
                .disabled(timelineZoom >= Self.maxZoom)
        }
    }

    private func iconButton(
        _ title: String, icon: String, shortcut: String? = nil, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon).frame(width: 16, height: 16)
        }
        .buttonStyle(.hover)
        .help(shortcut.map { "\(title) (\($0))" } ?? title)
        .accessibilityLabel(title)
    }

    private func formatTime(ms: Int64) -> String {
        "\(ms.formattedDuration).\(String(format: "%02d", (ms % 1000) / 10))"
    }
}
