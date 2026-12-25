import SwiftUI
import SwiftData

// MARK: - Main Window View

/// The sidebar lies on the window; the page is a rounded card beside it.
struct MainWindowView: View {
    @State private var navigationState = NavigationState()
    @State private var sidebarSelection: SidebarSelection? = .allVideos
    @State private var isNarrow = false
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        HStack(spacing: 0) {
            AppSidebar(selection: selection, mustCollapse: isNarrow && navigationState.isInEditor)
            page
        }
        // The editor sets its own minimum: it depends on which tools and panels are open
        .frame(minWidth: navigationState.isInEditor ? nil : 900, minHeight: 560)
        .onGeometryChange(for: Bool.self) { $0.size.width < 1310 } action: { isNarrow = $0 }
        .background(Color.windowSurface.gesture(WindowDragGesture()))
        .ignoresSafeArea(.container, edges: .top)
        .environment(navigationState)
        .onAppear {
            DriveUploadManager.shared.resumePendingUploads(modelContainer: modelContext.container)
        }
    }

    /// Choosing anything leaves the editor, also what was chosen already.
    private var selection: Binding<SidebarSelection?> {
        Binding(get: { sidebarSelection }, set: {
            sidebarSelection = $0
            if navigationState.isInEditor { navigationState.goBackToLibrary() }
        })
    }

    private var page: some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        return detailContent
            .animation(.easeInOut(duration: 0.2), value: navigationState.currentMode)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.pageBackground)
            .clipShape(shape)
            .overlay { shape.strokeBorder(Color.primary.opacity(0.1)).allowsHitTesting(false) }
            .padding([.top, .trailing, .bottom], 8)
    }

    @ViewBuilder
    private var detailContent: some View {
        switch navigationState.currentMode {
        case .library:
            LibraryContentView(sidebarSelection: $sidebarSelection)
                .transition(.opacity)

        case .editor(let videoID):
            EditorContentView(videoID: videoID)
                .transition(.opacity)
        }
    }
}
