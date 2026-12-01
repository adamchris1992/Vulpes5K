import Foundation
import SwiftUI

enum WorkoutPhaseState: Sendable {
    case ready
    case running
    case paused
    case completed
}

@MainActor
@Observable
final class WorkoutViewModel {
    let session: SessionTemplate
    let environment: WorkoutEnvironment
    let finishStyle: FinishStyle

    var intervals: [WorkoutInterval]
    var currentIntervalIndex: Int = 0
    var state: WorkoutPhaseState = .ready
    var startDate: Date = Date()
    var endDate: Date?

    // Date-delta timing state
    private var intervalAnchorDate: Date?
    private var accumulatedIntervalElapsed: TimeInterval = 0
    private var workoutAnchorDate: Date?
    private var accumulatedWorkoutElapsed: TimeInterval = 0

    private var jogAnchorDistance: Double = 0
    private(set) var jogDurationSeconds: Int = 0
    private(set) var jogDistanceMeters: Double = 0
    private var talkTestFiredForCurrentInterval = false
    private var tickerTask: Task<Void, Never>?

    var currentTime: Date = Date()

    let audioManager: AudioCueManager
    let locationManager: LocationPedometerManager

    var onWorkoutCompleted: (() -> Void)?

    init(
        session: SessionTemplate,
        environment: WorkoutEnvironment,
        finishStyle: FinishStyle,
        audioManager: AudioCueManager,
        locationManager: LocationPedometerManager
    ) {
        self.session = session
        self.environment = environment
        self.finishStyle = finishStyle
        self.intervals = session.intervals
        self.audioManager = audioManager
        self.locationManager = locationManager

        self.audioManager.onInterruptionBegan = { [weak self] in
            self?.pause()
        }
    }

    var currentInterval: WorkoutInterval {
        let safeIndex = min(max(0, currentIntervalIndex), max(0, intervals.count - 1))
        return intervals[safeIndex]
    }

    var currentIntervalElapsed: TimeInterval {
        let live: TimeInterval
        if state == .running, let anchor = intervalAnchorDate {
            live = currentTime.timeIntervalSince(anchor)
        } else {
            live = 0
        }
        return max(0, accumulatedIntervalElapsed + live)
    }

    var currentIntervalRemaining: TimeInterval {
        max(0, Double(currentInterval.durationSeconds) - currentIntervalElapsed)
    }

    var currentIntervalProgress: Double {
        let total = Double(max(1, currentInterval.durationSeconds))
        return min(1.0, max(0.0, currentIntervalElapsed / total))
    }

    var totalElapsedSeconds: TimeInterval {
        let live: TimeInterval
        if state == .running, let anchor = workoutAnchorDate {
            live = currentTime.timeIntervalSince(anchor)
        } else {
            live = 0
        }
        return max(0, accumulatedWorkoutElapsed + live)
    }

    var totalRemainingSeconds: TimeInterval {
        let remainingAfterCurrent = intervals.dropFirst(currentIntervalIndex + 1).reduce(0) { $0 + $1.durationSeconds }
        return currentIntervalRemaining + Double(remainingAfterCurrent)
    }

    var liveDistanceMeters: Double {
        locationManager.totalDistanceMeters
    }

    var livePaceSecondsPerKm: Double? {
        locationManager.currentPaceSecondsPerKm
    }

    func start(strideCalibrationFactor: Double) {
        guard state == .ready else { return }
        let now = Date()
        startDate = now
        currentTime = now
        intervalAnchorDate = now
        workoutAnchorDate = now
        accumulatedIntervalElapsed = 0
        accumulatedWorkoutElapsed = 0
        state = .running

        audioManager.configureAudioSession()
        locationManager.startTracking(environment: environment, strideCalibrationFactor: strideCalibrationFactor)
        audioManager.announceInterval(currentInterval)
        if currentInterval.type == .jog {
            jogAnchorDistance = liveDistanceMeters
        }
        startTicker()
    }

    func pause() {
        guard state == .running else { return }
        let now = Date()
        currentTime = now
        if let anchor = intervalAnchorDate {
            accumulatedIntervalElapsed += now.timeIntervalSince(anchor)
        }
        if let wAnchor = workoutAnchorDate {
            accumulatedWorkoutElapsed += now.timeIntervalSince(wAnchor)
        }
        intervalAnchorDate = nil
        workoutAnchorDate = nil
        state = .paused
        stopTicker()
    }

    func resume() {
        guard state == .paused else { return }
        let now = Date()
        currentTime = now
        intervalAnchorDate = now
        workoutAnchorDate = now
        state = .running
        audioManager.configureAudioSession()
        startTicker()
    }

    func togglePauseResume() {
        switch state {
        case .running: pause()
        case .paused: resume()
        case .ready, .completed: break
        }
    }

