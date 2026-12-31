import AppIntents
import Foundation
import UserNotifications
import WidgetKit

/// The widget's button: logs without opening the app, following the same rules as the app.
struct LogHabitIntent: AppIntent {
    static var title: LocalizedStringResource = "Log habit"
    static var description = IntentDescription("Adds one step to today's progress for a habit, or checks it in.")

    @Parameter(title: "Habit ID")
    var habitID: String

    init() {}

    init(habitID: UUID) {
        self.habitID = habitID.uuidString
    }

    func perform() async throws -> some IntentResult {
        var habits = HabitFile.load()
        if let i = habits.firstIndex(where: { $0.id.uuidString == habitID }), habits[i].widgetLog() {
            HabitFile.save(habits)
            // The app isn't running, so cancel today's reminder here once the habit is done.
            let habit = habits[i]
            let day = habit.type == .checkIn ? habit.checkInDay(for: Date()) : Date()
            let id = Habit.reminderID(habit.id, day: day)
            let center = UNUserNotificationCenter.current()
            if habit.reminderNotNeeded(on: day) {
                center.removePendingNotificationRequests(withIdentifiers: [id])
            } else if let old = await center.pendingNotificationRequests().first(where: { $0.identifier == id }) {
                // Still due: rewrite today's reminder so it says what's left ("1,250 ml to go"),
                // not the amount from when the app last scheduled it.
                let content = (old.content.mutableCopy() as? UNMutableNotificationContent) ?? UNMutableNotificationContent()
                content.body = habit.reminderBody(on: day, isToday: true)
                try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: old.trigger))
            }
        }
        return .result()
    }
}

extension Habit {
    /// What the widget button shows.
    enum WidgetAction { case add, checkIn, done, tooEarly }

    func widgetAction(now: Date = Date()) -> WidgetAction {
        switch type {
        case .count, .limit:
            return finished(at: now) ? .done : .add
        case .checkIn:
            if checked(at: now) { return .done }
            return isTooEarlyToCheckIn(now) ? .tooEarly : .checkIn
        }
    }

    /// Same rules as HabitStore.logStep: check-ins count once, never too early, late ones are noted.
    /// Returns false when nothing changed.
    mutating func widgetLog(now: Date = Date()) -> Bool {
        switch type {
        case .count, .limit:
            let key = Habit.key(now)
            log[key] = (log[key] ?? 0) + step
            return true
        case .checkIn:
            guard !isTooEarlyToCheckIn(now) else { return false }
            let key = Habit.key(checkInDay(for: now))
            guard (log[key] ?? 0) < 1 else { return false }
            log[key] = 1
            if isLate(now) && !lateDays.contains(key) { lateDays.append(key) }
            return true
        }
    }

    /// One short line under the name.
    func widgetStatus(at now: Date) -> String {
        switch type {
        case .count, .limit:
            return "\(amount(on: now).clean) / \(goal.clean) \(unit)"
        case .checkIn:
            if checked(at: now) { return "Done ✓" }
            if let d = deadlineText { return "By \(d)" }
            return "Any time today"
        }
    }
}
