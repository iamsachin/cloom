import AppKit
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let toggleRecording = Self("toggleRecording", initial: .init(.r, modifiers: [.command, .shift]))
    static let togglePause = Self("togglePause", initial: .init(.p, modifiers: [.command, .shift]))
    static let toggleTeleprompterScroll = Self("toggleTeleprompterScroll", initial: .init(.t, modifiers: [.command, .shift]))
}

extension KeyboardShortcuts.Name {
    /// The shortcut as the user has set it, such as "⇧⌘R". Nil if they removed it.
    @MainActor var displayString: String? {
        KeyboardShortcuts.getShortcut(for: self)?.description
    }
}
