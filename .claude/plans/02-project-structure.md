# Project Structure

```
cloom/
├── .claude/
│   ├── CLAUDE.md                       # Project instructions
│   ├── plans/                          # These plan files + PROGRESS.md
│   └── skills/build/                   # /build CLI skill
│
├── .github/
│   └── workflows/tests.yml            # CI: Rust tests + Swift tests
│
├── CloomApp/                           # Swift macOS app
│   ├── Sources/
│   │   ├── AI/
│   │   │   ├── AIOrchestrator.swift                       # actor: transcribe → fillers → LLM → silence → persist
│   │   │   ├── AIProcessingTracker.swift                  # Loading spinner state for library cards
│   │   │   ├── AudioExtractor.swift                       # Extract audio track from MP4; hasSound() skips silent recordings
│   │   │   ├── KeychainService.swift                      # API key storage (file-based ~/Library/Application Support/Cloom/)
│   │   │   └── TranscriptPersistenceService.swift         # Saves transcripts to SwiftData
│   │   ├── Annotations/
│   │   │   ├── AnnotationCanvasRenderer.swift             # All drawing code (extracted from CanvasView)
│   │   │   ├── AnnotationCanvasView.swift                 # SwiftUI Canvas with mouse/pressure tracking
│   │   │   ├── AnnotationCanvasWindow.swift               # Transparent NSPanel overlay for drawing
│   │   │   ├── AnnotationInputHandler.swift               # Mouse events, eraser (extracted from CanvasView)
│   │   │   ├── AnnotationModels.swift                     # AnnotationTool, StrokePoint, StrokeColor, AnnotationStroke, ClickRipple, SpotlightState
│   │   │   ├── AnnotationRenderer.swift                   # Burns annotations as CIImage into video frames
│   │   │   ├── AnnotationStore.swift                      # @Observable store for real-time stroke editing
│   │   │   ├── AnnotationToolbarContentView.swift         # SwiftUI toolbar content
│   │   │   ├── AnnotationToolbarPanel.swift               # NSPanel for tool/color/width controls
│   │   │   ├── ClickEmphasisMonitor.swift                 # CGEvent tap for click ripple effects
│   │   │   ├── CursorSpotlightMonitor.swift               # Cursor position tracking for spotlight
│   │   │   ├── KeystrokeMonitor.swift                     # NSEvent monitors for keystroke visualization
│   │   │   ├── KeystrokeOverlayWindow.swift               # Floating NSPanel showing recent keystrokes
│   │   │   └── ZoomClickMonitor.swift                     # Zoom on click during recording
│   │   ├── App/
│   │   │   ├── AboutView.swift                            # About window: version, links, Check for Updates
│   │   │   ├── AppFeature.swift                           # Feature list with live shortcuts for the Features window
│   │   │   ├── AppState.swift                             # @MainActor global state, crash recovery at launch, disk monitoring
│   │   │   ├── AppearanceMode.swift                      # System, light, dark; used by Settings and at launch
│   │   │   ├── AppSidebar.swift                          # Left side of the window; shrinks to icons
│   │   │   ├── CloomApp.swift                             # @main, MenuBarExtra, windows (library, About, Features, onboarding), quit check while recording
│   │   │   ├── FeaturesView.swift                         # In-app feature directory
│   │   │   ├── HotkeyNames.swift                          # KeyboardShortcuts.Name extensions (.toggleRecording, .togglePause)
│   │   │   ├── LibraryWindow.swift                        # Opens the library from code without a SwiftUI environment
│   │   │   ├── MainWindowView.swift                      # Single-window root: sidebar + rounded page card, mode switch
│   │   │   ├── MenuBarHintView.swift                      # Second onboarding step: where the menu bar icon is
│   │   │   ├── NavigationState.swift                      # @Observable navigation state (library/editor mode, view style)
│   │   │   ├── OnboardingView.swift                       # Permission setup flow with live status
│   │   │   ├── PageHeader.swift                          # Title and controls of a page
│   │   │   ├── PermissionChecker.swift                    # TCC permission detection + request
│   │   │   ├── SparkleUpdater.swift                       # Sparkle auto-update wrapper (SPUStandardUpdaterController)
│   │   │   └── Theme.swift                                # Semantic colours, incl. timelineCut / timelineTrim / timelineBlur
│   │   ├── Bridge/
│   │   │   ├── Cloom-Bridging-Header.h                   # Bridging header for UniFFI modulemap
│   │   │   └── Generated/                                # UniFFI auto-generated (gitignored)
│   │   ├── Capture/
│   │   │   ├── BubbleContentView.swift                    # NSView for webcam bubble click/drag (extracted from WebcamBubbleWindow)
│   │   │   ├── BubbleLayerBuilder.swift                   # Panel creation, emoji frame, rebuild (extracted from WebcamBubbleWindow)
│   │   │   ├── CameraService.swift                        # AVCaptureSession wrapper, frame callback
│   │   │   ├── CaptureMode.swift                          # enum: fullScreen, window, region
│   │   │   ├── ContentPicker.swift                        # SCContentSharingPicker wrapper
│   │   │   ├── EmojiFrameRenderer.swift                   # Shared sticker positioning + CGImage rendering
│   │   │   ├── MicGainProcessor.swift                     # Mic sensitivity/gain applied to mic samples
│   │   │   ├── PersonSegmenter.swift                      # VNGeneratePersonSegmentationRequest blur (throttled to every 5th frame)
│   │   │   ├── RegionSelectionWindow.swift                # Rubber-band NSPanel for region selection
│   │   │   ├── ScreenCapturePermission.swift              # TCC permission check
│   │   │   ├── ScreenCaptureService+Configuration.swift   # Filter builder, stream config, CaptureError
│   │   │   ├── ScreenCaptureService+StreamOutput.swift    # SCStreamOutput/Delegate implementations
│   │   │   ├── ScreenCaptureService.swift                 # SCStreamOutput per-frame pipeline + audio (OSAllocatedUnfairLock)
│   │   │   ├── WebcamBubbleWindow.swift                   # Circular/shaped draggable NSPanel
│   │   │   ├── WebcamFrame.swift                          # Emoji frame decorations (geometric/tropical/celebration)
│   │   │   ├── WebcamImageAdjustments.swift               # CIColorControls + CIHighlightShadowAdjust + CITemperatureAndTint
│   │   │   └── WebcamShape.swift                          # enum: circle, roundedRect, pill
│   │   ├── Cloud/
│   │   │   ├── DriveUploadManager.swift                   # @Observable @MainActor upload coordinator
│   │   │   ├── DriveUploadService.swift                   # actor: resumable upload to Google Drive v3
│   │   │   ├── GoogleAuthConfig.swift                     # OAuth config (reads from Secrets.googleClientID)
│   │   │   ├── GoogleAuthService.swift                    # @Observable @MainActor OAuth singleton
│   │   │   ├── PendingUploadStore.swift                   # Uploads to resume after a restart
│   │   │   ├── Secrets.swift                              # GITIGNORED — real OAuth Client ID
│   │   │   └── Secrets.swift.example                      # Template for contributors to copy (non-compilable extension)
│   │   ├── Compositing/
│   │   │   ├── AudioTrackWriter.swift                     # One audio track without gaps, one format (48 kHz stereo)
│   │   │   ├── ExportProgressWindow.swift                 # Export/stitch progress modal
│   │   │   ├── SegmentStitcher.swift                      # Joins pause/resume segments + audio mixdown
│   │   │   ├── VideoWriter.swift                          # actor: AVAssetWriter, HEVC, dual audio, readable after a crash (fragments)
│   │   │   ├── WebcamCompositor+EmojiFrame.swift          # Emoji frame rendering + cache
│   │   │   ├── WebcamCompositor+ShapeMask.swift           # Shape mask generation + cache
│   │   │   └── WebcamCompositor.swift                     # Real-time CIContext circular overlay, Metal-backed
│   │   ├── Data/
│   │   │   ├── BookmarkModel.swift                        # @Model BookmarkRecord (timestamped bookmarks)
│   │   │   ├── ChapterModel.swift                         # @Model ChapterRecord
│   │   │   ├── CommentModel.swift                         # @Model VideoComment (timestamped comments)
│   │   │   ├── EditDecisionListModel.swift                # @Model EditDecisionList (trim, cuts, stitch, speed)
│   │   │   ├── FolderModel.swift                          # @Model FolderRecord (hierarchical)
│   │   │   ├── TagModel.swift                             # @Model TagRecord (color-coded)
│   │   │   ├── TranscriptModel.swift                      # @Model TranscriptRecord + TranscriptWordRecord
│   │   │   ├── UploadStatus.swift                         # Upload status enum (uploading/uploaded/failed)
│   │   │   ├── VideoModel.swift                           # @Model VideoRecord
│   │   │   └── ViewEventModel.swift                       # @Model ViewEvent (not yet used)
│   │   ├── Editor/
│   │   │   ├── AutoCutPreviewOverlay.swift                # Suggested cuts on the timeline
│   │   │   ├── AutoCutToolbarView.swift                   # Toolbar while choosing silences or fillers to cut
│   │   │   ├── BlurRegionCompositor.swift                 # Gaussian, pixelate, black box per frame
│   │   │   ├── BlurRegionControlsView.swift               # Blur panel: list, style, times
│   │   │   ├── BlurRegionOverlayView.swift                # Draw and move blur regions on the video
│   │   │   ├── BookmarksPanelView.swift                   # Bookmark list sidebar (add/edit/delete, seek on click)
│   │   │   ├── CaptionOverlayView.swift                   # Karaoke word-by-word highlight
│   │   │   ├── ChapterNavigationView.swift                # Popover + timeline markers
│   │   │   ├── CommentsPanelView.swift                    # Timestamped comments
│   │   │   ├── CutRegionOverlay.swift                     # Cut regions on the timeline
│   │   │   ├── DriveLinkSection.swift                     # Link of a video that is on Drive already
│   │   │   ├── EDLUndoManager.swift                       # Undo/redo snapshots, grouped per drag
│   │   │   ├── EditorCompositionBuilder.swift             # Clips with their edits (incl. stitched ones) → AVMutableComposition
│   │   │   ├── EditorContentView.swift                    # Editor: preview, timeline, toolbar, one side panel
│   │   │   ├── EditorExportView.swift                     # Share sheet: options, Share, Upload to Drive, Export
│   │   │   ├── EditorFileMenu.swift                       # Finder, copy path, thumbnail, transcript export
│   │   │   ├── EditorInfoPanel.swift                      # Info sidebar (title, summary, metadata)
│   │   │   ├── EditorKeyboardHandler.swift                # J K L, arrows, I O B, Home/End
│   │   │   ├── EditorSidePanel.swift                      # Transcript / Notes / Blur / Info in one panel
│   │   │   ├── EditorSnapshots.swift                      # Sendable copies of words, chapters, bookmarks, comments
│   │   │   ├── EditorState+AutoCut.swift                  # Silence and filler-word preview
│   │   │   ├── EditorState+Bookmarks.swift                # Bookmark CRUD extension
│   │   │   ├── EditorState+Comments.swift                 # Comment CRUD
│   │   │   ├── EditorState+Edits.swift                    # Trim, cut, speed, blur, stitch, undo/redo
│   │   │   ├── EditorState+Loading.swift                  # Load video, transcript, waveform, thumbnails
│   │   │   ├── EditorState.swift                          # @Observable @MainActor editing state, playback
│   │   │   ├── EditorToolbarView.swift                    # Playback, undo, Cut, Clean Up, Speed, Stitch, captions, timeline zoom
│   │   │   ├── ExportClip.swift                           # One recording with its own edits; an export is a list of these
│   │   │   ├── ExportJob.swift                            # One export, share or upload with progress, cancel and result
│   │   │   ├── ExportService.swift                        # One render path for every export: edits, blur, stitched clips, social ratio, subtitles
│   │   │   ├── ExportStatusView.swift                     # Progress with Cancel, then the result
│   │   │   ├── ExportWriter+Subtitles.swift               # tx3g subtitle track embedding extension
│   │   │   ├── ExportWriter.swift                         # AVAssetReader/Writer + tx3g subtitle embedding (remux + re-encode)
│   │   │   ├── FrameCompositor.swift                      # Draws every exported frame: blur, fit, social crop
│   │   │   ├── HoverButtonStyle.swift                     # Subtle hover background for icon-only toolbar buttons
│   │   │   ├── MissingVideoView.swift                     # Shown when the file was moved or deleted
│   │   │   ├── ReframeCompositor.swift                    # Social crop + background for one frame, preview rendering
│   │   │   ├── ReframePresetPicker.swift                  # SwiftUI preset picker + live preview + draggable focus point
│   │   │   ├── SocialAspectRatio.swift                    # Aspect ratio presets (16:9, 9:16, 1:1, 4:5), BackgroundFillStyle, ReframeConfig, cropRect math
│   │   │   ├── SpeedControlView.swift                     # 0.25x–4x popover
│   │   │   ├── StitchPanelView.swift                      # Add, order and remove clips, total length, Play Result
│   │   │   ├── SubtitleExportService.swift                # EDL-aware subtitle phrase building + timing
│   │   │   ├── ThumbnailPickerView.swift                  # Frame selection + "Use Current Frame"
│   │   │   ├── ThumbnailStripGenerator.swift              # Preview strip for timeline
│   │   │   ├── TimelineBackground.swift                   # Thumbnail strip and waveform
│   │   │   ├── TimelineMarkers.swift                      # Chapters, bookmarks, re-record points
│   │   │   ├── TimelineOverlays.swift                     # Pending cut, playhead, blur bars
│   │   │   ├── TimelineView.swift                         # EditorTimelineView: zoomable, scrollable timeline and scrubbing
│   │   │   ├── TranscriptExportService.swift              # Transcript as Markdown or PDF
│   │   │   ├── TranscriptPanelView.swift                  # Right sidebar, click-to-seek, auto-scroll
│   │   │   ├── TranslationLanguage.swift                  # Languages for subtitles and transcripts
│   │   │   ├── TrimHandlesView.swift                      # Trim handles + greyed-out ends; one drag is one undo step
│   │   │   ├── VideoPreviewView.swift                     # AVPlayer + PiP/fullscreen coordinator
│   │   │   └── WaveformGenerator.swift                    # Audio waveform peaks
│   │   ├── Library/
│   │   │   ├── BulkTagSheet.swift                         # Bulk tag assignment
│   │   │   ├── FolderPickerSheet.swift                    # Move videos to folders
│   │   │   ├── HoverMenu.swift                            # "…" button with the same menu as a right-click
│   │   │   ├── HoverPreviewGenerator.swift                # Frames for the hover preview
│   │   │   ├── LibraryContentView+Actions.swift           # Move to Trash with confirmation, batch export
│   │   │   ├── LibraryContentView+Filtering.swift         # Search, filters, sort
│   │   │   ├── LibraryContentView.swift                   # Grid and list views, selection, open/missing file
│   │   │   ├── LibraryEmptyState.swift                    # Why nothing is shown and what to do
│   │   │   ├── LibraryFilterModels.swift                  # Sort/filter enums
│   │   │   ├── LibraryHeader.swift                       # Title, period, Record; search, sort, filter, select, view
│   │   │   ├── LibraryListRowView.swift                   # Compact list row with thumbnail, title, duration, date
│   │   │   ├── LibrarySidebarView+Actions.swift           # Create, rename, move and delete folders and tags
│   │   │   ├── LibrarySidebarView.swift                   # Folders, tags, drop targets
│   │   │   ├── LibraryVideoGrid.swift                     # Grid item, context menu, selection badge
│   │   │   ├── ProcessingCardView.swift                   # Post-recording processing placeholder card
│   │   │   ├── RecordingActivity.swift                   # Minutes recorded per day, last 28 days
│   │   │   ├── RecordMenu.swift                           # Full screen, window or display, region
│   │   │   ├── SidebarFooter.swift                       # Activity chart
│   │   │   ├── SidebarRow.swift                          # One pill row: icon, title, count
│   │   │   ├── SidebarStatus.swift                       # Recording now, or the video being saved
│   │   │   ├── TagEditorView.swift                        # 8-preset color picker + CRUD
│   │   │   ├── VideoCardView.swift                        # Thumbnail, title, one metadata line, summary, tags
│   │   │   └── VideoLibraryService.swift                  # Delete videos: files to the Trash, then the record
│   │   ├── Recording/
│   │   │   ├── AnnotationToolRow.swift                    # Drawing tools and colours under the recording bar
│   │   │   ├── BubbleControlPill.swift                    # Floating pill on webcam bubble
│   │   │   ├── CountdownOverlayWindow.swift               # 3-2-1 countdown
│   │   │   ├── DiscardConfirmationWindow.swift            # Discard alert, Cancel is the default
│   │   │   ├── PostRecordingTracker.swift                 # Progress of saving, for the processing card
│   │   │   ├── PunchInMarker.swift                        # Where a re-record happened
│   │   │   ├── ReadyToolbarContentView.swift              # Ready bar: devices, mic level, Draw, Effects, Record
│   │   │   ├── RecordingBarControls.swift                 # Device toggles, Draw, Effects menu, mic level, shared by both bars
│   │   │   ├── RecordingCoordinator+Alerts.swift          # All recording alerts: failed, interrupted, recovery, quit
│   │   │   ├── RecordingCoordinator+Annotations.swift     # Canvas/toolbar management
│   │   │   ├── RecordingCoordinator+Capture.swift         # Capture setup extension
│   │   │   ├── RecordingCoordinator+CaptureDelegate.swift # AVCaptureDelegate conformance
│   │   │   ├── RecordingCoordinator+Finish.swift          # Stop and save, also when capture fails or the app quits
│   │   │   ├── RecordingCoordinator+PauseResume.swift     # Pause/resume/segment management
│   │   │   ├── RecordingCoordinator+PostRecording.swift   # Post-recording pipeline, recovery of unfinished recordings
│   │   │   ├── RecordingCoordinator+Rewind.swift          # Rewind and re-record from a point
│   │   │   ├── RecordingCoordinator+Teleprompter.swift    # Teleprompter toggle, show/dismiss, script panel
│   │   │   ├── RecordingCoordinator+Toggles.swift         # Mic/camera/blur/annotation toggles
│   │   │   ├── RecordingCoordinator+UI.swift              # Window management
│   │   │   ├── RecordingCoordinator+Webcam.swift          # Webcam start/stop/preview/adjustments
│   │   │   ├── RecordingCoordinator.swift                 # @MainActor central orchestrator
│   │   │   ├── RecordingMetrics.swift                     # Frame/drop/segment/memory instrumentation (60s periodic + final log)
│   │   │   ├── RecordingSegment.swift                     # One recorded part (between pauses)
│   │   │   ├── RecordingState.swift                       # enum: idle, selectingContent, countdown, recording, paused, stopping
│   │   │   ├── RecordingToolbarContentView.swift          # Recording bar: Stop, time, Pause, devices, Draw, Effects, More
│   │   │   ├── RecordingToolbarPanel.swift                # NSPanel window management
│   │   │   ├── RegionHighlightOverlay.swift               # Region selection feedback
│   │   │   ├── RewindPickerContentView.swift              # Pick how far to rewind
│   │   │   ├── RewindPickerPanel.swift                    # Panel for the rewind picker
│   │   │   ├── TeleprompterContentView.swift              # SwiftUI scrolling text with edge fades
│   │   │   ├── TeleprompterOverlayWindow.swift            # Floating NSPanel (sharingType .none) teleprompter
│   │   │   ├── TeleprompterPosition.swift                 # enum: top, bottom
│   │   │   └── TeleprompterScriptPanel.swift              # Script input panel (paste/type/import .txt/.md)
│   │   ├── Settings/
│   │   │   ├── AccountsSettingsTab.swift                  # OpenAI key, auto-transcribe, Google Drive
│   │   │   ├── CameraSettingsTab.swift                    # Camera picker, live preview, shape, frame, adjustments
│   │   │   ├── CleanUpSettingsTab.swift                   # Silence and filler-word detection settings
│   │   │   ├── GeneralSettingsTab.swift                   # Launch at startup, notifications, appearance, permissions
│   │   │   ├── MicLevelMonitor.swift                      # Real-time mic level display (30Hz timer)
│   │   │   ├── OnScreenSettingsTab.swift                  # Keystrokes, teleprompter, Creator Mode
│   │   │   ├── RecordingSettings.swift                    # @AppStorage backing types + VideoQuality enum
│   │   │   ├── RecordingSettingsTab.swift                 # FPS, quality, mic sensitivity, device pickers
│   │   │   ├── SettingsView.swift                         # TabView shell, 7 tabs
│   │   │   ├── ShortcutsSettingsTab.swift                 # Global hotkey recorder
│   │   │   └── WordTagsSection.swift                      # Editable word list shown as tags
│   │   └── Shared/
│   │       ├── APIKeyInputView.swift                      # OpenAI key field, shared by onboarding and settings
│   │       ├── AsyncThumbnailImage.swift                  # Loads a thumbnail off the main thread
│   │       ├── AudioMixBuilder.swift                      # AVMutableAudioMix for several tracks
│   │       ├── CloudStatusBadgeView.swift                 # Drive status icon on cards and rows
│   │       ├── Color+Hex.swift                            # Color(hex:) for tags
│   │       ├── DurationFormatting.swift                   # Int64 ms → "4:12"
│   │       ├── GlassStyle.swift                           # cloomGlassCapsule / cloomGlassRoundedRect
│   │       ├── LabeledSlider.swift                        # Reusable slider with reset
│   │       ├── LibraryDateFormatting.swift                # "Today, 14:05", "Yesterday", date
│   │       ├── NSScreen+DisplayID.swift                   # displayID and label for a screen
│   │       ├── NotificationService.swift                  # System notifications and their actions
│   │       ├── SharedCIContext.swift                      # Thread-safe singleton CIContext (Metal-backed)
│   │       ├── ThumbnailGenerator.swift                   # Shared thumbnail utility
│   │       ├── ToolbarToggleButton.swift                  # Toggle for floating bars; "on" is filled for tools
│   │       ├── TranscriptGrouping.swift                   # Words → sentences and paragraphs
│   │       ├── UserDefaultsKeys.swift                     # Keys for UserDefaults
│   │       └── VideoMetadataLoader.swift                  # Size and duration of a file
│   └── Resources/
│       ├── Assets.xcassets                        # App icon + menu bar icon
│       ├── Info.plist                             # TCC descriptions, SUFeedURL, SUPublicEDKey, $(GOOGLE_REVERSED_CLIENT_ID)
│       ├── Cloom.entitlements                     # App sandbox + capabilities
│       └── Secrets.xcconfig.example               # Template for Google OAuth build-time variables
│
├── CloomTests/                               # Swift unit tests (360)
│   ├── AIProcessingTrackerTests.swift
│   ├── AITextProcessingTests.swift
│   ├── AppFeatureTests.swift
│   ├── AudioChunkingTests.swift
│   ├── AutoCutSelectionTests.swift
│   ├── BlurRegionTests.swift
│   ├── CacheTests.swift                      # FrameImageCache + ShapeMaskCache eviction behavior
│   ├── CaptionGroupingTests.swift
│   ├── CaptureMathTests.swift
│   ├── CloudTests.swift                      # UploadStatus + GoogleAuthConfig tests
│   ├── CommentSortingTests.swift
│   ├── CreatorModeTests.swift
│   ├── DataModelTests.swift                  # VideoRecord, FolderRecord, TagRecord, EDL, Transcript, Chapter, Bookmark
│   ├── EditedExportTests.swift               # Real exports: blur, cuts, speed, stitched clips, social ratio
│   ├── EditorCompositionTests.swift
│   ├── EDLUndoTests.swift                    # One drag, one undo
│   ├── ExportServiceTests.swift
│   ├── FFIBridgeTests.swift                  # helloFromRust + cloomCoreVersion semver validation
│   ├── FillerWordConfigTests.swift
│   ├── KeystrokeTests.swift
│   ├── LibraryFilterTests.swift              # LibrarySortOrder (7 cases) + TranscriptFilter tests
│   ├── MenuBarHintTests.swift
│   ├── PunchInRewindTests.swift
│   ├── RecordingSafetyTests.swift            # Interrupted, silent and unfinished recordings, library dates
│   ├── RecordingSettingsTests.swift          # VideoQuality enum, RecordingSettings defaults
│   ├── RecordingStateTests.swift
│   ├── ReframeTests.swift
│   ├── SubtitleTimingTests.swift
│   ├── TagSidebarTests.swift
│   ├── TeleprompterTests.swift
│   ├── TestVideo.swift                       # Helper: makes small real videos with sound for the tests
│   ├── TranscriptExportTests.swift
│   ├── TranslationLanguageTests.swift
│   ├── UpdateCheckerTests.swift
│   └── WaveformNoiseFloorTests.swift
│
├── cloom-core/                        # Rust library (Cargo project)
│   ├── Cargo.toml
│   ├── Cargo.lock
│   ├── src/
│   │   ├── lib.rs                     # UniFFI scaffolding + CloomError + hello_from_rust
│   │   ├── runtime.rs                 # Shared Tokio runtime (LazyLock singleton)
│   │   ├── ai/
│   │   │   ├── mod.rs
│   │   │   ├── transcribe.rs         # OpenAI whisper-1 multipart upload
│   │   │   ├── llm.rs               # OpenAI gpt-4o-mini: title/summary/chapters/paragraphs
│   │   │   └── llm_tests.rs         # LLM client tests (extracted from llm.rs)
│   │   └── audio/
│   │       ├── mod.rs
│   │       ├── filler.rs            # Single + multi-word filler detection
│   │       ├── silence.rs           # Symphonia decode + RMS silence detection
│   │       └── silence_tests.rs     # Silence detection tests (extracted from silence.rs)
│   └── tests/
│       └── fixtures/                 # Test data
│           ├── chapters_response.json
│           ├── chat_completion_response.json
│           └── transcription_response.json
│
├── LICENSE                            # MIT license
├── README.md                          # Project description, build instructions
├── libs/
│   └── libcloom_core.a               # Compiled Rust static library (~50 MB)
│
├── build.sh                           # Rust build + UniFFI codegen + copy .a to libs/
├── project.yml                        # xcodegen configuration
├── design/
│   ├── design-system.html             # Tokens and components in use; keep in step with the app
│   └── ux-proposals.html              # Ranked UX proposals with before/after mocks
│
├── scripts/
│   ├── release.sh                     # Local release build (Rust → Xcode → DMG + EdDSA sign)
│   └── generate-appcast.sh            # Generate/update Sparkle appcast.xml
└── .gitignore
```

