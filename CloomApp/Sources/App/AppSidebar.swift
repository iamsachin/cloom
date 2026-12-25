import SwiftData
import SwiftUI

/// The left side of the main window. Shrinks to a strip of icons.
struct AppSidebar: View {
    @Binding var selection: SidebarSelection?
    /// The editor needs the room
    let mustCollapse: Bool
    @AppStorage(UserDefaultsKeys.sidebarCollapsed) private var prefersCollapsed = false
    @Query private var videos: [VideoRecord]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    private var isCollapsed: Bool { prefersCollapsed || mustCollapse }

    var body: some View {
        VStack(spacing: 0) {
            brand
            pages
            ScrollView {
                if !isCollapsed { LibrarySidebarView(selection: $selection) }
            }
            .scrollBounceBehavior(.basedOnSize)
            SidebarStatus(isCollapsed: isCollapsed)
            if !isCollapsed { SidebarFooter(videos: videos) }
        }
        .frame(width: isCollapsed ? 80 : 240)
        .background(Color.windowSurface.gesture(WindowDragGesture()))
    }

    private var brand: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The macOS window buttons sit on this line
            HStack {
                Spacer()
                if !isCollapsed { collapseButton }
            }
            .frame(height: 32)
            .padding(.trailing, 8)

            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 32, height: 32)
                    .accessibilityHidden(true)
                if !isCollapsed {
                    Text("Cloom").font(.headline).foregroundStyle(.tint)
                }
            }
            .padding(.horizontal, isCollapsed ? 0 : 12)
            .frame(maxWidth: .infinity, alignment: isCollapsed ? .center : .leading)

            if isCollapsed {
                collapseButton.frame(maxWidth: .infinity).padding(.top, 8)
            }
        }
        .padding(.bottom, 12)
    }

    private var collapseButton: some View {
        let title = isCollapsed ? "Expand sidebar" : "Collapse sidebar"
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) { prefersCollapsed.toggle() }
        } label: {
            Image(systemName: "sidebar.left").frame(width: 16, height: 16)
        }
        .buttonStyle(.hover)
        .disabled(mustCollapse)
        .keyboardShortcut("s", modifiers: [.control, .command])
        .help("\(title) (⌃⌘S)")
        .accessibilityLabel(title)
    }

    private var pages: some View {
        VStack(spacing: 4) {
            SidebarRow(
                "All Videos", systemImage: "film.stack", isSelected: selection == .allVideos, isCollapsed: isCollapsed
            ) { selection = .allVideos }
                .dropDestination(for: String.self) { ids, _ in
                    VideoLibraryService.moveVideos(ids: Set(ids), toFolder: nil, from: videos, context: modelContext)
                    return true
                }
            SidebarRow("Features", systemImage: "sparkles", isCollapsed: isCollapsed) { openWindow(id: "features") }
            SidebarRow("Settings", systemImage: "gearshape", isCollapsed: isCollapsed) { openSettings() }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 12)
    }
}
