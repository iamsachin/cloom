import SwiftUI
import SwiftData

// MARK: - Editor Content View

struct EditorContentView: View {
    let videoID: String

    @Environment(NavigationState.self) private var navigationState
    @Query private var videos: [VideoRecord]
    @Environment(\.modelContext) private var modelContext
    @State private var editorState: EditorState?
    @State private var showExportSheet = false
    @State private var showStitchPanel = false
    @State private var showThumbnailPicker = false
    @State private var cutMarkInMs: Int64?
    @State private var timelineZoom: CGFloat = 1
    @State private var showPanel = true
    @State private var panelTab: EditorPanelTab = .transcript
    @State private var isDrawingBlur = false
    @State private var selectedBlurRegionID: String?

    init(videoID: String) {
        self.videoID = videoID
        let id = videoID
        _videos = Query(filter: #Predicate<VideoRecord> { $0.id == id })
    }

    private var video: VideoRecord? {
        videos.first
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if let editorState {
                editorContent(state: editorState)
            } else if let video, !FileManager.default.fileExists(atPath: video.filePath) {
                MissingVideoView(video: video, onLocated: setupEditor, onRemoved: navigationState.goBackToLibrary)
                    .frame(maxHeight: .infinity)
            } else if video != nil {
                ProgressView("Loading editor...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView(
                    "Video Not Found",
                    systemImage: "film.fill",
                    description: Text("The requested video could not be loaded.")
                )
            }
        }
        .onAppear { setupEditor() }
        .onChange(of: video) { _, newVideo in
            // Auto-navigate back if video is deleted while editing
            if newVideo == nil && editorState != nil {
                editorState?.player.pause()
                navigationState.goBackToLibrary()
            }
        }
        .onDisappear {
            editorState?.player.pause()
        }
    }

    @ViewBuilder
    private func editorContent(state: EditorState) -> some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    VideoPreviewView(
                        player: state.player,
                        onTap: { if !isDrawingBlur { state.togglePlayPause() } },
                        onPiPControllerReady: { controller in
                            state.pipController = controller
                        }
                    )

                    BlurRegionOverlayView(
                        editorState: state,
                        isDrawing: isDrawingBlur,
                        selectedRegionID: $selectedBlurRegionID
                    )

                    CaptionOverlayView(
                        phrases: state.captionPhrases,
                        currentTimeMs: state.currentTimeMs,
                        isEnabled: state.captionsEnabled
                    )
                    .allowsHitTesting(false)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()

                EditorTimelineView(
                    editorState: state, cutMarkInMs: cutMarkInMs, zoom: timelineZoom,
                    selectedBlurRegionID: $selectedBlurRegionID
                )
                .frame(height: 120)
                .padding(.horizontal, 8)

                Divider()

                EditorToolbarView(
                    state: state, cutMarkInMs: $cutMarkInMs, showStitchPanel: $showStitchPanel,
                    timelineZoom: $timelineZoom
                )
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }

            if showPanel {
                Divider()
                EditorSidePanel(
                    state: state, tab: $panelTab, isDrawingBlur: $isDrawingBlur,
                    selectedBlurRegionID: $selectedBlurRegionID
                )
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showPanel)
        .onChange(of: selectedBlurRegionID) { _, selected in
            guard selected != nil else { return }
            panelTab = .blur
            showPanel = true
        }
        .onChange(of: showPanel) { if !showPanel { isDrawingBlur = false } }
        .onChange(of: state.isTranscribing) { _, isTranscribing in
            if !isTranscribing { state.loadTranscript() }
        }
        .editorKeyboardShortcuts(state: state, cutMarkInMs: $cutMarkInMs)
        .sheet(isPresented: $showExportSheet) {
            EditorExportView(editorState: state)
        }
        .sheet(isPresented: $showStitchPanel) {
            StitchPanelView(editorState: state)
        }
        .sheet(isPresented: $showThumbnailPicker) {
            ThumbnailPickerView(editorState: state)
        }
    }

    private var backButton: some View {
        Button {
            editorState?.player.pause()
            navigationState.goBack()
        } label: {
            Image(systemName: "chevron.left").frame(width: 16, height: 16)
        }
        .buttonStyle(.hover)
        .keyboardShortcut("[", modifiers: .command)
        .help("Back (⌘[)")
        .accessibilityLabel("Back")
    }

    private var header: some View {
        PageHeader(title: video?.title ?? "", leading: { backButton }) {
            if let state = editorState {
                EditorFileMenu(video: state.videoRecord, showThumbnailPicker: $showThumbnailPicker)
                    .menuIndicator(.hidden)
                Button("Share…", systemImage: "square.and.arrow.up") { showExportSheet = true }
                    .buttonStyle(.glassProminent)
                    .help("Export, share or upload the video with your edits")
                Button { showPanel.toggle() } label: {
                    Image(systemName: "sidebar.trailing").frame(width: 16, height: 16)
                }
                .buttonStyle(.hover)
                .help(showPanel ? "Hide the panel" : "Show transcript, notes, blur and info")
                .accessibilityLabel(showPanel ? "Hide Panel" : "Show Panel")
            }
        }
    }

    private func setupEditor() {
        guard let video, editorState == nil, FileManager.default.fileExists(atPath: video.filePath) else { return }
        let state = EditorState(videoRecord: video, modelContext: modelContext)
        self.editorState = state

        Task { await state.loadWaveform() }
        Task { await state.loadThumbnailStrip() }
    }
}