## Module Summary (207 Swift files, 10 Rust files)

| Module | Swift files | Description |
|--------|-------|-------------|
| AI/ | 5 | AI pipeline, audio extraction, transcripts, API key storage |
| Annotations/ | 14 | Drawing tools, canvas, renderer, click, cursor, zoom and keystroke effects |
| App/ | 14 | App entry, windows, navigation, hotkeys, permissions, onboarding, Features, About, theme |
| Capture/ | 17 | Screen capture, camera, webcam bubble, shapes, adjustments, mic gain |
| Cloud/ | 6 | Google sign-in, Drive upload and resume |
| Compositing/ | 7 | VideoWriter, audio tracks, webcam compositor, segment stitcher |
| Data/ | 10 | SwiftData models |
| Editor/ | 54 | Timeline, edits, stitch, blur, side panel, captions, transcript, export and sharing |
| Library/ | 19 | Grid, list, sidebar, cards, menus, empty states, tags, folders |
| Recording/ | 33 | Coordinator with extensions, bars, alerts, rewind, teleprompter, countdown |
| Settings/ | 11 | 7 tabs, shell, backing types, mic level monitor |
| Shared/ | 17 | Formatting, thumbnails, notifications, shared controls |
| Bridge/ | 1 + generated | Bridging header, UniFFI bindings (gitignored) |

## Critical Files (by importance)

1. `CloomApp/Sources/Recording/RecordingCoordinator.swift` + 7 extensions — Central state machine, heart of the app
2. `CloomApp/Sources/Capture/ScreenCaptureService.swift` + 2 extensions — SCStreamOutput per-frame pipeline
3. `CloomApp/Sources/Compositing/VideoWriter.swift` — AVAssetWriter actor, HEVC encoding
4. `CloomApp/Sources/Compositing/WebcamCompositor.swift` + 2 extensions — Real-time webcam overlay
5. `CloomApp/Sources/Annotations/AnnotationRenderer.swift` — Real-time annotation burn-in
6. `CloomApp/Sources/Data/VideoModel.swift` — SwiftData video record
7. `CloomApp/Sources/Editor/EditorState.swift` + 5 extensions — @Observable editing state
8. `CloomApp/Sources/Editor/EditorContentView.swift` — Main editor UI (in-window)
9. `CloomApp/Sources/Editor/ExportService.swift` + `FrameCompositor.swift` — the one path every export takes
10. `cloom-core/src/lib.rs` — FFI entry point
11. `build.sh` — Glue between Rust and Swift worlds
