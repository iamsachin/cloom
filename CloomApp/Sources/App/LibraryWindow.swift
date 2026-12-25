import AppKit
import SwiftUI

/// Brings the library forward from places that have no SwiftUI environment, such as notifications.
@MainActor
enum LibraryWindow {
    static let id = "library"

    static func show() {
        NSApp.activate()
        EnvironmentValues().openWindow(id: id)
    }
}
