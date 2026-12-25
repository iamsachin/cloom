import Testing
@testable import Cloom

@Suite("EDLUndoManager")
@MainActor
struct EDLUndoTests {
    @Test func oneDragIsOneUndoStep() {
        let undo = EDLUndoManager()
        let edl = EditDecisionList(videoID: "v")
        for ms in stride(from: Int64(100), through: 1000, by: 100) {
            undo.recordState(edl, drag: "trimStart")
            edl.trimStartMs = ms
        }
        undo.endDrag()

        #expect(undo.undo(current: edl))
        #expect(edl.trimStartMs == 0)
        #expect(undo.canUndo == false)
        #expect(undo.redo(current: edl))
        #expect(edl.trimStartMs == 1000)
    }

    @Test func twoDragsAreTwoSteps() {
        let undo = EDLUndoManager()
        let edl = EditDecisionList(videoID: "v")
        for ms in [Int64(500), 900] {
            undo.recordState(edl, drag: "trimStart")
            edl.trimStartMs = ms
            undo.endDrag()
        }
        #expect(undo.undo(current: edl))
        #expect(edl.trimStartMs == 500)
    }

    @Test func anEditBetweenDragsStaysASeparateStep() {
        let undo = EDLUndoManager()
        let edl = EditDecisionList(videoID: "v")
        undo.recordState(edl, drag: "trimStart")
        edl.trimStartMs = 500
        undo.recordState(edl)
        edl.speedMultiplier = 2
        undo.recordState(edl, drag: "trimStart")
        edl.trimStartMs = 700

        #expect(undo.undo(current: edl))
        #expect(edl.trimStartMs == 500)
        #expect(undo.undo(current: edl))
        #expect(edl.speedMultiplier == 1)
    }
}
