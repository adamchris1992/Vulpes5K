import Foundation

@MainActor
@Observable
final class StrengthViewModel {
    let exercises = StrengthExercise.routine
    let totalRounds = 2

    var currentRound: Int = 1
    var currentExerciseIndex: Int = 0
    var isRunning: Bool = false
    var isCompleted: Bool = false
    var currentTime: Date = Date()

    private var anchorDate: Date?
    private var accumulatedElapsed: TimeInterval = 0
    private var switchCueFired = false
    private var tickerTask: Task<Void, Never>?
    private let audioManager: AudioCueManager

    var onCompleted: (() -> Void)?

    init(audioManager: AudioCueManager) {
        self.audioManager = audioManager
    }

    var currentExercise: StrengthExercise {
        exercises[min(max(0, currentExerciseIndex), exercises.count - 1)]
    }

    var elapsedSeconds: TimeInterval {
        let live = (isRunning && anchorDate != nil) ? currentTime.timeIntervalSince(anchorDate!) : 0
        return max(0, accumulatedElapsed + live)
    }

    var remainingSeconds: TimeInterval {
        max(0, Double(currentExercise.durationSeconds) - elapsedSeconds)
    }

    var progress: Double {
        let total = Double(max(1, currentExercise.durationSeconds))
        return min(1.0, max(0.0, elapsedSeconds / total))
    }

    func start() {
        guard !isCompleted else { return }
        let now = Date()
        currentTime = now
        anchorDate = now
        accumulatedElapsed = 0
        isRunning = true
        switchCueFired = false
        audioManager.startBackgroundKeepAlive()
        audioManager.announceStrengthExercise(currentExercise, round: currentRound, totalRounds: totalRounds)
        startTicker()
    }

    func togglePause() {
        let now = Date()
        currentTime = now
        if isRunning {
            if let anchor = anchorDate {
                accumulatedElapsed += now.timeIntervalSince(anchor)
            }
            anchorDate = nil
            isRunning = false
            audioManager.stopBackgroundKeepAlive()
            stopTicker()
        } else {
            anchorDate = now
            isRunning = true
            audioManager.startBackgroundKeepAlive()
            startTicker()
        }
    }

    func skipExercise() {
        advance(at: Date())
    }

    func cancel() {
        isRunning = false
        stopTicker()
        audioManager.deactivateAudioSession()
    }

    func tick(now: Date = Date()) {
        guard isRunning, !isCompleted else { return }
        currentTime = now

        if currentExercise.switchHalfway,
           !switchCueFired,
           elapsedSeconds >= Double(currentExercise.durationSeconds) / 2.0 {
            switchCueFired = true
            audioManager.announceSwitchSides()
        }

        if remainingSeconds <= 0 {
            advance(at: now)
        }
    }

    private func advance(at now: Date) {
        if currentExerciseIndex + 1 < exercises.count {
            currentExerciseIndex += 1
        } else if currentRound < totalRounds {
            currentRound += 1
            currentExerciseIndex = 0
        } else {
            isRunning = false
            isCompleted = true
            stopTicker()
            audioManager.announceCompletion("Strength routine complete.")
            audioManager.deactivateAudioSession()
            onCompleted?()
            return
        }

        accumulatedElapsed = 0
        anchorDate = isRunning ? now : nil
        switchCueFired = false
        audioManager.announceStrengthExercise(currentExercise, round: currentRound, totalRounds: totalRounds)
    }

    private func startTicker() {
        stopTicker()
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard let self else { break }
                self.tick(now: Date())
            }
        }
    }

    private func stopTicker() {
        tickerTask?.cancel()
        tickerTask = nil
    }
}
