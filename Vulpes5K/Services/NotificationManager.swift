import Foundation
import UserNotifications

@MainActor
final class NotificationManager {
    private let center = UNUserNotificationCenter.current()
    private let notificationIdentifier = "vulpes5k.interval"
    private let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    func requestPermissionIfNeeded() {
        guard !isRunningTests else { return }
        Task {
            let settings = await center.notificationSettings()
            if settings.authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert])
            }
        }
    }

    func notifyIntervalTransition(_ interval: WorkoutInterval, index: Int, total: Int) {
        guard !isRunningTests else { return }
        let content = UNMutableNotificationContent()
        content.title = interval.type.title
        let durationPhrase = AudioCueManager.formattedDurationPhrase(seconds: interval.durationSeconds)
        content.body = "\(durationPhrase) • Interval \(index + 1) of \(total)"

        let request = UNNotificationRequest(
            identifier: notificationIdentifier,
            content: content,
            trigger: nil
        )
        center.add(request)
    }

    func clearIntervalNotifications() {
        guard !isRunningTests else { return }
        center.removeDeliveredNotifications(withIdentifiers: [notificationIdentifier])
        center.removePendingNotificationRequests(withIdentifiers: [notificationIdentifier])
    }
}
