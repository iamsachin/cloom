import Foundation

/// Centralized UserDefaults key constants to avoid scattered raw string literals.
enum UserDefaultsKeys {
    // MARK: - App
    static let appearanceMode = "appearanceMode"
    static let sidebarCollapsed = "sidebarCollapsed"
    static let libraryViewStyle = "libraryViewStyle"
    static let notificationsEnabled = "notificationsEnabled"
    static let openLibraryAfterRecording = "openLibraryAfterRecording"
    static let hasSeenMenuBarHint = "hasSeenMenuBarHint"

    // MARK: - AI
    static let aiAutoTranscribe = "aiAutoTranscribe"
    static let fillerWordsSingle = "fillerWordsSingle"
    static let fillerWordsPhrases = "fillerWordsPhrases"
    static let fillerMinConfidence = "fillerMinConfidence"

    // MARK: - Recording
    static let recordingFPS = "recordingFPS"
    static let recordingQuality = "recordingQuality"
    static let recordingMicDeviceID = "recordingMicDeviceID"
    static let recordingCameraDeviceID = "recordingCameraDeviceID"
    static let micSensitivity = "micSensitivity"
    static let micEnabled = "micEnabled"
    static let cameraEnabled = "cameraEnabled"
    static let systemAudioEnabled = "systemAudioEnabled"
    static let countdownDuration = "countdownDuration"
    static let defaultSaveLocation = "defaultSaveLocation"
    static let silenceThresholdDb = "silenceThresholdDb"
    static let silenceMinDurationMs = "silenceMinDurationMs"
    static let creatorModeEnabled = "creatorModeEnabled"

    // MARK: - Keystroke Visualization
    static let keystrokeEnabled = "keystrokeEnabled"
    static let keystrokePosition = "keystrokePosition"
    static let keystrokeDisplayMode = "keystrokeDisplayMode"

    // MARK: - Teleprompter
    static let teleprompterScript = "teleprompterScript"
    static let teleprompterFontSize = "teleprompterFontSize"
    static let teleprompterScrollSpeed = "teleprompterScrollSpeed"
    static let teleprompterOpacity = "teleprompterOpacity"
    static let teleprompterPosition = "teleprompterPosition"
    static let teleprompterMirrorEnabled = "teleprompterMirrorEnabled"

    // MARK: - Webcam
    static let webcamShape = "webcamShape"
    static let webcamFrame = "webcamFrame"
    static let webcamBrightness = "webcamBrightness"
    static let webcamContrast = "webcamContrast"
    static let webcamSaturation = "webcamSaturation"
    static let webcamHighlights = "webcamHighlights"
    static let webcamShadows = "webcamShadows"
    static let webcamTemperature = "webcamTemperature"
    static let webcamTint = "webcamTint"
    static let webcamMirrorEnabled = "webcamMirrorEnabled"
}
