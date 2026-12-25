# Cloom — Bug Fix Log

Chronological record of bugs fixed, with root cause analysis and PR links. Newest first.

---

## Stitched clips were missing from the export
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** Clips added with Stitch could be ordered, but every export contained only the open video.

**Root cause:** `ExportService` always passed an empty clip list to `EditorCompositionBuilder`, and nothing could preview the result.

**Fix:** An export is now a list of `ExportClip` (the open video, then the stitched ones, each with its own trim, cuts, speed and blur). The builder joins them, subtitles follow each clip's own time, and the Stitch panel has Play Result. Covered by real exports in `EditedExportTests`.

---

## Blur could be missing from a shared video
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** A blurred region was visible in the file after "Share…", after choosing a social ratio, or after exporting from the library. After a cut, trim or speed change it appeared at the wrong time.

**Root cause:** Share and library export sent the source file, the social-ratio path used a compositor without blur, and blur times (source time) were compared with composition time.

**Fix:** Every way out goes through `ExportService`, and `FrameCompositor` draws each frame: blur first, then fit, then crop. Times are mapped per clip. The raw file is only sent by "Share Original…".

---

## A recording could be lost without a message
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** If macOS ended the capture, resuming failed, the app quit or crashed, the recording disappeared. The leftover parts were deleted at the next launch.

**Root cause:** The error paths only logged and went back to idle, and `cleanupOrphanedTempFiles` deleted `cloom_segment_*` files.

**Fix:** Failures run the normal stop-and-save path and say what was saved (`RecordingCoordinator+Finish`, `+Alerts`). Quitting asks first. Segments carry a session id, are written in fragments, stay on disk until the recording is in the library, and are offered for recovery at launch.

---

## Unfinished recordings could not be recovered with the microphone off
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** After a crash the leftover file could not be opened if one audio source had delivered no sound.

**Root cause:** `AVAssetWriter` writes no fragments while one of its tracks is still empty.

**Fix:** `AudioTrackWriter` fills gaps with silence, up to half a second behind the video. Covered by `RecordingSafetyTests`.

---

## Sound could be garbled after the microphone format changed
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** Changing the input device during a recording could damage the sound from that point.

**Root cause:** Samples in a new format were appended to a track that was set up for the old one.

**Fix:** `AudioTrackWriter` converts every source to one format, 48 kHz stereo.

---

## Waveform of mono sound was squeezed into the first half
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** The editor waveform of a mono recording ended halfway along the timeline.

**Root cause:** `WaveformGenerator` calculated positions for stereo but read mono samples.

**Fix:** The reader settings now ask for 48 kHz and two channels, whatever the source has.

---

## One drag needed many undos
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** After dragging a trim handle, ⌘Z moved it back a few pixels at a time.

**Root cause:** Each change during the drag pushed its own undo snapshot.

**Fix:** A drag pushes one snapshot when it starts. Covered by `EDLUndoTests`.

---

## "Edits will be applied" shown for unedited videos
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** The share sheet and the re-encode decision treated a new video as edited.

**Root cause:** `hasEdits` counted a trim end equal to the full length as an edit.

**Fix:** The trim end is compared with the duration.

---

## Replacing a video on Google Drive could lose the old one
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** If the new upload failed, the old file and its link were gone.

**Root cause:** The old file was deleted before the new upload.

**Fix:** The old file is deleted only after the new one is up. Not tested against a real Drive account yet.

---

## "Transcribing…" never ended
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** The panel kept spinning with no API key, with auto-transcribe off, or after a failure.

**Root cause:** The state was only cleared on success.

**Fix:** The end of processing always clears it, and the panel shows the reason with Try Again. Recordings without any sound are not sent for transcription.

---

## Deleting could remove videos that were not visible
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** Selected videos stayed selected after changing folder or filter, and files were deleted for good.

**Root cause:** The selection was never cleared, and `removeItem` was used.

**Fix:** The selection is cleared when the list changes, and files go to the Trash. A record stays if its file could not be moved.

