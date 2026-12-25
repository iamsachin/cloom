import Foundation

// MARK: - Value-Type Snapshots

struct TranscriptWordSnapshot: Identifiable, Sendable {
    let id = UUID()
    let word: String
    let startMs: Int64
    let endMs: Int64
    let confidence: Float
    let isFillerWord: Bool
    let isParagraphStart: Bool
}

extension TranscriptWordSnapshot {
    init(_ record: TranscriptWordRecord) {
        self.init(
            word: record.word, startMs: record.startMs, endMs: record.endMs, confidence: record.confidence,
            isFillerWord: record.isFillerWord, isParagraphStart: record.isParagraphStart
        )
    }
}

struct ChapterSnapshot: Identifiable {
    let id: String
    let title: String
    let startMs: Int64
}

/// A previewed silence/filler range awaiting Apply. Carries an ID so individual
/// ranges can be selected or deselected before being committed as EDL cuts.
struct PreviewCutRange: Identifiable, Sendable, Equatable {
    let id: UUID
    let startMs: Int64
    let endMs: Int64

    init(id: UUID = UUID(), startMs: Int64, endMs: Int64) {
        self.id = id
        self.startMs = startMs
        self.endMs = endMs
    }
}
