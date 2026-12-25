import SwiftUI

extension LibraryContentView {
    // MARK: - Toolbar

    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        if isSelecting {
            ToolbarItemGroup(placement: .primaryAction) {
                Button(selectedIDs.count == filteredVideos.count ? "Deselect All" : "Select All") {
                    if selectedIDs.count == filteredVideos.count {
                        selectedIDs.removeAll()
                    } else {
                        selectedIDs = Set(filteredVideos.map(\.id))
                    }
                }

                Button("Move to...") {
                    moveTargetVideoIDs = selectedIDs
                    showMoveToFolderPicker = true
                }
                .disabled(selectedIDs.isEmpty)

                Button("Tag...") {
                    showBulkTagPicker = true
                }
                .disabled(selectedIDs.isEmpty)

                Button("Export…", systemImage: "square.and.arrow.up", action: exportSelected)
                    .disabled(selectedIDs.isEmpty || job.isRunning)
                    .help("Export the selected videos with their edits")

                Button("Move \(selectedIDs.count) to Trash…", systemImage: "trash", role: .destructive) {
                    confirmDelete(selectedIDs)
                }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(selectedIDs.isEmpty)
                .help("Move to Trash (⌘⌫)")

                Button("Done") {
                    isSelecting = false
                    selectedIDs.removeAll()
                }
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                @Bindable var navState = navigationState
                Picker("View", selection: $navState.viewStyle) {
                    Image(systemName: "square.grid.2x2")
                        .tag(NavigationState.ViewStyle.grid)
                    Image(systemName: "list.bullet")
                        .tag(NavigationState.ViewStyle.list)
                }
                .pickerStyle(.segmented)
                .frame(width: 70)
            }

            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("Sort", selection: $sortOrder) {
                        ForEach(LibrarySortOrder.allCases) { order in
                            Text(order.rawValue).tag(order)
                        }
                    }
                } label: {
                    Label("Sort", systemImage: "arrow.up.arrow.down")
                }
                .menuIndicator(.hidden)
            }

            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Section("Transcript") {
                        Picker("Transcript", selection: $transcriptFilter) {
                            ForEach(TranscriptFilter.allCases) { filter in
                                Text(filter.rawValue).tag(filter)
                            }
                        }
                    }
                    Section("Date") {
                        Picker("Date", selection: $dateRangeFilter) {
                            ForEach(DateRangeFilter.allCases) { filter in
                                Text(filter.rawValue).tag(filter)
                            }
                        }
                    }
                    Section("Duration") {
                        Picker("Duration", selection: $durationRangeFilter) {
                            ForEach(DurationRangeFilter.allCases) { filter in
                                Text(filter.rawValue).tag(filter)
                            }
                        }
                    }
                } label: {
                    Label("Filter", systemImage: hasActiveFilters
                        ? "line.3.horizontal.decrease.circle.fill"
                        : "line.3.horizontal.decrease.circle")
                }
                .menuIndicator(.hidden)
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    isSelecting = true
                } label: {
                    Label("Select", systemImage: "checkmark.circle")
                }
                .help("Select videos, or ⌘-click one")
            }

            ToolbarItem(placement: .primaryAction) {
                RecordMenu()
            }
        }
    }
}
