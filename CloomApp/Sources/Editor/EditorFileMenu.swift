import SwiftUI

/// Everything you can do with the recording as a file, next to Share.
struct EditorFileMenu: View {
    let video: VideoRecord
    @Binding var showThumbnailPicker: Bool

    var body: some View {
        Menu("More", systemImage: "ellipsis.circle") {
            Button("Show in Finder") {
                NSWorkspace.shared.selectFile(video.filePath, inFileViewerRootedAtPath: "")
            }
            Button("Copy File Path") { copy(video.filePath) }
            if let shareUrl = video.shareUrl, !shareUrl.isEmpty {
                Button("Copy Drive Link") { copy(shareUrl) }
            }
            Divider()
            Button("Set Thumbnail…") { showThumbnailPicker = true }
            if let transcript = video.transcript, video.hasTranscript {
                Divider()
                languageMenu("Export Transcript as Markdown", format: .markdown, transcript: transcript)
                languageMenu("Export Transcript as PDF", format: .pdf, transcript: transcript)
            }
        }
        .help("Finder, thumbnail and transcript export")
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func languageMenu(_ title: String, format: TranscriptFormat, transcript: TranscriptRecord) -> some View {
        Menu(title) {
            ForEach(TranslationLanguage.allCases) { language in
                Button(language.rawValue) { export(transcript, as: format, language: language) }
            }
        }
    }

    private enum TranscriptFormat { case markdown, pdf }

    private func export(_ transcript: TranscriptRecord, as format: TranscriptFormat, language: TranslationLanguage) {
        let suffix = language != .original ? "-\(language.rawValue.lowercased())" : ""
        let panel = NSSavePanel()
        panel.allowedContentTypes = format == .pdf ? [.pdf] : [.plainText]
        panel.nameFieldStringValue = "\(video.title)\(suffix).\(format == .pdf ? "pdf" : "md")"
        guard panel.runModal() == .OK, let destURL = panel.url else { return }

        do {
            switch format {
            case .markdown:
                try TranscriptExportService.exportAsMarkdown(
                    title: video.title, summary: video.summary, transcript: transcript,
                    chapters: video.chapters, translationLanguage: language, destURL: destURL
                )
            case .pdf:
                try TranscriptExportService.exportAsPDF(
                    title: video.title, summary: video.summary, transcript: transcript, chapters: video.chapters,
                    durationMs: video.durationMs, translationLanguage: language, destURL: destURL
                )
            }
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
