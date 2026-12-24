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
            if habit.reminderNotNeeded(on: day) {
                UNUserNotificationCenter.current()
                    .removePendingNotificationRequests(withIdentifiers: [Habit.reminderID(habit.id, day: day)])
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
            return finishedToday ? .done : .add
        case .checkIn:
            if checkedToday { return .done }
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
    var widgetStatus: String {
        switch type {
        case .count, .limit:
            return "\(amount().clean) / \(goal.clean) \(unit)"
        case .checkIn:
            if checkedToday { return "Done ✓" }
            if let d = deadlineText { return "By \(d)" }
            return "Any time today"
        }
    }
}
