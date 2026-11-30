import Foundation
import UserNotifications
import NutriCore

enum PostureReminderManager {
    private static let prefix = "nutripulse.posture."

    private static let messages: [(title: String, body: String)] = [
        ("Разминка для спины (2 мин)", "Встаньте ровно, потянитесь макушкой вверх и сделайте 8 ангелов у стены."),
        ("Проверка осанки", "Проверьте, не завалилось ли одно плечо, опустите плечи вниз и раскройте грудной отдел."),
        ("Пауза для позвоночника", "Сделайте мягкую волну «кошка–корова» или лёгкое вытяжение вверх с глубоким дыханием."),
        ("Разгрузка поясницы", "Потянитесь, пройдитесь 2 минуты и сделайте 8–10 ретракций шеи.")
    ]

    static func apply(_ settings: PostureReminderSettings) async -> Bool {
        let center = UNUserNotificationCenter.current()
        await removeExisting(center: center)

        guard settings.enabled else {
            return true
        }

        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        guard granted else {
            return false
        }

        let startMin = max(0, min(23, settings.startHour)) * 60
        let endMin = max(startMin + 30, min(23 * 60 + 45, settings.endHour * 60))
        let step = max(30, min(180, settings.intervalMinutes))

        var minuteCursor = startMin
        var idx = 0
        while minuteCursor <= endMin && idx < 40 {
            let hour = minuteCursor / 60
            let minute = minuteCursor % 60
            let msg = messages[idx % messages.count]

            let content = UNMutableNotificationContent()
            content.title = msg.title
            content.body = msg.body
            content.sound = .default

            var components = DateComponents()
            components.hour = hour
            components.minute = minute

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let req = UNNotificationRequest(
                identifier: "\(prefix)\(idx)",
                content: content,
                trigger: trigger
            )
            try? await center.add(req)

            minuteCursor += step
            idx += 1
        }
        return true
    }

    static func sendTestNotification() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        guard granted else { return false }

        let content = UNMutableNotificationContent()
        content.title = "Проверка напоминания об осанке"
        content.body = "Уведомления работают! Сделайте 5 глубоких вдохов и раскройте плечи."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let req = UNNotificationRequest(identifier: "\(prefix)test", content: content, trigger: trigger)
        try? await center.add(req)
        return true
    }

    private static func removeExisting(center: UNUserNotificationCenter) async {
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        if !ids.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}
