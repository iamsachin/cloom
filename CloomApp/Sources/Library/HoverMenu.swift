import SwiftUI

/// A "…" button that appears under the pointer and opens the same menu as a right-click.
private struct HoverMenu<Items: View>: ViewModifier {
    let alignment: Alignment
    let isEnabled: Bool
    @ViewBuilder let items: Items
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .overlay(alignment: alignment) {
                if isEnabled {
                    Menu {
                        items
                    } label: {
                        Image(systemName: "ellipsis")
                            .fontWeight(.semibold)
                            .frame(width: 24, height: 24)
                            .background(.regularMaterial, in: Circle())
                            .contentShape(Circle())
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .padding(8)
                    .help("More actions")
                    .accessibilityLabel("More actions")
                    // Hidden, not removed: removing it would close its open menu
                    .opacity(isHovered ? 1 : 0)
                }
            }
            .onHover { isHovered = $0 }
    }
}

extension View {
    func hoverMenu(
        alignment: Alignment, isEnabled: Bool, @ViewBuilder items: () -> some View
    ) -> some View {
        modifier(HoverMenu(alignment: alignment, isEnabled: isEnabled, items: items))
    }
}
