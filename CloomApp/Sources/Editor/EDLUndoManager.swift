import Foundation
import SwiftData
import Observation
import os.log

private let logger = Logger(subsystem: "com.cloom.app", category: "EDLUndoManager")

/// Captures the mutable state of an EditDecisionList for undo/redo.
struct EDLState: Equatable {
    let trimStartMs: Int64
    let trimEndMs: Int64
    let cutsJSON: String
    let stitchVideoIDsJSON: String
    let blurRegionsJSON: String
    let speedMultiplier: Double
    let thumbnailTimeMs: Int64

    init(from edl: EditDecisionList) {
        self.trimStartMs = edl.trimStartMs
        self.trimEndMs = edl.trimEndMs
        self.cutsJSON = edl.cutsJSON
        self.stitchVideoIDsJSON = edl.stitchVideoIDsJSON
        self.blurRegionsJSON = edl.blurRegionsJSON
        self.speedMultiplier = edl.speedMultiplier
        self.thumbnailTimeMs = edl.thumbnailTimeMs
    }

    func apply(to edl: EditDecisionList) {
        edl.trimStartMs = trimStartMs
        edl.trimEndMs = trimEndMs
        edl.cutsJSON = cutsJSON
        edl.stitchVideoIDsJSON = stitchVideoIDsJSON
        edl.blurRegionsJSON = blurRegionsJSON
        edl.speedMultiplier = speedMultiplier
        edl.thumbnailTimeMs = thumbnailTimeMs
        edl.updatedAt = .now
    }
}

/// In-memory undo/redo stack for EDL operations.
@Observable
@MainActor
final class EDLUndoManager {
    private var undoStack: [EDLState] = []
    private var redoStack: [EDLState] = []
    @ObservationIgnored private var openDrag: String?
    @ObservationIgnored private let maxHistory = 50

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    /// Call before making a mutation to capture the current state.
    /// - Parameter drag: names what is being dragged. A drag changes the edit many times but is one undo step.
    func recordState(_ edl: EditDecisionList, drag: String? = nil) {
        if let drag, drag == openDrag { return }
        openDrag = drag
        let state = EDLState(from: edl)
        undoStack.append(state)
        if undoStack.count > maxHistory {
            undoStack.removeFirst()
        }
        redoStack.removeAll()
    }

    func endDrag() {
        openDrag = nil
    }

    /// Undo the last operation, returning the state to restore.
    func undo(current edl: EditDecisionList) -> Bool {
        guard let previous = undoStack.popLast() else { return false }
        openDrag = nil
        // Save current state to redo stack
        redoStack.append(EDLState(from: edl))
        previous.apply(to: edl)
        logger.info("Undo applied — \(self.undoStack.count) remaining")
        return true
    }

    /// Redo the last undone operation.
    func redo(current edl: EditDecisionList) -> Bool {
        guard let next = redoStack.popLast() else { return false }
        openDrag = nil
        // Save current state to undo stack
        undoStack.append(EDLState(from: edl))
        next.apply(to: edl)
        logger.info("Redo applied — \(self.redoStack.count) remaining")
        return true
    }

    func clear() {
        undoStack.removeAll()
        redoStack.removeAll()
    }
}
