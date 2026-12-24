import Foundation
import UserNotifications

/// Local daily reminders (work with a free Apple ID — no push server needed).
///
/// Instead of one repeating notification, each habit gets one notification per day
/// for the next 7 days. That lets us skip *today's* reminder when the habit is already
/// done. Everything is rebuilt whenever habits change and whenever the app opens.
final class Reminders: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Reminders()

    /// Set by the app so a tapped notification can open its habit.
    weak var store: HabitStore?

    private let prefix = "habit-"
    private let daysAhead = 7   // 64 pending notifications max on iOS; 7 days x up to 9 habits fits

    /// Asks the user once; returns whether notifications are allowed.
    func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        default:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }

    func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// The previous rebuild. Each rebuild waits for it, so quick taps (+250 ml, +250 ml…) can't
    /// interleave and leave an old "not done yet" reminder behind.
    private var lastRebuild: Task<Void, Never>?

    func reschedule(_ habits: [Habit]) {
        let previous = lastRebuild
        lastRebuild = Task { @MainActor in
            await previous?.value
            await self.rebuild(habits)
        }
    }

    private func rebuild(_ habits: [Habit]) async {
        let center = UNUserNotificationCenter.current()
        let ours = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)

        let cal = Calendar.current
        let now = Date()
        for habit in habits {
            guard let hour = habit.reminderHour else { continue }
            for d in 0..<daysAhead {
                guard let day = cal.date(byAdding: .day, value: d, to: now) else { continue }
                if !habit.isScheduled(on: day) { continue }        // rest day
                if habit.reminderNotNeeded(on: day) { continue }  // goal reached / checked in: stay quiet

                var comps = cal.dateComponents([.year, .month, .day], from: day)
                comps.hour = hour
                comps.minute = habit.reminderMinute ?? 0
                guard let fire = cal.date(from: comps), fire > now else { continue }

                let content = UNMutableNotificationContent()
                content.title = "\(habit.emoji) \(habit.name)"
                content.subtitle = habit.kind.reminderCheer
                switch habit.type {
                case .checkIn:
                    content.body = habit.deadlineText.map { "Check in by \($0) and the streak lives on. Tap when it's done." }
                        ?? "Tap to check in for today. \(habit.kind.title) is cheering you on."
                case .limit:
                    content.body = "Today's limit is \(habit.goal.clean) \(habit.unitLabel(for: habit.goal)). Log anything you have and \(habit.kind.title) keeps count."
                case .count:
                    if d == 0 {
                        let left = max(habit.goal - habit.amount(on: day), 0)
                        content.body = "Just \(left.clean) \(habit.unitLabel(for: left)) to go. One tap and \(habit.kind.title) does a happy wiggle."
                    } else {
                        content.body = "Goal today: \(habit.goal.clean) \(habit.unitLabel(for: habit.goal)). One tap at a time."
                    }
                }
                content.sound = .default
                content.userInfo = ["habitID": habit.id.uuidString]

                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let request = UNNotificationRequest(identifier: Habit.reminderID(habit.id, day: day),
                                                    content: content, trigger: trigger)
                try? await center.add(request)
            }
        }
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// Show the banner even when Blobby is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    /// Tapping a reminder opens that habit.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if let raw = response.notification.request.content.userInfo["habitID"] as? String,
           let id = UUID(uuidString: raw) {
            DispatchQueue.main.async { [weak self] in
                self?.store?.openRequest = id
            }
        }
        completionHandler()
    }
}