---

## Smaller fixes
**Date:** 2026-12-25
**PR:** https://github.com/iamsachin/cloom/pull/72

**Symptom:** "Edit Tag…" opened an empty sheet. Return could discard a recording. Hiding the teleprompter deleted its script. Confirming a rewind started recording at once.

**Root cause:** See the ten small items in `design/ux-proposals.html`.

**Fix:** The sheet gets the tag, Cancel is the default button, the script is kept and offered next time (this reverses the 2026-03-30 entry below), and a rewind returns to paused.

---

## Teleprompter script persists across recordings
**Date:** 2026-03-30

**Symptom:** Starting a new recording shows the previous recording's teleprompter script pre-filled in the script panel, instead of starting empty.

**Root cause:** The script was saved to `UserDefaults` when confirmed but never cleared when the teleprompter was dismissed or the recording ended. `dismissTeleprompter()` (called by `cleanupAnnotations()` at recording stop/discard) only hid the overlay without clearing the stored script.

**Fix:** Added `UserDefaults.standard.removeObject(forKey: .teleprompterScript)` to `dismissTeleprompter()`, so each new recording starts with a clean script panel.

---

## Recording toolbar toggle buttons show inverted state after pause/resume
**Date:** 2026-03-30

**Symptom:** Zoom, annotations, keystroke, teleprompter, click emphasis, and cursor spotlight toggle buttons on the recording toolbar could show the wrong on/off state. Most noticeable after pause/resume (which recreates the toolbar) or when features were toggled via keyboard shortcuts or escape key.

**Root cause:** All 6 feature toggle buttons in `RecordingToolbarContentView` and `ReadyToolbarContentView` had their `@State` bools hardcoded to `false`. When the toolbar was recreated (pause/resume rebuilds the `NSHostingView`), local state reset to `false` regardless of the coordinator's actual feature state. The coordinator and view tracked independent bools that only stayed in sync through simultaneous toggling — any external state change (escape key, cleanup) broke the sync.

**Fix:** Changed all 6 feature `@State` bools from hardcoded `false` to `State(initialValue:)` seeded from the coordinator's current state. Threaded the initial values through `RecordingToolbarPanel.show()`/`showReady()` → content view inits → `RecordingCoordinator+UI` call sites.

---

## Welcome window goes behind other windows after permission dialog
**Date:** 2026-03-28

**Symptom:** Clicking "Allow" on the Camera or Microphone permission dialog causes the "Welcome to Cloom" onboarding window to fall behind other windows (e.g., browser, terminal).

**Root cause:** `AVCaptureDevice.requestAccess(for:)` shows a system dialog that steals app focus. When the dialog dismisses, macOS doesn't automatically restore focus to the Cloom window — focus goes to whatever window was behind it.

**Fix:** Added `bringWindowToFront()` call after `AVCaptureDevice.requestAccess` completes. Uses `NSApp.activate()` + `orderFrontRegardless()` on the onboarding window.

---

## Export quality picker has no effect on unmodified recordings
**Date:** 2026-03-27

**Symptom:** Changing the quality setting (Low/Medium/High) in the export sheet produces identical output files for unmodified recordings.

**Root cause:** `ExportService.exportMP4` had 3 branches. For unmodified recordings (no trim/cut/speed edits), it used `FileManager.copyItem` (passthrough copy) which completely ignored the `quality` parameter. The quality picker only affected exports of edited videos that went through `AVAssetExportSession`.

**Fix:**
1. Added `recordingQuality` field to `VideoRecord` to track what quality each video was recorded at.
2. Changed `ExportService` to only passthrough when export quality matches recording quality — otherwise re-encodes through `AVAssetExportSession` with the selected preset.
3. `EditorExportView` now defaults the quality picker to the recording's actual quality (instead of always `.medium`).

---

