import Foundation
import UserNotifications

@MainActor
final class NotificationManager {
    private let notificationIdentifier = "vulpes5k.interval"
    private let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    func requestPermissionIfNeeded() {
        guard !isRunningTests else { return }
        Self.requestAuthorization()
    }

    func notifyIntervalTransition(_ interval: WorkoutInterval, index: Int, total: Int) {
        guard !isRunningTests else { return }
        let title = interval.type.title
        let durationPhrase = AudioCueManager.formattedDurationPhrase(seconds: interval.durationSeconds)
        let body = "\(durationPhrase) • Interval \(index + 1) of \(total)"
        Self.scheduleBanner(identifier: notificationIdentifier, title: title, body: body)
    }

    func clearIntervalNotifications() {
        guard !isRunningTests else { return }
        Self.clearBanner(identifier: notificationIdentifier)
    }

    nonisolated private static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
    }

    nonisolated private static func scheduleBanner(identifier: String, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    nonisolated private static func clearBanner(identifier: String) {
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
