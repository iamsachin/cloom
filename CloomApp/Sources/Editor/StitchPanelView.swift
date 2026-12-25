import AVKit
import SwiftUI
import SwiftData

/// Joins other recordings to the end of this one.
struct StitchPanelView: View {
    let editorState: EditorState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \VideoRecord.createdAt, order: .reverse) private var allVideos: [VideoRecord]

    @State private var preview: AVPlayer?
    @State private var isPreparing = false
    @State private var error: String?

    private var stitchedVideos: [VideoRecord] {
        editorState.edl.stitchVideoIDs.compactMap { id in allVideos.first { $0.id == id } }
    }

    private var availableVideos: [VideoRecord] {
        let used = Set(editorState.edl.stitchVideoIDs + [editorState.videoRecord.id])
        return allVideos.filter { !used.contains($0.id) }
    }

    private var totalMs: Int64 {
        ([editorState.videoRecord] + stitchedVideos).reduce(0) { $0 + ExportClip($1).outputDurationMs }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Stitch Clips").font(.headline)
                Text("The clips play after this video. Each keeps its own trims, cuts and blur.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding()

            if let preview {
                VideoPlayer(player: preview).frame(height: 300)
            } else {
                clipLists
            }

            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .padding([.horizontal, .top])
            }
            footer
        }
        .frame(width: 460)
        .onDisappear { preview?.pause() }
    }

    private var clipLists: some View {
        List {
            Section("In this order") {
                row(editorState.videoRecord) {
                    Text("This video").foregroundStyle(.secondary)
                }
                ForEach(stitchedVideos, id: \.id) { video in
                    row(video) {
                        Button("Remove", systemImage: "minus.circle") { editorState.removeStitchVideo(id: video.id) }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.hover)
                            .help("Remove from the video")
                    }
                }
                .onMove(perform: editorState.moveStitchVideos)
            }
            Section("Add") {
                if availableVideos.isEmpty {
                    Text("No other recordings").foregroundStyle(.secondary)
                }
                ForEach(availableVideos, id: \.id) { video in
                    row(video) {
                        Button("Add") { editorState.addStitchVideo(id: video.id) }
                            .disabled(!FileManager.default.fileExists(atPath: video.filePath))
                    }
                }
            }
        }
        .frame(height: 340)
    }

    private func row(_ video: VideoRecord, @ViewBuilder accessory: () -> some View) -> some View {
        let isMissing = !FileManager.default.fileExists(atPath: video.filePath)
        return HStack {
            Image(systemName: isMissing ? "exclamationmark.triangle.fill" : "film")
                .foregroundStyle(isMissing ? .orange : .secondary)
            VStack(alignment: .leading) {
                Text(video.title).lineLimit(1)
                Text(isMissing ? "The video file is missing" : ExportClip(video).outputDurationMs.formattedDuration)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            accessory()
        }
    }

    private var footer: some View {
        HStack {
            Text("Total \(totalMs.formattedDuration)").monospacedDigit()
            Spacer()
            if preview != nil {
                Button("Back to Clips") {
                    preview?.pause()
                    preview = nil
                }
            } else {
                if isPreparing { ProgressView().controlSize(.small) }
                Button("Play Result", action: showPreview)
                    .disabled(stitchedVideos.isEmpty || isPreparing)
            }
            Button("Done") { dismiss() }
                .buttonStyle(.glassProminent)
                .keyboardShortcut(.defaultAction)
        }
        .padding()
    }

    private func showPreview() {
        isPreparing = true
        error = nil
        editorState.shuttleStop()
        Task {
            do {
                let clips = try ExportClip.clips(for: editorState.videoRecord, in: modelContext)
                let prepared = try await ExportService.prepare(clips: clips)
                let item = AVPlayerItem(asset: prepared.asset)
                item.videoComposition = prepared.videoComposition
                item.audioMix = prepared.audioMix
                preview = AVPlayer(playerItem: item)
                preview?.play()
            } catch {
                self.error = error.localizedDescription
            }
            isPreparing = false
        }
    }
}
