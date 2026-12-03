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
        let body = interval.inclinePercent > 0
            ? "\(durationPhrase) • \(String(format: "%.1f%%", interval.inclinePercent)) incline • \(index + 1) of \(total)"
            : "\(durationPhrase) • Interval \(index + 1) of \(total)"
        Self.scheduleBanner(identifier: notificationIdentifier, title: title, body: body)
    }

    func notifyInclineChange(_ inclinePercent: Double, index: Int, total: Int) {
        guard !isRunningTests else { return }
        let title = String(format: "Set Incline to %.1f%%", inclinePercent)
        let body = "Segment \(index + 1) of \(total)"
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
