import SwiftUI

/// One line of the sidebar: icon, title, and how many videos it holds.
struct SidebarRow<Icon: View>: View {
    let title: String
    var isSelected = false
    var isCollapsed = false
    var count = 0
    let action: () -> Void
    @ViewBuilder let icon: Icon
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                icon.frame(width: 20)
                if !isCollapsed {
                    Text(title).lineLimit(1)
                    Spacer(minLength: 0)
                    if count > 0 {
                        Text("\(count)")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: isCollapsed ? 52 : .infinity, minHeight: isCollapsed ? 40 : 30)
            .background(background, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(isCollapsed ? title : "")
        .accessibilityLabel(count > 0 ? "\(title), \(count) videos" : title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: Color {
        if isSelected { return .accentColor.opacity(0.25) }
        return isHovered ? .toolbarButtonHover : .clear
    }
}

extension SidebarRow where Icon == Image {
    init(
        _ title: String, systemImage: String, isSelected: Bool = false, isCollapsed: Bool = false,
        count: Int = 0, action: @escaping () -> Void
    ) {
        self.init(
            title: title, isSelected: isSelected, isCollapsed: isCollapsed, count: count, action: action
        ) { Image(systemName: systemImage) }
    }
}
