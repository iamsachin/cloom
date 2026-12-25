import Foundation

extension LibraryContentView {
    // MARK: - Filtered & Sorted Videos

    var filteredVideos: [VideoRecord] {
        var result = videos

        // Filter by sidebar selection
        switch sidebarSelection {
        case .folder(let folderID):
            result = result.filter { $0.folder?.id == folderID }
        case .tag(let tagID):
            result = result.filter { video in
                video.tags.contains { $0.id == tagID }
            }
        case .allVideos, .none:
            break
        }

        // Filter by transcript
        switch transcriptFilter {
        case .all: break
        case .hasTranscript:
            result = result.filter { $0.hasTranscript }
        case .noTranscript:
            result = result.filter { !$0.hasTranscript }
        }

        // Filter by date range
        if dateRangeFilter != .all {
            result = result.filter { dateRangeFilter.matches($0.createdAt) }
        }

        // Filter by duration range
        if durationRangeFilter != .all {
            result = result.filter { durationRangeFilter.matches($0.durationMs) }
        }

        // Filter by search text
        if !debouncedSearchText.isEmpty {
            let query = debouncedSearchText.lowercased()
            result = result.filter { video in
                video.title.lowercased().contains(query)
                || (video.summary?.lowercased().contains(query) ?? false)
                || (video.transcript?.fullText.lowercased().contains(query) ?? false)
            }
        }

        // Sort
        result.sort(by: sortOrder.comparator)

        return result
    }

    func clearFilters() {
        transcriptFilter = .all
        dateRangeFilter = .all
        durationRangeFilter = .all
    }

    var hasActiveFilters: Bool {
        transcriptFilter != .all || dateRangeFilter != .all || durationRangeFilter != .all
    }

    var navigationTitle: String {
        let count = filteredVideos.count
        switch sidebarSelection {
        case .allVideos, .none:
            return "All Videos (\(count))"
        case .folder(let id):
            if let folder = allFolders.first(where: { $0.id == id }) {
                return "\(folder.name) (\(count))"
            }
            return "Folder (\(count))"
        case .tag(let id):
            if let tag = allTags.first(where: { $0.id == id }) {
                return "\(tag.name) (\(count))"
            }
            return "Tag (\(count))"
        }
    }
}
