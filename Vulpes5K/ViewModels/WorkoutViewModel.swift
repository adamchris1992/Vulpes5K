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
    let walkSpeedKph: Double?
    let jogSpeedKph: Double?
    let weightKg: Double?
    let heightCm: Double?
    let userAge: Int?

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
    private var accumulatedSpeedDistanceMeters: Double = 0
    private var accumulatedCaloriesBurned: Double = 0
    private var hasCommittedFinalInterval = false
    private var talkTestFiredForCurrentInterval = false
    private var tickerTask: Task<Void, Never>?

    var currentTime: Date = Date()

    let audioManager: AudioCueManager
    let locationManager: LocationPedometerManager
    let liveActivityManager = LiveActivityManager()
    let notificationManager = NotificationManager()

    var onWorkoutCompleted: (() -> Void)?

    init(
        session: SessionTemplate,
        environment: WorkoutEnvironment,
        finishStyle: FinishStyle,
        walkSpeedKph: Double? = nil,
        jogSpeedKph: Double? = nil,
        weightKg: Double? = nil,
        heightCm: Double? = nil,
        userAge: Int? = nil,
        audioManager: AudioCueManager,
        locationManager: LocationPedometerManager
    ) {
        self.session = session
        self.environment = environment
        self.finishStyle = finishStyle
        self.walkSpeedKph = walkSpeedKph
        self.jogSpeedKph = jogSpeedKph
        self.weightKg = weightKg
        self.heightCm = heightCm
        self.userAge = userAge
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

    var usesConfiguredSpeedDistance: Bool {
        environment == .treadmill && (walkSpeedKph ?? 0) > 0 && (jogSpeedKph ?? 0) > 0
    }

    var liveDistanceMeters: Double {
        if usesConfiguredSpeedDistance {
            let speedMps = (configuredSpeedKph(for: currentInterval.type) ?? 0) * 1000.0 / 3600.0
            return accumulatedSpeedDistanceMeters + speedMps * currentIntervalElapsed
        }
        return locationManager.totalDistanceMeters
    }

    var liveCaloriesBurned: Double {
        let ratePerMin = effectiveKcalPerMinute(for: currentInterval.type)
        return accumulatedCaloriesBurned + ratePerMin * (currentIntervalElapsed / 60.0)
    }

    var livePaceSecondsPerKm: Double? {
        if usesConfiguredSpeedDistance, let kph = configuredSpeedKph(for: currentInterval.type), kph > 0 {
            return 3600.0 / kph
        }
        return locationManager.currentPaceSecondsPerKm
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

        audioManager.startBackgroundKeepAlive()
        locationManager.startTracking(environment: environment, strideCalibrationFactor: strideCalibrationFactor)
        notificationManager.requestPermissionIfNeeded()
        audioManager.announceInterval(currentInterval)
        liveActivityManager.start(
            week: session.week,
            sessionNumber: session.sessionNumber,
            interval: currentInterval,
            index: currentIntervalIndex,
            total: intervals.count,
            now: now
        )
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
        audioManager.stopBackgroundKeepAlive()
        liveActivityManager.update(
            interval: currentInterval,
            index: currentIntervalIndex,
            total: intervals.count,
            remainingSeconds: currentIntervalRemaining,
            isPaused: true,
            now: now
        )
        stopTicker()
    }

    func resume() {
        guard state == .paused else { return }
        let now = Date()
        currentTime = now
        intervalAnchorDate = now
        workoutAnchorDate = now
        state = .running
        audioManager.startBackgroundKeepAlive()
        liveActivityManager.update(
            interval: currentInterval,
            index: currentIntervalIndex,
            total: intervals.count,
            remainingSeconds: currentIntervalRemaining,
            isPaused: false,
            now: now
        )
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
        let elapsed = currentIntervalElapsed
        commitIntervalMetrics(elapsed: elapsed)
        recordJogSegmentIfNeeded(elapsed: Int(elapsed))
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
            liveActivityManager.update(
                interval: currentInterval,
                index: currentIntervalIndex,
                total: intervals.count,
                remainingSeconds: currentIntervalRemaining,
                isPaused: state == .paused,
                now: now
            )
        } else {
            let remaining = Int(ceil(currentIntervalRemaining))
            let elapsed = currentIntervalElapsed
            commitIntervalMetrics(elapsed: elapsed)
            recordJogSegmentIfNeeded(elapsed: Int(elapsed))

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
            liveActivityManager.update(
                interval: currentInterval,
                index: currentIntervalIndex,
                total: intervals.count,
                remainingSeconds: currentIntervalRemaining,
                isPaused: state == .paused,
                now: now
            )
        }
    }

    func endWorkoutEarly() {
        guard state != .completed else { return }
        let elapsed = currentIntervalElapsed
        commitIntervalMetrics(elapsed: elapsed)
        recordJogSegmentIfNeeded(elapsed: Int(elapsed))
        hasCommittedFinalInterval = true
        finishWorkout()
    }

    func handleAppDidBecomeActive() {
        guard state == .running else { return }
        audioManager.startBackgroundKeepAlive()
        tick(now: Date())
    }

    func tick(now: Date = Date()) {
        guard state == .running else { return }
        currentTime = now

        // Check Week 12 5.0 km distance goal
        if session.isDistanceGoal,
           currentInterval.type != .warmUp,
           currentInterval.type != .coolDown,
           liveDistanceMeters >= TrainingCurriculum.goal5KMeters {
            let elapsed = currentIntervalElapsed
            commitIntervalMetrics(elapsed: elapsed)
            recordJogSegmentIfNeeded(elapsed: Int(elapsed))
            hasCommittedFinalInterval = true
            audioManager.announceCompletion("5.0 kilometers reached! Great work.")
            finishWorkout()
            return
        }

        // Advance through any intervals that finished since the last tick (including wake-from-sleep catch-up)
        var advanced = false
        while state == .running && currentIntervalRemaining <= 0 {
            let duration = Double(currentInterval.durationSeconds)
            let excess = max(0, currentIntervalElapsed - duration)
            let intervalEnd = now.addingTimeInterval(-excess)

            commitIntervalMetrics(elapsed: duration)
            recordJogSegmentIfNeeded(elapsed: currentInterval.durationSeconds)
            advanceToNextInterval(at: intervalEnd, announce: false)
            advanced = true
        }

        if advanced && state == .running {
            audioManager.announceInterval(currentInterval)
            notificationManager.notifyIntervalTransition(currentInterval, index: currentIntervalIndex, total: intervals.count)
            liveActivityManager.update(
                interval: currentInterval,
                index: currentIntervalIndex,
                total: intervals.count,
                remainingSeconds: currentIntervalRemaining,
                isPaused: false,
                now: now
            )
        }

        // Halfway Talk Test reminder for intervals >= 2 minutes
        if state == .running,
           currentInterval.durationSeconds >= 120,
           !talkTestFiredForCurrentInterval,
           currentIntervalElapsed >= Double(currentInterval.durationSeconds) / 2.0 {
            talkTestFiredForCurrentInterval = true
            audioManager.announceTalkTest()
        }
    }

    private func advanceToNextInterval(at now: Date, announce: Bool = true) {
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
            hasCommittedFinalInterval = true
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
        if announce {
            audioManager.announceInterval(currentInterval)
            notificationManager.notifyIntervalTransition(currentInterval, index: currentIntervalIndex, total: intervals.count)
            liveActivityManager.update(
                interval: currentInterval,
                index: currentIntervalIndex,
                total: intervals.count,
                remainingSeconds: currentIntervalRemaining,
                isPaused: state == .paused,
                now: now
            )
        }
    }

    private func configuredSpeedKph(for type: IntervalType) -> Double? {
        switch type {
        case .jog:
            guard let speed = jogSpeedKph, speed > 0 else { return nil }
            return speed
        case .warmUp, .walk, .coolDown:
            guard let speed = walkSpeedKph, speed > 0 else { return nil }
            return speed
        }
    }

    private func effectiveKcalPerMinute(for type: IntervalType) -> Double {
        let speedKph: Double
        if let configured = configuredSpeedKph(for: type) {
            speedKph = configured
        } else if environment == .outdoor, let pace = locationManager.currentPaceSecondsPerKm, pace > 0 {
            speedKph = 3600.0 / pace
        } else {
            speedKph = (type == .jog) ? CalorieCalculator.defaultJogSpeedKph : CalorieCalculator.defaultWalkSpeedKph
        }
        return CalorieCalculator.kcalPerMinute(
            intervalType: type,
            speedKph: speedKph,
            weightKg: weightKg,
            heightCm: heightCm,
            age: userAge
        )
    }

    private func commitIntervalMetrics(elapsed: TimeInterval) {
        let clampedElapsed = max(0, elapsed)
        if usesConfiguredSpeedDistance, let kph = configuredSpeedKph(for: currentInterval.type) {
            accumulatedSpeedDistanceMeters += (kph * 1000.0 / 3600.0) * clampedElapsed
        }
        accumulatedCaloriesBurned += effectiveKcalPerMinute(for: currentInterval.type) * (clampedElapsed / 60.0)
    }

    private func recordJogSegmentIfNeeded(elapsed: Int) {
        guard currentInterval.type == .jog else { return }
        jogDurationSeconds += max(0, elapsed)
        if usesConfiguredSpeedDistance, let kph = configuredSpeedKph(for: .jog) {
            jogDistanceMeters += (kph * 1000.0 / 3600.0) * Double(max(0, elapsed))
        } else {
            let deltaDist = max(0, liveDistanceMeters - jogAnchorDistance)
            jogDistanceMeters += deltaDist
            jogAnchorDistance = liveDistanceMeters
        }
    }

    private func finishWorkout() {
        let now = Date()
        currentTime = now
        if !hasCommittedFinalInterval {
            commitIntervalMetrics(elapsed: currentIntervalElapsed)
            hasCommittedFinalInterval = true
        }
        if state == .running, let wAnchor = workoutAnchorDate {
            accumulatedWorkoutElapsed += now.timeIntervalSince(wAnchor)
        }
        accumulatedIntervalElapsed = 0
        intervalAnchorDate = nil
        workoutAnchorDate = nil
        endDate = now
        state = .completed
        stopTicker()
        locationManager.stopTracking()
        audioManager.deactivateAudioSession()
        liveActivityManager.end()
        notificationManager.clearIntervalNotifications()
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
