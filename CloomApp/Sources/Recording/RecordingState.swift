import Foundation

enum RecordingState: Equatable {
    case idle
    case selectingContent
    case ready
    case countdown(Int)
    case recording(startedAt: Date)
    case paused(startedAt: Date, pausedAt: Date)
    case rewinding(startedAt: Date, pausedAt: Date)
    case stopping

    var isRecording: Bool {
        if case .recording = self { return true }
        return false
    }

    var isPaused: Bool {
        if case .paused = self { return true }
        return false
    }

    var isRewinding: Bool {
        if case .rewinding = self { return true }
        return false
    }

    var isActiveOrPaused: Bool {
        isRecording || isPaused || isRewinding
    }

    /// Seconds recorded so far; stands still while paused.
    func elapsed(at now: Date, minus pausedDuration: TimeInterval) -> TimeInterval {
        switch self {
        case .recording(let startedAt):
            max(0, now.timeIntervalSince(startedAt) - pausedDuration)
        case .paused(let startedAt, let pausedAt), .rewinding(let startedAt, let pausedAt):
            max(0, pausedAt.timeIntervalSince(startedAt) - pausedDuration)
        default: 0
        }
    }

    var isCountingDown: Bool {
        if case .countdown = self { return true }
        return false
    }

    var isIdle: Bool {
        self == .idle
    }

    var isReady: Bool {
        self == .ready
    }

    var isSelectingContent: Bool {
        self == .selectingContent
    }

    var isBusy: Bool {
        !isIdle
    }
}
