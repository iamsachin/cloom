import AppKit
import AVFoundation
import Foundation
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "RecordingCoordinator")

// MARK: - Toggle Controls

extension RecordingCoordinator {

    func toggleSystemAudio() {
        systemAudioEnabled.toggle()
        UserDefaults.standard.set(systemAudioEnabled, forKey: UserDefaultsKeys.systemAudioEnabled)
        guard state.isActiveOrPaused else { return }
        Task {
            do {
                try await captureService.updateConfiguration(systemAudioEnabled: systemAudioEnabled)
            } catch {
                logger.error("Failed to toggle system audio: \(error)")
            }
        }
    }

    func toggleMic() {
        Task {
            if !micEnabled { guard await Self.requestAccess(.audio) else { return } }
            micEnabled.toggle()
            UserDefaults.standard.set(micEnabled, forKey: UserDefaultsKeys.micEnabled)
            updateMicLevelMonitor()
            guard state.isActiveOrPaused else { return }
            do {
                try await captureService.updateConfiguration(micEnabled: micEnabled)
            } catch {
                logger.error("Failed to toggle mic: \(error)")
            }
        }
    }

    /// The level meter runs only while the ready bar is shown; capture uses the mic after that.
    func updateMicLevelMonitor() {
        guard state.isReady, micEnabled else {
            micLevel.stop()
            return
        }
        let settings = RecordingSettings.fromDefaults()
        micLevel.start(deviceID: settings.micDeviceID, sensitivity: settings.micSensitivity)
    }

    func toggleCamera() {
        Task {
            if !cameraEnabled { guard await Self.requestAccess(.video) else { return } }
            cameraEnabled.toggle()
            UserDefaults.standard.set(cameraEnabled, forKey: UserDefaultsKeys.cameraEnabled)
            applyCameraChange()
        }
    }

    private func applyCameraChange() {
        guard cameraEnabled else {
            stopWebcam()
            if state.isActiveOrPaused { captureService.updateCompositor(nil) }
            return
        }
        guard state.isReady || state.isActiveOrPaused else { return }
        if state.isActiveOrPaused && compositor == nil {
            let comp = WebcamCompositor()
            self.compositor = comp
            captureService.updateCompositor(comp)
        }
        startWebcam()
        if let comp = compositor, let bubble = webcamBubble {
            comp.updateBubbleLayout(bubble.currentLayout())
        }
    }

    // MARK: - Device permission

    static func isAuthorized(_ type: AVMediaType) -> Bool {
        AVCaptureDevice.authorizationStatus(for: type) == .authorized
    }

    /// Asks the first time; opens System Settings if access was refused before.
    static func requestAccess(_ type: AVMediaType) async -> Bool {
        if isAuthorized(type) { return true }
        if AVCaptureDevice.authorizationStatus(for: type) == .notDetermined {
            return await AVCaptureDevice.requestAccess(for: type)
        }
        let pane = type == .audio ? "Privacy_Microphone" : "Privacy_Camera"
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
        return false
    }

    func toggleBlur() {
        blurEnabled.toggle()
        personSegmenter?.isEnabled = blurEnabled
    }

    func toggleAnnotations() {
        annotationsEnabled.toggle()
        if annotationsEnabled {
            showAnnotationCanvas()
        } else {
            hideAnnotationCanvas()
        }
    }

    func toggleClickEmphasis() {
        clickEmphasisEnabled.toggle()
        if clickEmphasisEnabled {
            if clickEmphasisMonitor == nil {
                clickEmphasisMonitor = ClickEmphasisMonitor(store: ensureAnnotationStore())
            }
            clickEmphasisMonitor?.start(captureArea: getCaptureAreaScreenRect())
        } else {
            clickEmphasisMonitor?.stop()
        }
    }

    func toggleCursorSpotlight() {
        cursorSpotlightEnabled.toggle()
        if cursorSpotlightEnabled {
            let store = ensureAnnotationStore()
            if cursorSpotlightMonitor == nil {
                cursorSpotlightMonitor = CursorSpotlightMonitor(store: store)
            }
            store.setSpotlightEnabled(true)
            cursorSpotlightMonitor?.start(captureArea: getCaptureAreaScreenRect())
        } else {
            annotationStore?.setSpotlightEnabled(false)
            cursorSpotlightMonitor?.stop()
        }
    }

    func toggleZoom() {
        zoomEnabled.toggle()
        if zoomEnabled {
            if zoomClickMonitor == nil {
                zoomClickMonitor = ZoomClickMonitor(store: ensureAnnotationStore())
            }
            zoomClickMonitor?.start(captureArea: getCaptureAreaScreenRect())
        } else {
            zoomClickMonitor?.stop()
            annotationStore?.setZoomEnabled(false)
        }
    }

    func toggleKeystroke() {
        keystrokeEnabled.toggle()
        if keystrokeEnabled {
            let store = ensureAnnotationStore()

            if keystrokeMonitor == nil {
                keystrokeMonitor = KeystrokeMonitor(store: store)
            }
            store.setKeystrokeEnabled(true)

            // Apply saved settings
            let posRaw = UserDefaults.standard.string(forKey: UserDefaultsKeys.keystrokePosition) ?? KeystrokePosition.bottomLeft.rawValue
            let position = KeystrokePosition(rawValue: posRaw) ?? .bottomLeft
            store.setKeystrokePosition(position)

            let modeRaw = UserDefaults.standard.string(forKey: UserDefaultsKeys.keystrokeDisplayMode) ?? KeystrokeDisplayMode.allKeys.rawValue
            let displayMode = KeystrokeDisplayMode(rawValue: modeRaw) ?? .allKeys
            store.setKeystrokeDisplayMode(displayMode)

            keystrokeMonitor?.start()

            // Show on-screen overlay
            if keystrokeOverlay == nil {
                keystrokeOverlay = KeystrokeOverlayWindow()
            }
            let screenFrame = NSScreen.main?.frame ?? .zero
            keystrokeOverlay?.show(store: store, screenFrame: screenFrame)
        } else {
            keystrokeMonitor?.stop()
            annotationStore?.setKeystrokeEnabled(false)
            keystrokeOverlay?.dismiss()
        }
    }
}
