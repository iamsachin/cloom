import SwiftUI
import SwiftData
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "LibrarySidebar")

enum SidebarSelection: Hashable {
    case allVideos
    case folder(String)  // FolderRecord.id
    case tag(String)     // TagRecord.id
}

/// Folders and tags.
struct LibrarySidebarView: View {
    @Query var allVideos: [VideoRecord]
    @Query(sort: \FolderRecord.name) var allFolders: [FolderRecord]
    @Query(sort: \TagRecord.name) private var allTags: [TagRecord]
    @Binding var selection: SidebarSelection?
    @Environment(\.modelContext) var modelContext

    @State private var renamingFolderID: String?
    @State private var renamingFolderName: String = ""
    @State private var showNewFolderAlert = false
    @State var newFolderName = ""
    @State var newFolderParentID: String?
    @State private var showDeleteFolderConfirmation = false
    @State var folderToDelete: FolderRecord?

    // Tags
    @State private var showNewTagSheet = false
    @State private var editingTag: TagRecord?
    @State private var renamingTagID: String?
    @State private var renamingTagName: String = ""
    @State private var showDeleteTagConfirmation = false
    @State var tagToDelete: TagRecord?

    // Drag-and-drop
    @State private var dropTargetFolderID: String?

    private var rootFolders: [FolderRecord] {
        allFolders.filter { $0.parent == nil }
    }

    var body: some View {
        VStack(spacing: 4) {
            sectionHeader("Folders", newItem: "New Folder") {
                newFolderParentID = nil
                newFolderName = ""
                showNewFolderAlert = true
            }
            ForEach(flatFolders) { item in
                folderRow(item.folder)
                    .padding(.leading, CGFloat(item.depth) * 16)
                    .dropDestination(for: String.self) { videoIDs, _ in
                        VideoLibraryService.moveVideos(
                            ids: Set(videoIDs), toFolder: item.folder, from: allVideos, context: modelContext
                        )
                        return true
                    } isTargeted: { targeted in
                        dropTargetFolderID = targeted ? item.folder.id : nil
                    }
                    .background(dropTargetFolderID == item.folder.id ? Color.accentColor.opacity(0.15) : .clear, in: Capsule())
                    .contextMenu { folderContextMenu(item.folder) }
            }
            sectionHeader("Tags", newItem: "New Tag") { showNewTagSheet = true }
                .padding(.top, 8)
            ForEach(allTags, id: \.id) { tagRow($0) }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .overlay(alignment: .top) { Divider() }
        .alert("New Folder", isPresented: $showNewFolderAlert) {
            TextField("Folder name", text: $newFolderName)
            Button("Create") { createFolder() }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(
            "Delete folder \"\(folderToDelete?.name ?? "")\"?",
            isPresented: $showDeleteFolderConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { performDeleteFolder() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Videos in this folder will be moved out, not deleted.")
        }
        .confirmationDialog(
            "Delete tag \"\(tagToDelete?.name ?? "")\"?",
            isPresented: $showDeleteTagConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { performDeleteTag() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The tag will be removed from all videos.")
        }
        .sheet(isPresented: $showNewTagSheet) {
            TagEditorView(mode: .create)
        }
        .sheet(item: $editingTag) { tag in
            TagEditorView(mode: .edit(tag))
        }
    }

    // MARK: - Folder Row (flattened to avoid recursive some View)

    private struct FolderItem: Identifiable {
        let folder: FolderRecord
        let depth: Int
        var id: String { folder.id }
    }

    private var flatFolders: [FolderItem] {
        var result: [FolderItem] = []
        func flatten(_ folders: [FolderRecord], depth: Int) {
            for folder in folders.sorted(by: { $0.name < $1.name }) {
                result.append(FolderItem(folder: folder, depth: depth))
                flatten(folder.children, depth: depth + 1)
            }
        }
        flatten(rootFolders, depth: 0)
        return result
    }

    private func sectionHeader(_ title: String, newItem: String, action: @escaping () -> Void) -> some View {
        HStack {
            Text(title).font(.callout.weight(.medium)).foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button(action: action) {
                Image(systemName: "plus").frame(width: 12, height: 12)
            }
            .buttonStyle(.hover)
            .help(newItem)
            .accessibilityLabel(newItem)
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
    }

    @ViewBuilder
    private func folderRow(_ folder: FolderRecord) -> some View {
        if renamingFolderID == folder.id {
            renameField($renamingFolderName) {
                folder.name = renamingFolderName
                renamingFolderID = nil
            }
        } else {
            SidebarRow(
                folder.name, systemImage: "folder", isSelected: selection == .folder(folder.id), count: folder.videoCount
            ) { selection = .folder(folder.id) }
        }
    }

    private func renameField(_ name: Binding<String>, onCommit: @escaping () -> Void) -> some View {
        TextField("Name", text: name)
            .textFieldStyle(.roundedBorder)
            .padding(.horizontal, 8)
            .onSubmit {
                onCommit()
                do { try modelContext.save() } catch { logger.error("Failed to save: \(error)") }
            }
            .onExitCommand {
                renamingFolderID = nil
                renamingTagID = nil
            }
    }

    @ViewBuilder
    private func folderContextMenu(_ folder: FolderRecord) -> some View {
        Button("Rename") {
            renamingFolderID = folder.id
            renamingFolderName = folder.name
        }
        Button("New Subfolder") {
            newFolderParentID = folder.id
            newFolderName = ""
            showNewFolderAlert = true
        }
        Divider()
        Button("Delete", role: .destructive) {
            folderToDelete = folder
            showDeleteFolderConfirmation = true
        }
    }

    // MARK: - Tag Row

    @ViewBuilder
    private func tagRow(_ tag: TagRecord) -> some View {
        if renamingTagID == tag.id {
            renameField($renamingTagName) {
                tag.name = renamingTagName
                renamingTagID = nil
            }
        } else {
            SidebarRow(
                title: tag.name, isSelected: selection == .tag(tag.id), count: tag.videos.count
            ) {
                selection = .tag(tag.id)
            } icon: {
                Circle().fill(Color(hex: tag.color)).frame(width: 10, height: 10)
            }
            .contextMenu { tagContextMenu(tag) }
        }
    }

    @ViewBuilder
    private func tagContextMenu(_ tag: TagRecord) -> some View {
        Button("Rename") {
            renamingTagID = tag.id
            renamingTagName = tag.name
        }
        Button("Edit Tag...") {
            editingTag = tag
        }
        Divider()
        Button("Delete", role: .destructive) {
            tagToDelete = tag
            showDeleteTagConfirmation = true
        }
    }
}
