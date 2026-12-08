import SwiftUI
import WidgetKit

struct HabitEntry: TimelineEntry {
    let date: Date
    let habits: [Habit]
}

struct HabitProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitEntry {
        HabitEntry(date: Date(), habits: HabitProvider.placeholderHabits)
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitEntry) -> Void) {
        let habits = HabitFile.load()
        completion(HabitEntry(date: Date(), habits: habits.isEmpty && context.isPreview ? HabitProvider.placeholderHabits : habits))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitEntry>) -> Void) {
        let entry = HabitEntry(date: Date(), habits: HabitFile.load())
        // Refresh at the next hour (check-in windows open, deadlines pass) and at midnight for a fresh day.
        // Logging from the app or the widget refreshes it immediately.
        let cal = Calendar.current
        let tomorrow = cal.startOfDay(for: Date().addingTimeInterval(24 * 60 * 60))
        let nextHour = cal.nextDate(after: Date(), matching: DateComponents(minute: 0), matchingPolicy: .nextTime) ?? tomorrow
        completion(Timeline(entries: [entry], policy: .after(min(nextHour, tomorrow))))
    }

    /// Shown in the widget gallery before the user has any habits.
    static var placeholderHabits: [Habit] {
        let today = Habit.key(Date())
        return [
            Habit(name: "Drink water", emoji: "💧", color: .ocean, kind: .drop, goal: 2000, unit: "ml", step: 250, log: [today: 1250]),
            Habit(name: "Walk", emoji: "👟", color: .mint, kind: .flame, goal: 8000, unit: "steps", step: 1000, log: [today: 5000]),
            Habit(name: "Read", emoji: "📖", color: .grape, kind: .sprout, goal: 20, unit: "pages", step: 5, log: [today: 10]),
        ]
    }
}

struct BlobbyWidget: Widget {
    let kind = "BlobbyWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HabitProvider()) { entry in
            BlobbyWidgetView(allHabits: entry.habits)
                .containerBackground(Paper.color, for: .widget)
        }
        .configurationDisplayName("Blobby")
        .description("Your habit buddies filling up. Tap + to log without opening the app.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct BlobbyWidgetBundle: WidgetBundle {
    var body: some Widget {
        BlobbyWidget()
    }
}
