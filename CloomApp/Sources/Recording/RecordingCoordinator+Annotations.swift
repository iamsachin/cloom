import AppKit

// MARK: - Annotation Canvas & Toolbar

extension RecordingCoordinator {

    /// The ready bar can switch effects on before capture creates anything, so they share one store.
    @discardableResult
    func ensureAnnotationStore() -> AnnotationStore {
        if let annotationStore { return annotationStore }
        let store = AnnotationStore()
        annotationStore = store
        annotationRenderer = AnnotationRenderer(store: store)
        return store
    }

    func showAnnotationCanvas() {
        let store = ensureAnnotationStore()
        guard let screen = NSScreen.main else { return }

        if annotationCanvas == nil {
            annotationCanvas = AnnotationCanvasWindow()
        }
        annotationCanvas?.onEscape = { [weak self] in
            self?.annotationsEnabled = false
            self?.hideAnnotationCanvas()
        }
        annotationCanvas?.isDrawingEnabled = true
        annotationCanvas?.show(covering: screen, store: store)
    }

    func hideAnnotationCanvas() {
        annotationCanvas?.isDrawingEnabled = false
    }

    func cleanupAnnotations() {
        annotationsEnabled = false
        clickEmphasisEnabled = false
        cursorSpotlightEnabled = false
        zoomEnabled = false
        keystrokeEnabled = false
        keystrokeMonitor?.stop()
        keystrokeMonitor = nil
        keystrokeOverlay?.dismiss()
        keystrokeOverlay = nil
        dismissTeleprompter()
        teleprompterOverlay = nil
        annotationCanvas?.dismiss()
        annotationCanvas = nil
        annotationToolbar?.dismiss()
        annotationToolbar = nil
        clickEmphasisMonitor?.stop()
        clickEmphasisMonitor = nil
        cursorSpotlightMonitor?.stop()
        cursorSpotlightMonitor = nil
        zoomClickMonitor?.stop()
        zoomClickMonitor = nil
        annotationStore = nil
        annotationRenderer = nil
    }
}
