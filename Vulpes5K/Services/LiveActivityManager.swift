import ActivityKit
import Foundation
import UIKit

@MainActor
final class LiveActivityManager {
    private var currentActivity: Activity<WorkoutActivityAttributes>?
    private let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    func start(
        week: Int,
        sessionNumber: Int,
        interval: WorkoutInterval,
        index: Int,
        total: Int,
        now: Date = Date()
    ) {
        guard !isRunningTests, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        end()

        let attributes = WorkoutActivityAttributes(week: week, sessionNumber: sessionNumber)
        let state = WorkoutActivityAttributes.ContentState(
            intervalTitle: interval.type.title,
            intervalKind: interval.type.rawValue,
            intervalStartDate: now,
            intervalEndDate: now.addingTimeInterval(TimeInterval(interval.durationSeconds)),
            isPaused: false,
            pausedRemainingSeconds: interval.durationSeconds,
            intervalIndex: index,
            totalIntervals: total
        )

        do {
            currentActivity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: nil),
                pushType: nil
            )
        } catch {
            // Live Activity request failed; continue workout normally
        }
    }

    func update(
        interval: WorkoutInterval,
        index: Int,
        total: Int,
        remainingSeconds: TimeInterval,
        isPaused: Bool,
        now: Date = Date()
    ) {
        guard !isRunningTests, let activity = currentActivity else { return }
        let clampedRemaining = max(0, remainingSeconds)
        let elapsedInInterval = max(0, Double(interval.durationSeconds) - clampedRemaining)
        let state = WorkoutActivityAttributes.ContentState(
            intervalTitle: interval.type.title,
            intervalKind: interval.type.rawValue,
            intervalStartDate: now.addingTimeInterval(-elapsedInInterval),
            intervalEndDate: now.addingTimeInterval(clampedRemaining),
            isPaused: isPaused,
            pausedRemainingSeconds: Int(ceil(clampedRemaining)),
            intervalIndex: index,
            totalIntervals: total
        )
        let staleDate: Date? = isPaused ? nil : state.intervalEndDate.addingTimeInterval(2)
        let bgTask = UIApplication.shared.beginBackgroundTask(withName: "UpdateLiveActivity")
        Task { @MainActor in
            defer {
                if bgTask != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTask)
                }
            }
            await activity.update(.init(state: state, staleDate: staleDate))
        }
    }

    func end() {
        guard !isRunningTests, let activity = currentActivity else { return }
        currentActivity = nil
        Task {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