## Transcript not appearing in player when opened before transcription completes
**Date:** 2026-03-03
**PR:** [#39](https://github.com/iamsachin/cloom/pull/39)

**Symptom:** Opening the editor/player view while transcription was in progress meant the transcript never appeared — user had to go back to library and re-open the video.

**Root cause:** `EditorState.init` loaded transcript words once from `videoRecord.transcript`. If transcription hadn't completed yet, `transcriptWords` was empty and never updated. Attempts to use `@Observable` `onChange` and `NotificationCenter` `onReceive` failed due to SwiftData cross-context merge timing — `TranscriptPersistenceService` saves in a private `ModelContext`, and the editor's context didn't merge fast enough for reactive approaches.

**Fix:** Added polling in `EditorState` — when init detects AI processing is active for the video, a background task polls every 2 seconds using a fresh `ModelContext` (reads directly from the persistent store). Polling stops once transcript words are found.

---

## Subtitle export fails with "The operation could not be completed"
**Date:** 2026-03-03
**PR:** [#37](https://github.com/iamsachin/cloom/pull/37)

**Symptom:** Exporting with "Include Subtitles" enabled fails on `AVAssetWriter.finishWriting()` with a generic error.

**Root cause:** `makeTx3gFormatDescription()` used raw MP4 box-path binary blobs (`"mdia"/"minf"/"stbl"/"stsd"/"tx3g"`) as `CMFormatDescription` extensions. These are invalid keys — Apple expects named `kCMTextFormatDescription*` constants (`DisplayFlags`, `BackgroundColor`, `DefaultTextBox`, `DefaultStyle`, `FontTable`, etc.).

**Fix:** Rewrote `makeTx3gFormatDescription()` with Apple's named extension keys and `kCMTextFormatType_3GText`. Simplified `ExportService` to 4 clear export paths. Removed debug logging.

---

## Export deadlock and unnecessary video re-encode
**Date:** 2026-03-01
**PR:** [#36](https://github.com/iamsachin/cloom/pull/36)

**Symptom:** Export hangs indefinitely or takes much longer than expected.

**Root cause:** (1) AVAssetWriter deadlocks when tracks are fed sequentially instead of concurrently. (2) Video was being re-encoded during export instead of using passthrough, wasting time and quality.

**Fix:** Fed all AVAssetWriter tracks (video, audio, subtitles) concurrently using `withTaskGroup`. Removed unnecessary video re-encode — passthrough copy for unmodified exports.

---

## Cuts at timeline start silently skipped in buildTimeRanges
**Date:** 2026-03-01
**PR:** [#34](https://github.com/iamsachin/cloom/pull/34)

**Symptom:** Cuts placed at the very start of the timeline (cutStart == currentMs) were ignored during export — the cut region remained in the output video.

**Root cause:** `EditorCompositionBuilder.buildTimeRanges` had `guard cutStart > currentMs` which prevented advancing `currentMs` past cuts that started exactly at the current position.

**Fix:** Changed guard to `guard cutStart >= currentMs` so cuts at the start of the timeline are processed correctly. Discovered by new test coverage.

---

## Passthrough export crash on Drive upload
**Date:** 2026-02-28
**PR:** [#32](https://github.com/iamsachin/cloom/pull/32)

**Symptom:** Uploading to Google Drive crashes when the export used passthrough copy (no edits, no subtitles).

**Root cause:** Passthrough copy used `FileManager.copyItem` to the temp URL, but the upload flow expected the temp file to exist with specific naming. Race condition between copy and upload.

**Fix:** Ensured temp file lifecycle is correct for the Drive upload path.

---

## Long recording stress test failures
**Date:** 2026-02-27
**PR:** [#28](https://github.com/iamsachin/cloom/pull/28)

**Symptom:** Recordings over ~5 minutes showed frame drops, memory growth, and potential crashes.

**Root cause:** Per-frame person segmentation was expensive, no frame throttling, CIContext instances were not shared across the pipeline, and Rust FFI created a new Tokio runtime per call.

**Fix:** Throttled PersonSegmenter to every 5th frame with cached mask. Shared CIContext singleton (Metal-backed). Shared Tokio runtime via `LazyLock`. Added `OSAllocatedUnfairLock` for cross-queue state in ScreenCaptureService.

---

## Chapter timestamps inaccurate and waveform too sparse
**Date:** 2026-02-26
**PR:** [#23](https://github.com/iamsachin/cloom/pull/23)

**Symptom:** Chapter markers were placed at wrong timestamps. Waveform visualization looked empty/sparse for normal speech.

**Root cause:** Chapter timestamps from the LLM were based on transcript word indices rather than actual millisecond times. Waveform noise floor was too aggressive, suppressing normal speech levels.

**Fix:** Fixed chapter timestamp mapping to use actual word start times. Adjusted waveform noise floor sensitivity.

---

## Real-time drawing not rendering during mouse drag
**Date:** 2026-02-26
**PR:** [#22](https://github.com/iamsachin/cloom/pull/22)

**Symptom:** Drawing annotations on screen during recording only appeared after releasing the mouse — no live preview while drawing.

**Root cause:** The drawing overlay was only updating on `mouseUp`, not during `mouseDragged` events.

**Fix:** Added real-time rendering during `mouseDragged` so strokes appear as they are drawn.

---

## Audio export bugs (silent output, missing tracks)
**Date:** 2026-02-25
**PR:** [#19](https://github.com/iamsachin/cloom/pull/19)

**Symptom:** Exported videos had silent audio or missing audio tracks. Multiple audio sources (system + mic) not mixed correctly.

**Root cause:** Multiple audio tracks were not being mixed down to stereo during export. `AVMutableAudioMix` with `AVMutableAudioMixInputParameters` was not being applied.

**Fix:** Added `AVMutableAudioMix` with volume 1.0 input parameters for all audio tracks. Multi-track audio now mixes to stereo on export.

---

## Webcam compositing offset and library toolbar issues
**Date:** 2026-02-25
**PR:** [#17](https://github.com/iamsachin/cloom/pull/17)

**Symptom:** Webcam bubble appeared at wrong position in exported video. Library toolbar buttons misaligned.

**Root cause:** CIImage flip extent issue — `scaleX: -1` shifts CIImage extent to negative coordinates. Wrong extents caused `.composited(over:)` to expand the canvas incorrectly.

**Fix:** Used `scaleX: -scaleFactor` + `translationX: width * scaleFactor` to keep extent at origin.

---

## Waveform invisible and library timestamps wrong
**Date:** 2026-02-25
**PR:** [#16](https://github.com/iamsachin/cloom/pull/16)

**Symptom:** Waveform visualization was invisible for most recordings. Library showed incorrect duration timestamps.

**Root cause:** Waveform noise floor threshold was too high, suppressing all audio below a certain level. Library duration formatting used wrong time conversion.

**Fix:** Adjusted noise floor sensitivity. Fixed duration formatting.

---

## UI bugs in waveform, webcam bubble, and tooltips
**Date:** 2026-02-25
**PR:** [#15](https://github.com/iamsachin/cloom/pull/15)

**Symptom:** Various visual glitches — waveform rendering issues, webcam bubble positioning, broken tooltips.

**Root cause:** Multiple small UI issues accumulated during rapid feature development.

**Fix:** Fixed waveform rendering, webcam bubble layout, and tooltip display.

---

## Content picker fails without Screen Recording TCC permission
**Date:** 2026-02-11
**PR:** [#2](https://github.com/iamsachin/cloom/pull/2)

**Symptom:** Custom window picker using `SCShareableContent` couldn't list other apps' windows.

**Root cause:** `SCShareableContent.current` requires Screen Recording TCC permission. Custom pickers can't enumerate windows without it, and debug builds reset TCC on every rebuild.

**Fix:** Replaced custom ContentPicker with Apple's `SCContentSharingPicker` which handles permissions automatically via the system picker UI.
