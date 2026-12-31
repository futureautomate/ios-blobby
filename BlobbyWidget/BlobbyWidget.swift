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
        // One entry per hour for the next day: check-in windows open, deadlines pass, and at midnight
        // the widget switches to the new day on its own, even if iOS reloads the timeline late
        // (it used to keep showing yesterday's progress until the next reload).
        // Logging from the app or the widget reloads it immediately.
        let habits = HabitFile.load()
        let cal = Calendar.current
        let now = Date()
        var entries = [HabitEntry(date: now, habits: habits)]
        var next = now
        for _ in 0..<24 {
            guard let hour = cal.nextDate(after: next, matching: DateComponents(minute: 0), matchingPolicy: .nextTime) else { break }
            entries.append(HabitEntry(date: hour, habits: habits))
            next = hour
        }
        completion(Timeline(entries: entries, policy: .atEnd))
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
            BlobbyWidgetView(allHabits: entry.habits, now: entry.date)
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
