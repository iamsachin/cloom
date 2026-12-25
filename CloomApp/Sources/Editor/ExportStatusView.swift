import SwiftUI

/// Progress with Cancel while a job runs, then what came out of it.
struct ExportStatusView: View {
    let job: ExportJob

    var body: some View {
        switch job.phase {
        case .idle:
            EmptyView()
        case .working(let step, let fraction):
            progress(step: step, fraction: uploadFraction ?? fraction)
        case .saved(let url):
            result("Exported to \(url.hasDirectoryPath ? url.lastPathComponent : folderName(of: url))") {
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
        case .uploaded(let link):
            result("Link copied. Anyone with it can view the video.") {
                Button("Open") {
                    if let url = URL(string: link) { NSWorkspace.shared.open(url) }
                }
            }
        case .failed(let message):
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                Text(message).font(.callout).textSelection(.enabled)
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var uploadFraction: Double? {
        job.uploadingVideoID.map(DriveUploadManager.shared.uploadProgress)
    }

    private func progress(step: String, fraction: Double?) -> some View {
        HStack(spacing: 12) {
            ProgressView(value: fraction) {
                HStack {
                    Text("\(step)…")
                    Spacer()
                    if let fraction { Text("\(Int(fraction * 100))%").monospacedDigit() }
                }
                .font(.callout)
            }
            Button("Cancel") { job.cancel() }
        }
    }

    private func result(_ message: String, @ViewBuilder action: () -> some View) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            Text(message).font(.callout)
            Spacer(minLength: 0)
            action()
        }
    }

    private func folderName(of url: URL) -> String {
        url.deletingLastPathComponent().lastPathComponent
    }
}