    func skipInterval() {
        guard state == .running || state == .paused else { return }
        recordJogSegmentIfNeeded(elapsed: Int(currentIntervalElapsed))
        advanceToNextInterval(at: Date())
    }

    func insertThirtySecondWalk() {
        guard state == .running || state == .paused else { return }
        let now = Date()
        currentTime = now

        if currentInterval.type == .walk {
            let updated = WorkoutInterval(
                id: currentInterval.id,
                type: .walk,
                durationSeconds: currentInterval.durationSeconds + 30
            )
            intervals[currentIntervalIndex] = updated
        } else {
            let remaining = Int(ceil(currentIntervalRemaining))
            recordJogSegmentIfNeeded(elapsed: Int(currentIntervalElapsed))

            var newEntries: [WorkoutInterval] = [
                WorkoutInterval(type: .walk, durationSeconds: 30)
            ]
            if remaining > 5 {
                newEntries.append(WorkoutInterval(type: currentInterval.type, durationSeconds: remaining))
            }
            intervals.replaceSubrange(currentIntervalIndex...currentIntervalIndex, with: newEntries)
            accumulatedIntervalElapsed = 0
            intervalAnchorDate = (state == .running) ? now : nil
            talkTestFiredForCurrentInterval = false
            audioManager.announceInterval(currentInterval)
        }
    }

    func endWorkoutEarly() {
        guard state != .completed else { return }
        recordJogSegmentIfNeeded(elapsed: Int(currentIntervalElapsed))
        finishWorkout()
    }

    func tick(now: Date = Date()) {
        guard state == .running else { return }
        currentTime = now

        // Check Week 12 5.0 km distance goal
        if session.isDistanceGoal,
           currentInterval.type != .warmUp,
           currentInterval.type != .coolDown,
           liveDistanceMeters >= TrainingCurriculum.goal5KMeters {
            recordJogSegmentIfNeeded(elapsed: Int(currentIntervalElapsed))
            audioManager.announceCompletion("5.0 kilometers reached! Great work.")
            finishWorkout()
            return
        }

        // Halfway Talk Test reminder for intervals >= 2 minutes
        if currentInterval.durationSeconds >= 120,
           !talkTestFiredForCurrentInterval,
           currentIntervalElapsed >= Double(currentInterval.durationSeconds) / 2.0 {
            talkTestFiredForCurrentInterval = true
            audioManager.announceTalkTest()
        }

        if currentIntervalRemaining <= 0 {
            recordJogSegmentIfNeeded(elapsed: currentInterval.durationSeconds)
            advanceToNextInterval(at: now)
        }
    }

    private func advanceToNextInterval(at now: Date) {
        let nextIndex = currentIntervalIndex + 1

        // If Week 12 open-ended 5K hasn't hit 5.0 km yet and we're about to hit cool-down, append more intervals
        if session.isDistanceGoal,
           nextIndex < intervals.count,
           intervals[nextIndex].type == .coolDown,
           liveDistanceMeters < TrainingCurriculum.goal5KMeters {
            let extra: [WorkoutInterval] = finishStyle == .galloway
                ? [WorkoutInterval(type: .jog, durationSeconds: 9 * 60), WorkoutInterval(type: .walk, durationSeconds: 60)]
                : [WorkoutInterval(type: .jog, durationSeconds: 15 * 60)]
            intervals.insert(contentsOf: extra, at: nextIndex)
        }

        if nextIndex >= intervals.count {
            audioManager.announceCompletion("Workout complete. Great job today.")
            finishWorkout()
            return
        }

        currentIntervalIndex = nextIndex
        accumulatedIntervalElapsed = 0
        intervalAnchorDate = (state == .running) ? now : nil
        talkTestFiredForCurrentInterval = false

        if currentInterval.type == .jog {
            jogAnchorDistance = liveDistanceMeters
        }
        audioManager.announceInterval(currentInterval)
    }

    private func recordJogSegmentIfNeeded(elapsed: Int) {
        guard currentInterval.type == .jog else { return }
        jogDurationSeconds += max(0, elapsed)
        let deltaDist = max(0, liveDistanceMeters - jogAnchorDistance)
        jogDistanceMeters += deltaDist
        jogAnchorDistance = liveDistanceMeters
    }

    private func finishWorkout() {
        let now = Date()
        currentTime = now
        if state == .running, let wAnchor = workoutAnchorDate {
            accumulatedWorkoutElapsed += now.timeIntervalSince(wAnchor)
        }
        intervalAnchorDate = nil
        workoutAnchorDate = nil
        endDate = now
        state = .completed
        stopTicker()
        locationManager.stopTracking()
        audioManager.deactivateAudioSession()
        onWorkoutCompleted?()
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
