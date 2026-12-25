import SwiftUI
import SwiftData
import AVFoundation
@preconcurrency import ScreenCaptureKit
import UserNotifications
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "RecordingCoordinator")

@MainActor
final class RecordingCoordinator: ObservableObject {
    @Published var state: RecordingState = .idle
    @Published var selectedMode: CaptureMode = .default
    @Published var micEnabled: Bool = UserDefaults.standard.bool(forKey: UserDefaultsKeys.micEnabled)
    @Published var cameraEnabled: Bool = UserDefaults.standard.bool(forKey: UserDefaultsKeys.cameraEnabled)
    @Published var systemAudioEnabled: Bool = UserDefaults.standard.object(forKey: UserDefaultsKeys.systemAudioEnabled) == nil
        ? true
        : UserDefaults.standard.bool(forKey: UserDefaultsKeys.systemAudioEnabled)
    @Published var blurEnabled: Bool = false
    @Published var annotationsEnabled: Bool = false
    @Published var clickEmphasisEnabled: Bool = false
    @Published var cursorSpotlightEnabled: Bool = false
    @Published var zoomEnabled: Bool = false
    @Published var keystrokeEnabled: Bool = false
    @Published var teleprompterEnabled: Bool = false
    /// True while capture is being paused or resumed; Stop and Pause must wait for it.
    @Published var isCaptureBusy = false
    let micLevel = MicLevelMonitor()

    let modelContainer: ModelContainer
    let captureService = ScreenCaptureService()
    var countdownTimer: Timer?
    var currentOutputURL: URL?

    let countdownOverlay = CountdownOverlayWindow()
    let recordingToolbar = RecordingToolbarPanel()
    let regionSelector = RegionSelectionWindow()
    let regionHighlight = RegionHighlightOverlay()

    var cameraService: CameraService?
    var webcamBubble: WebcamBubbleWindow?
    var personSegmenter: PersonSegmenter?
    var compositor: WebcamCompositor?

    // Webcam enhancements
    var imageAdjuster: WebcamImageAdjuster?
    var webcamSettingsObserver: NSObjectProtocol?

    // Annotations
    var annotationStore: AnnotationStore?
    var annotationRenderer: AnnotationRenderer?
    var annotationCanvas: AnnotationCanvasWindow?
    var annotationToolbar: AnnotationToolbarPanel?
    var clickEmphasisMonitor: ClickEmphasisMonitor?
    var cursorSpotlightMonitor: CursorSpotlightMonitor?
    var zoomClickMonitor: ZoomClickMonitor?
    var keystrokeMonitor: KeystrokeMonitor?
    var keystrokeOverlay: KeystrokeOverlayWindow?
    var teleprompterOverlay: TeleprompterOverlayWindow?
    var teleprompterScriptPanel: TeleprompterScriptPanel?

    let systemPicker = SystemContentPicker()
    var pendingFilter: SCContentFilter?

    // Pause/resume segment tracking
    var segments: [RecordingSegment] = []
    var segmentIndex: Int = 0
    var segmentSession = UUID().uuidString
    var finishTask: Task<Void, Never>?
    var currentSettings: RecordingSettings?
    var currentFilter: SCContentFilter?
    var pausedDuration: TimeInterval = 0
    var recordingStartedAt: Date?
    let stitcher = SegmentStitcher()
    var exportProgressWindow: ExportProgressWindow?
    var recordingMetrics: RecordingMetrics?

    // Punch-in re-record
    var punchInMarkers: [PunchInMarker] = []
    let rewindPicker = RewindPickerPanel()

    /// Lets the app delegate check for a running recording before quitting.
    static private(set) weak var current: RecordingCoordinator?

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
        captureService.delegate = self
        Self.current = self
    }

    func resetSegmentState() {
        segments = []
        segmentIndex = 0
        segmentSession = UUID().uuidString
        pausedDuration = 0
        recordingStartedAt = nil
        currentSettings = nil
        currentFilter = nil
        currentOutputURL = nil
        punchInMarkers = []
    }

    // MARK: - Public API

    func startRecording() {
        guard state.isIdle else { return }
        selectedMode = .default
        beginPreRecordingFlow()
    }

    func startRecording(displayID: CGDirectDisplayID) {
        guard state.isIdle else { return }
        selectedMode = .fullScreen(displayID: displayID)
        beginPreRecordingFlow()
    }

    func startRecordingWithPicker() {
        guard state.isIdle else { return }
        state = .selectingContent
        systemPicker.present(
            onFilterSelected: { [weak self] filter in
                Task { @MainActor [weak self] in
                    self?.pendingFilter = filter
                    self?.beginPreRecordingFlow()
                }
            },
            onCancelled: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.state = .idle
                }
            }
        )
    }

    func selectMode(_ mode: CaptureMode) {
        pendingFilter = nil
        selectedMode = mode
        beginPreRecordingFlow()
    }

    func startRegionSelection() {
        guard state.isIdle else { return }
        state = .selectingContent
        regionSelector.show(
            onSelection: { [weak self] displayID, rect in
                Task { @MainActor [weak self] in
                    self?.selectMode(.region(displayID: displayID, rect: rect))
                }
            },
            onCancel: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.state = .idle
                }
            }
        )
    }

    func confirmRecording() {
        guard state.isReady else { return }
        micLevel.stop()
        recordingToolbar.dismiss()
        let countdown = UserDefaults.standard.integer(forKey: UserDefaultsKeys.countdownDuration)
        let duration = countdown > 0 ? countdown : (UserDefaults.standard.object(forKey: UserDefaultsKeys.countdownDuration) == nil ? 3 : 0)
        if duration > 0 {
            state = .countdown(duration)
            showCountdownOverlay(count: duration)
            startCountdownTimer()
        } else {
            beginCapture()
        }
    }

    /// Back to the ready bar, so nothing chosen there is lost.
    func cancelCountdown() {
        guard case .countdown = state else { return }
        countdownTimer?.invalidate()
        countdownTimer = nil
        countdownOverlay.dismiss()
        enterReadyState()
    }

    func cancelReadyState() {
        guard state.isReady else { return }
        micLevel.stop()
        recordingToolbar.dismiss()
        if cameraEnabled {
            stopWebcam()
        }
        cleanupAnnotations()
        state = .idle
    }

    func cancelContentSelection() {
        state = .idle
    }

    func discardRecording() {
        guard state.isActiveOrPaused, !isCaptureBusy else { return }
        guard DiscardConfirmation.show() else { return }
        performDiscard()
    }
}
