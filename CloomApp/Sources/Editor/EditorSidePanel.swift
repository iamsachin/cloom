import SwiftUI

enum EditorPanelTab: String, CaseIterable, Identifiable {
    case transcript = "Transcript"
    case notes = "Notes"
    case blur = "Blur"
    case info = "Info"

    var id: String { rawValue }
}

/// The one panel beside the video.
struct EditorSidePanel: View {
    let state: EditorState
    @Binding var tab: EditorPanelTab
    @Binding var isDrawingBlur: Bool
    @Binding var selectedBlurRegionID: String?

    var body: some View {
        VStack(spacing: 0) {
            Picker("Panel", selection: $tab) {
                ForEach(EditorPanelTab.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .controlSize(.small)
            .labelsHidden()
            .padding(10)

            Divider()

            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(width: 310)
        .background(Color(.controlBackgroundColor))
        .onChange(of: tab) { if tab != .blur { isDrawingBlur = false } }
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .transcript:
            if state.transcriptWords.isEmpty {
                noTranscript
            } else {
                TranscriptPanelView(editorState: state)
            }
        case .notes:
            VStack(spacing: 0) {
                BookmarksPanelView(editorState: state)
                Divider()
                CommentsPanelView(editorState: state)
            }
        case .blur:
            BlurRegionControlsView(
                editorState: state, isDrawing: $isDrawingBlur, selectedRegionID: $selectedBlurRegionID
            )
        case .info:
            EditorInfoPanel(videoRecord: state.videoRecord, durationMs: state.durationMs)
        }
    }

    @ViewBuilder
    private var noTranscript: some View {
        if state.isTranscribing {
            ProgressView("Transcribing…").frame(maxHeight: .infinity)
        } else if let error = state.transcriptError {
            ContentUnavailableView {
                Label("Transcription failed", systemImage: "exclamationmark.triangle")
            } description: {
                Text(error).textSelection(.enabled)
            } actions: {
                Button("Try Again") { state.generateTranscript() }
            }
        } else if state.foundNoSpeech {
            ContentUnavailableView(
                "No speech found", systemImage: "waveform.slash", description: Text("There was nothing to transcribe.")
            )
        } else {
            ContentUnavailableView {
                Label("No transcript yet", systemImage: "text.quote")
            } description: {
                Text("Transcribe to read along, add captions and find filler words.")
            } actions: {
                Button("Transcribe") { state.generateTranscript() }
            }
        }
    }
}
