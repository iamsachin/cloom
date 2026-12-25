import SwiftUI

extension LibraryContentView {
    // MARK: - Header

    var header: some View {
        VStack(spacing: 0) {
            PageHeader(title: pageTitle, detail: "\(filteredVideos.count)") {} trailing: {
                PeriodPicker(selection: $dateRangeFilter)
                RecordMenu()
                    .padding(.leading, 8)
            }
            HStack(spacing: 8) {
                if isSelecting { selectionBar } else { tools }
            }
            .frame(height: 28)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder
    private var tools: some View {
        @Bindable var navState = navigationState
        LibrarySearchField(text: $searchText)
        Spacer(minLength: 0)
        sortMenu
        filterMenu
        Button("Select", systemImage: "checkmark.circle") { isSelecting = true }
            .help("Select videos, or ⌘-click one")
        Picker("View", selection: $navState.viewStyle) {
            Image(systemName: "square.grid.2x2").accessibilityLabel("Grid").tag(NavigationState.ViewStyle.grid)
            Image(systemName: "list.bullet").accessibilityLabel("List").tag(NavigationState.ViewStyle.list)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
    }

    private var sortMenu: some View {
        Menu(sortOrder.rawValue, systemImage: "arrow.up.arrow.down") {
            Picker("Sort", selection: $sortOrder) {
                ForEach(LibrarySortOrder.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.inline)
        }
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Sort")
    }

    private var filterMenu: some View {
        let count = [transcriptFilter != .all, durationRangeFilter != .all].count { $0 }
        return Menu(count == 0 ? "Filter" : "Filter · \(count)", systemImage: "line.3.horizontal.decrease") {
            Picker("Transcript", selection: $transcriptFilter) {
                ForEach(TranscriptFilter.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.inline)
            Picker("Duration", selection: $durationRangeFilter) {
                ForEach(DurationRangeFilter.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.inline)
            if hasActiveFilters {
                Divider()
                Button("Clear Filters", action: clearFilters)
            }
        }
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Filter by transcript or length")
    }

    // MARK: - Selection

    @ViewBuilder
    private var selectionBar: some View {
        let isAllSelected = selectedIDs.count == filteredVideos.count
        Text("\(selectedIDs.count) selected").monospacedDigit()
        Button(isAllSelected ? "Deselect All" : "Select All") {
            selectedIDs = isAllSelected ? [] : Set(filteredVideos.map(\.id))
        }
        Spacer(minLength: 0)
        Group {
            Button("Move to…") {
                moveTargetVideoIDs = selectedIDs
                showMoveToFolderPicker = true
            }
            Button("Tag…") { showBulkTagPicker = true }
            Button("Export…", systemImage: "square.and.arrow.up", action: exportSelected)
                .disabled(job.isRunning)
                .help("Export the selected videos with their edits")
            Button("Move to Trash…", systemImage: "trash", role: .destructive) { confirmDelete(selectedIDs) }
                .keyboardShortcut(.delete, modifiers: .command)
                .help("Move to Trash (⌘⌫)")
        }
        .labelStyle(.titleOnly)
        .disabled(selectedIDs.isEmpty)
        Button("Done") {
            isSelecting = false
            selectedIDs.removeAll()
        }
    }
}

/// Today, 7d, 30d, All time.
private struct PeriodPicker: View {
    @Binding var selection: DateRangeFilter

    var body: some View {
        HStack(spacing: 2) {
            ForEach(DateRangeFilter.allCases) { period in
                let isSelected = selection == period
                Button { selection = period } label: {
                    Text(period.rawValue)
                        .fontWeight(.semibold)
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(isSelected ? Color.accentColor : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help(period.help)
                .accessibilityLabel(period.help)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

private struct LibrarySearchField: View {
    @Binding var text: String
    @FocusState private var isFocused: Bool
    /// macOS gives the keyboard to the first field of a new window, unless that field is off
    @State private var isReady = false

    var body: some View {
        HStack(spacing: 6) {
            Button("Search", systemImage: "magnifyingglass") { isFocused = true }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .keyboardShortcut("f", modifiers: .command)
                .help("Search (⌘F)")
            TextField("Search titles and transcripts", text: $text)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .disabled(!isReady)
                .task {
                    // shortcut: fixed wait for the window to show, replace if macOS offers a way to say "no first field"
                    try? await Task.sleep(for: .milliseconds(300))
                    isReady = true
                }
                .onExitCommand { if text.isEmpty { isFocused = false } else { text = "" } }
            if !text.isEmpty {
                Button("Clear search", systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: 280, minHeight: 28)
        .background(Color.windowSurface, in: Capsule())
        .overlay { Capsule().strokeBorder(isFocused ? Color.accentColor : .primary.opacity(0.1)) }
    }
}
