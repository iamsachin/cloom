import AppKit

// MARK: - Alerts

extension RecordingCoordinator {

    enum RecoveryChoice { case recover, later, delete }

    func showLowDiskSpaceAlert() {
        let alert = NSAlert()
        alert.messageText = "Low Disk Space"
        alert.informativeText = "Less than 1 GB of free disk space remaining. Free up space before recording."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    func showCaptureFailedAlert(error: Error) {
        let alert = NSAlert()
        alert.messageText = "Screen Recording Failed"
        alert.informativeText = error.localizedDescription
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "OK")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    func showResumeFailedAlert(error: Error) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Couldn't resume recording"
        alert.informativeText = "\(error.localizedDescription)\n\nWhat you recorded so far is safe. Try again, or stop to save it."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    func showInterruptedAlert(reason: String, savedMs: Int64) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Recording stopped early"
        alert.informativeText = "macOS ended the screen capture. Cloom saved the first \(savedMs.formattedDuration).\n\n\(reason)"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Show in Library")
        alert.addButton(withTitle: "OK")
        if alert.runModal() == .alertFirstButtonReturn { LibraryWindow.show() }
    }

    func showSaveFailedAlert(error: Error, files: [URL]) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "The recording couldn't be saved to your library"
        alert.alertStyle = .critical
        if files.isEmpty {
            alert.informativeText = "\(error.localizedDescription)\n\nReopen Cloom to try to recover it."
            alert.addButton(withTitle: "OK")
            alert.runModal()
            return
        }
        alert.informativeText = "\(error.localizedDescription)\n\nWhat was captured is in “\(files[0].deletingLastPathComponent().lastPathComponent)”."
        alert.addButton(withTitle: "Show in Finder")
        alert.addButton(withTitle: "OK")
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.activateFileViewerSelecting(files)
        }
    }

    func askToRecover(duration: TimeInterval) -> RecoveryChoice {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Recover an unfinished recording?"
        alert.informativeText = "Cloom closed before a recording was saved. About \(Int64(duration * 1000).formattedDuration) can be recovered."
        alert.addButton(withTitle: "Recover")
        alert.addButton(withTitle: "Not Now")
        alert.addButton(withTitle: "Delete").hasDestructiveAction = true
        switch alert.runModal() {
        case .alertFirstButtonReturn: return .recover
        case .alertThirdButtonReturn: return .delete
        default: return .later
        }
    }

    /// Returns `true` if the app may stop the recording and quit.
    static func confirmQuit() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Stop and save before quitting?"
        alert.informativeText = "A recording is in progress."
        alert.addButton(withTitle: "Stop and Save")
        alert.addButton(withTitle: "Keep Recording").keyEquivalent = "\u{1b}"
        return alert.runModal() == .alertFirstButtonReturn
    }
}
