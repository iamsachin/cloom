import SwiftUI

struct ToolbarToggleButton: View {
    enum Style { case plain, filled }

    let icon: String
    var offIcon: String?
    let isActive: Bool
    /// `filled` shows "on" as a shape, not only as a colour. `plain` is for icons that have a slashed off version.
    var style: Style = .plain
    var help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isActive ? icon : (offIcon ?? icon))
                .foregroundStyle(.white.opacity(isActive || offIcon == nil ? 1 : 0.6))
                .frame(width: 24, height: 24)
                .background(isActive && style == .filled ? Color.accentColor : .clear, in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}
