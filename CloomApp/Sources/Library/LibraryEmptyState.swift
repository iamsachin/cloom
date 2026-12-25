import KeyboardShortcuts
import SwiftUI

extension LibraryContentView {
    /// Says why nothing is shown and what to do about it.
    @ViewBuilder
    var emptyState: some View {
        if videos.isEmpty {
            FirstRecordingView()
        } else if !debouncedSearchText.isEmpty {
            ContentUnavailableView.search(text: debouncedSearchText)
        } else if hasActiveFilters {
            ContentUnavailableView {
                Label("No videos match these filters", systemImage: "line.3.horizontal.decrease.circle")
            } actions: {
                Button("Clear Filters", action: clearFilters)
            }
        } else if case .tag = sidebarSelection {
            ContentUnavailableView(
                "No videos with this tag",
                systemImage: "tag",
                description: Text("Right-click a video and choose it under Tags.")
            )
        } else {
            ContentUnavailableView(
                "This folder is empty",
                systemImage: "folder",
                description: Text("Drag videos from All Videos onto the folder.")
            )
        }
    }
}

private struct FirstRecordingView: View {
    var body: some View {
        ContentUnavailableView {
            Label("Make your first recording", systemImage: "record.circle")
        } description: {
            if let shortcut = KeyboardShortcuts.Name.toggleRecording.displayString {
                Text("Or press \(shortcut) from anywhere.")
            }
        } actions: {
            HStack { RecordMenuItems() }
                .fixedSize()
        }
    }
}
