import SwiftUI
import SwiftData

// MARK: - Library Content View

struct LibraryContentView: View {
    @Query(sort: \VideoRecord.createdAt, order: .reverse) var videos: [VideoRecord]
    @Query(sort: \FolderRecord.name) var allFolders: [FolderRecord]
    @Query(sort: \TagRecord.name) var allTags: [TagRecord]
    @Environment(NavigationState.self) var navigationState
    @Environment(\.modelContext) var modelContext

    @Binding var sidebarSelection: SidebarSelection?

    @State var isSelecting = false
    @State var selectedIDs: Set<String> = []
    @State var deleteIDs: Set<String> = []
    @State var showDeleteConfirmation = false
    @State var deleteProblem: String?
    @State var videoToReplaceOnDrive: VideoRecord?
    @State var searchText: String = ""
    @State var debouncedSearchText: String = ""
    @State private var searchDebounceTask: Task<Void, Never>?
    @State var sortOrder: LibrarySortOrder = .newestFirst
    @State var transcriptFilter: TranscriptFilter = .all
    @State var dateRangeFilter: DateRangeFilter = .all
    @State var durationRangeFilter: DurationRangeFilter = .all

    // Move to folder
    @State var showMoveToFolderPicker = false
    @State var moveTargetVideoIDs: Set<String> = []

    // Bulk tag
    @State var showBulkTagPicker = false

    @State var job = ExportJob()

    // MARK: - Body

    var body: some View {
        Group {
            if filteredVideos.isEmpty && !PostRecordingTracker.shared.isProcessing {
                emptyState
            } else {
                switch navigationState.viewStyle {
                case .grid:
                    gridContent
                        .transition(.opacity)
                case .list:
                    listContent
                        .transition(.opacity)
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: navigationState.viewStyle)
        .navigationTitle(navigationTitle)
        .searchable(text: $searchText, prompt: "Search videos...")
        .onChange(of: searchText) { _, newValue in
            searchDebounceTask?.cancel()
            searchDebounceTask = Task {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                debouncedSearchText = newValue
            }
        }
        .toolbar { toolbarContent }
        .safeAreaInset(edge: .bottom, spacing: 0) { jobBar }
        .onChange(of: filteredVideos.map(\.id)) { _, visible in
            // Never act on videos that are no longer shown
            selectedIDs.formIntersection(visible)
        }
        .modifier(LibraryDialogs(library: self))
        .sheet(isPresented: $showMoveToFolderPicker) {
            FolderPickerSheet(
                folders: allFolders.filter { $0.parent == nil },
                onSelect: { folder in
                    moveVideosToFolder(videoIDs: moveTargetVideoIDs, folder: folder)
                }
            )
        }
        .sheet(isPresented: $showBulkTagPicker) {
            BulkTagSheet(
                tags: allTags,
                videoIDs: selectedIDs,
                videos: videos
            )
        }
    }

    // MARK: - Grid Content

    @ViewBuilder
    private var gridContent: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 220), spacing: 16)],
                spacing: 16
            ) {
                if let info = PostRecordingTracker.shared.activeRecording {
                    ProcessingCardView(info: info)
                }
                ForEach(filteredVideos, id: \.id) { video in
                    videoGridItem(video)
                }
            }
            .padding()
        }
    }

    // MARK: - List Content

    @ViewBuilder
    private var listContent: some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                if let info = PostRecordingTracker.shared.activeRecording {
                    ProcessingRowView(info: info)
                }
                ForEach(filteredVideos, id: \.id) { video in
                    LibraryListRowView(
                        video: video,
                        isSelecting: isSelecting,
                        isSelected: selectedIDs.contains(video.id),
                        onTap: { open(video) },
                        onTagTap: { tagID in
                            sidebarSelection = .tag(tagID)
                        }
                    )
                    .hoverMenu(alignment: .trailing, isEnabled: !isSelecting) { videoContextMenu(video) }
                    .draggable(video.id)
                    .contextMenu { videoContextMenu(video) }
                }
            }
            .padding(.vertical, 4)
        }
    }
}
