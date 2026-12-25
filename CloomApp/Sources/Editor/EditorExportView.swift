import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct EditorExportView: View {
    let editorState: EditorState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var job = ExportJob()
    @State private var selectedQuality: VideoQuality = .medium  // overridden in onAppear
    @State private var includeSubtitles = false
    @State private var subtitleLanguage: TranslationLanguage = .original
    @State private var editableTitle = ""
    @State private var confirmsReplace = false

    // Reframe state
    @State private var selectedReframePreset: SocialAspectRatio?
    @State private var backgroundFill: BackgroundFillStyle = .defaultBlur
    @State private var reframeFocusX = 0.5
    @State private var reframeFocusY = 0.5

    private var video: VideoRecord { editorState.videoRecord }
    private var authService: GoogleAuthService { GoogleAuthService.shared }
    private var isOnDrive: Bool { video.driveFileId != nil }

    private var isFinished: Bool {
        switch job.phase {
        case .saved, .uploaded: true
        default: false
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            Text("Share").font(.headline)
            if !isFinished {
                Group {
                    TextField("Title", text: $editableTitle)
                        .textFieldStyle(.roundedBorder)
                    DriveLinkSection(video: video)
                    ReframePresetButtons(selectedPreset: $selectedReframePreset)
                    if selectedReframePreset != nil {
                        twoColumnLayout
                    } else {
                        exportControls
                    }
                }
                .disabled(job.isRunning)
            }
            ExportStatusView(job: job)
            actionButtons
        }
        .padding(24)
        .frame(width: selectedReframePreset != nil && !isFinished ? 600 : 440)
        .animation(.easeInOut(duration: 0.2), value: selectedReframePreset)
        .interactiveDismissDisabled(job.isRunning)
        .onAppear(perform: loadDefaults)
        .onChange(of: editableTitle) { _, newValue in
            let trimmed = newValue.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty { video.title = trimmed }
        }
        .confirmationDialog(
            "Replace the video on Google Drive?", isPresented: $confirmsReplace, titleVisibility: .visible
        ) {
            Button("Replace", role: .destructive) { job.upload(video, options: options, in: modelContext) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The new upload gets a new link. Links you already sent will stop working.")
        }
    }

    // MARK: - Options

    private var twoColumnLayout: some View {
        HStack(alignment: .top, spacing: 16) {
            ReframePreviewColumn(
                videoFilePath: video.filePath,
                selectedPreset: selectedReframePreset,
                backgroundFill: $backgroundFill,
                focusX: $reframeFocusX,
                focusY: $reframeFocusY
            )
            Divider()
            VStack(spacing: 16) { exportControls }
                .frame(width: 200)
        }
    }

    @ViewBuilder
    private var exportControls: some View {
        Picker("Quality", selection: $selectedQuality) {
            ForEach(VideoQuality.allCases) { quality in
                Text(quality.label).tag(quality)
            }
        }
        .pickerStyle(.segmented)

        if !editorState.transcriptWords.isEmpty {
            Toggle("Include Subtitles", isOn: $includeSubtitles)
            if includeSubtitles {
                Picker("Subtitle Language", selection: $subtitleLanguage) {
                    ForEach(TranslationLanguage.allCases) { language in
                        Text(language.rawValue).tag(language)
                    }
                }
            }
        }

        if editorState.edl.hasEdits {
            HStack {
                Label(editsSummary, systemImage: "scissors")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Share Original…") {
                    ExportJob.showSharePicker(for: URL(fileURLWithPath: video.filePath))
                }
                .controlSize(.small)
                .help("Send the recording without your edits, including anything you blurred or cut")
            }
        }
    }

    private var editsSummary: String {
        let clips = editorState.edl.stitchVideoIDs.count
        return clips == 0 ? "With your edits" : "With your edits and \(clips) stitched clip\(clips == 1 ? "" : "s")"
    }

    // MARK: - Actions

    @ViewBuilder
    private var actionButtons: some View {
        if isFinished {
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
            }
        } else {
            HStack {
                Button("Close", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Share…", systemImage: "square.and.arrow.up") {
                    job.share(video, options: options, in: modelContext)
                }
                .help("Share by AirDrop, Messages, Mail and more")
                Button(isOnDrive ? "Replace on Drive…" : "Upload to Drive", systemImage: "icloud.and.arrow.up") {
                    if isOnDrive { confirmsReplace = true } else { job.upload(video, options: options, in: modelContext) }
                }
                .disabled(!authService.isSignedIn)
                .help(authService.isSignedIn
                    ? "Upload and copy a link that anyone can open"
                    : "Connect your Google account in Settings > Accounts")
                Button("Export…") { startExport() }
                    .buttonStyle(.glassProminent)
            }
            .disabled(job.isRunning)
        }
    }

    private func loadDefaults() {
        editableTitle = video.title
        if let quality = VideoQuality(rawValue: video.recordingQuality ?? "") {
            selectedQuality = quality
        }
        authService.restoreSessionIfNeeded()
    }

    private func startExport() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.nameFieldStringValue = exportFileName
        guard panel.runModal() == .OK, let destURL = panel.url else { return }
        job.export({ try ExportClip.clips(for: video, in: modelContext) }, options: options, to: destURL)
    }

    private var options: ExportOptions {
        ExportOptions(
            quality: selectedQuality,
            recordingQuality: VideoQuality(rawValue: video.recordingQuality ?? ""),
            includeSubtitles: includeSubtitles,
            subtitleLanguage: subtitleLanguage,
            reframe: selectedReframePreset.map {
                ReframeConfig(aspectRatio: $0, backgroundFill: backgroundFill, focusX: reframeFocusX, focusY: reframeFocusY)
            }
        )
    }

    private var exportFileName: String {
        var parts = [ExportJob.safeName(editableTitle), selectedQuality.rawValue]
        if let preset = selectedReframePreset {
            parts.append(preset.rawValue.replacingOccurrences(of: ":", with: "x"))
        }
        if includeSubtitles {
            parts.append("sub")
            if subtitleLanguage != .original { parts.append(subtitleLanguage.rawValue.lowercased()) }
        }
        return parts.joined(separator: "-") + ".mp4"
    }
}
