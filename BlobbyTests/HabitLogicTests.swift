import XCTest
@testable import Blobby

/// Guards the trickiest logic: streaks, rest days, pauses, levels and loading old saved data.
/// Runs on every CI build (see .github/workflows/ios.yml → "Unit tests").
final class HabitLogicTests: XCTestCase {
    private let cal = Calendar.current

    private func day(_ offset: Int) -> Date {
        cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: Date()))!
    }

    private func habit(days: [Int]? = nil) -> Habit {
        Habit(name: "Water", emoji: "💧", color: .ocean, kind: .drop,
              goal: 2000, unit: "ml", step: 250, days: days)
    }

    private func complete(_ h: inout Habit, _ offsets: [Int]) {
        for o in offsets { h.log[Habit.key(day(o))] = h.goal }
    }

    // MARK: Streaks

    func testStreakCountsConsecutiveDaysIncludingToday() {
        var h = habit()
        complete(&h, [0, -1, -2])
        XCTAssertEqual(h.streak, 3)
    }

    func testUnfinishedTodayDoesNotBreakStreak() {
        var h = habit()
        complete(&h, [-1, -2, -3])
        XCTAssertEqual(h.streak, 3)
    }

    func testMissedDayBreaksStreak() {
        var h = habit()
        complete(&h, [-1, -2, -4, -5])
        XCTAssertEqual(h.streak, 2)
        XCTAssertEqual(h.bestStreak, 2)
    }

    func testMissedYesterdayReportsTheRunItEnded() {
        var h = habit()
        complete(&h, [-2, -3, -4])          // 3-day run, then yesterday missed
        XCTAssertEqual(h.brokenRun, 3)
        complete(&h, [0])                   // logging today doesn't change what yesterday ended
        XCTAssertEqual(h.brokenRun, 3)
    }

    func testNoComebackWhenNothingWasLost() {
        var h = habit()
        complete(&h, [-1, -2])              // yesterday done: nothing broken
        XCTAssertNil(h.brokenRun)
        var g = habit()
        complete(&g, [-2])                  // a 1-day run isn't worth a popup
        XCTAssertNil(g.brokenRun)
    }

    func testPartialDayIsNotDone() {
        var h = habit()
        h.log[Habit.key(day(-1))] = 1999
        XCTAssertFalse(h.isDone(on: day(-1)))
        XCTAssertEqual(h.streak, 0)
    }

    func testBestStreakFindsLongestRun() {
        var h = habit()
        complete(&h, [-1, -2, -10, -11, -12, -13, -14])
        XCTAssertEqual(h.bestStreak, 5)
        XCTAssertEqual(h.streak, 2)
    }

    // MARK: Schedule & pause

    func testRestDaysDoNotBreakStreak() {
        let restWeekday = cal.component(.weekday, from: day(-2))
        var h = habit(days: (1...7).filter { $0 != restWeekday })
        complete(&h, [-1, -3, -4])          // day -2 is a rest day
        XCTAssertFalse(h.isScheduled(on: day(-2)))
        XCTAssertEqual(h.streak, 3)
        XCTAssertEqual(h.bestStreak, 3)
    }

    func testPauseAndResumeKeepStreak() {
        var h = habit()
        complete(&h, [-6, -5, -4])
        h.pause(on: day(-3))
        XCTAssertTrue(h.isPaused)
        XCTAssertFalse(h.isScheduled(on: day(-1)))
        h.resume(on: day(0))
        XCTAssertFalse(h.isPaused)
        XCTAssertTrue(h.isScheduled(on: day(0)))
        XCTAssertEqual(h.streak, 3)
    }

    func testWeekStats() {
        var h = habit()
        complete(&h, [0, -1, -3])
        let s = h.weekStats(ending: day(0))
        XCTAssertEqual(s.scheduled, 7)
        XCTAssertEqual(s.done, 3)
    }

    func testScheduleText() {
        XCTAssertEqual(habit().scheduleText, "Every day")
        XCTAssertEqual(habit(days: [2, 3, 4, 5, 6]).scheduleText, "Weekdays")
        XCTAssertEqual(habit(days: [1, 7]).scheduleText, "Weekends")
    }

    // MARK: Levels

    func testAccessoryThresholds() {
        for (days, expected) in [(2, 0), (3, 1), (7, 2), (14, 3), (30, 4)] {
            var h = habit()
            complete(&h, (1...days).map { -$0 })
            XCTAssertEqual(h.unlocked.count, expected, "\(days) days in a row")
            XCTAssertEqual(h.level, expected + 1)
        }
    }

    // MARK: Saved data

    func testDecodesDataSavedByOlderVersions() throws {
        let json = #"[{"name":"Walk","emoji":"👟","color":1,"goal":8000,"unit":"steps","step":1000}]"#
        let habits = try JSONDecoder().decode([Habit].self, from: Data(json.utf8))
        let h = try XCTUnwrap(habits.first)
        XCTAssertEqual(h.kind, .flame)          // suggested from the name/emoji
        XCTAssertNil(h.days)
        XCTAssertFalse(h.isPaused)
        XCTAssertTrue(h.log.isEmpty)
        XCTAssertNil(h.reminderHour)
    }

    func testEncodeDecodeRoundTrip() throws {
        var h = habit(days: [2, 4, 6])
        h.reminderHour = 18
        h.reminderMinute = 30
        complete(&h, [-1])
        h.pause()
        let data = try JSONEncoder().encode([h])
        let back = try JSONDecoder().decode([Habit].self, from: data)
        XCTAssertEqual(back.first, h)
    }

    func testUnitLabelSingular() {
        let h = Habit(name: "Fruit", emoji: "🍎", color: .coral, goal: 3, unit: "servings", step: 1)
        XCTAssertEqual(h.unitLabel(for: 1), "serving")
        XCTAssertEqual(h.unitLabel(for: 2), "servings")
    }

    // MARK: Habit types (v0.10)

    private func time(_ dayOffset: Int, _ h: Int, _ m: Int) -> Date {
        cal.date(bySettingHour: h, minute: m, second: 0, of: day(dayOffset))!
    }

    func testCheckInMorningDeadline() {
        let h = Habit(name: "Wake up early", emoji: "🌅", color: .sunny, goal: 1, unit: "days", step: 1,
                      type: .checkIn, deadlineHour: 6, deadlineMinute: 30)
        XCTAssertFalse(h.isLate(time(0, 6, 0)))
        XCTAssertFalse(h.isLate(time(0, 6, 30)))
        XCTAssertTrue(h.isLate(time(0, 7, 0)))
        // morning habits never move to the previous day
        XCTAssertTrue(cal.isDate(h.checkInDay(for: time(0, 3, 0)), inSameDayAs: day(0)))
    }

    func testCheckInBedtimeAfterMidnightCountsForLastNightAndIsLate() {
        let h = Habit(name: "Sleep by 11", emoji: "🌙", color: .grape, goal: 1, unit: "days", step: 1,
                      type: .checkIn, deadlineHour: 23, deadlineMinute: 0)
        XCTAssertFalse(h.isLate(time(0, 22, 30)))
        XCTAssertTrue(h.isLate(time(0, 23, 30)))
        XCTAssertTrue(h.isLate(time(0, 0, 30)))
        XCTAssertTrue(cal.isDate(h.checkInDay(for: time(0, 0, 30)), inSameDayAs: day(-1)))
        XCTAssertTrue(cal.isDate(h.checkInDay(for: time(0, 22, 30)), inSameDayAs: day(0)))
    }

    func testBedtimeCountdownAfterMidnightSaysMissedLastNight() {
        let sleep = Habit(name: "Sleep by 11", emoji: "🌙", color: .grape, goal: 1, unit: "days", step: 1,
                          type: .checkIn, deadlineHour: 23, deadlineMinute: 0)
        XCTAssertEqual(sleep.countdownText(now: time(0, 1, 58)), "Missed last night")
        let wake = Habit(name: "Wake up early", emoji: "🌅", color: .sunny, goal: 1, unit: "days", step: 1,
                         type: .checkIn, deadlineHour: 6, deadlineMinute: 45)
        XCTAssertEqual(wake.countdownText(now: time(0, 8, 0)), "Deadline passed today")
    }

    func testNightGreetingHasOneComma() {
        let late = Calendar.current.date(bySettingHour: 1, minute: 58, second: 0, of: Date())!
        XCTAssertEqual(Profile.greeting("Tejas", at: late), "Up late, Tejas?")
        XCTAssertEqual(Profile.greeting("", at: late), "Hello, night owl")
    }

    func testCheckInWindowCatchesTooEarlyTaps() {
        let bed = Habit(name: "Sleep by 11", emoji: "🌙", color: .grape, goal: 1, unit: "days", step: 1,
                        type: .checkIn, deadlineHour: 23, deadlineMinute: 0)
        XCTAssertTrue(bed.isTooEarlyToCheckIn(time(0, 12, 0)))    // noon: far too early
        XCTAssertFalse(bed.isTooEarlyToCheckIn(time(0, 18, 30)))  // window opens 6 pm
        XCTAssertFalse(bed.isTooEarlyToCheckIn(time(0, 0, 30)))   // after midnight = last night
        let wake = Habit(name: "Wake up early", emoji: "🌅", color: .sunny, goal: 1, unit: "days", step: 1,
                         type: .checkIn, deadlineHour: 6, deadlineMinute: 30)
        XCTAssertTrue(wake.isTooEarlyToCheckIn(time(0, 1, 0)))    // 1 am isn't waking up
        XCTAssertFalse(wake.isTooEarlyToCheckIn(time(0, 3, 0)))   // window opens 2:30
        XCTAssertFalse(wake.isTooEarlyToCheckIn(time(0, 9, 0)))   // late, not early
    }

    func testLateCheckInDoesNotCountForStreak() {
        var h = Habit(name: "Wake", emoji: "🌅", color: .sunny, goal: 1, unit: "days", step: 1,
                      type: .checkIn, deadlineHour: 6, deadlineMinute: 30)
        for o in [-1, -2, -3] { h.log[Habit.key(day(o))] = 1 }
        h.lateDays = [Habit.key(day(-2))]
        XCTAssertTrue(h.isDone(on: day(-1)))
        XCTAssertFalse(h.isDone(on: day(-2)))
        XCTAssertEqual(h.streak, 1)
        XCTAssertEqual(h.progress(on: day(-2)), 1)   // still logged, buddy still filled
    }

    func testLimitJudgesFinishedDaysOnly() {
        var h = Habit(name: "Less phone", emoji: "📵", color: .coral, goal: 120, unit: "min", step: 15,
                      type: .limit, createdKey: Habit.key(day(-5)))
        h.log[Habit.key(day(-1))] = 60     // under
        h.log[Habit.key(day(-2))] = 200    // over
        // day -3: nothing logged = stayed under
        h.log[Habit.key(day(0))] = 30
        XCTAssertTrue(h.isDone(on: day(-1)))
        XCTAssertFalse(h.isDone(on: day(-2)))
        XCTAssertTrue(h.isDone(on: day(-3)))
        XCTAssertFalse(h.isDone(on: day(0)))       // today isn't over yet
        XCTAssertFalse(h.isDone(on: day(-8)))      // before the habit existed
        XCTAssertEqual(h.streak, 1)
        XCTAssertTrue(h.goodToday)
        XCTAssertEqual(h.progress(), 0.75, accuracy: 0.001)   // buddy drains as the limit is used
        h.log[Habit.key(day(0))] = 150
        XCTAssertTrue(h.isOver())
        XCTAssertFalse(h.goodToday)
    }

    func testOldSavedHabitsDecodeAsCountType() throws {
        let json = #"[{"id":"7B0E2B1C-5A55-4C55-9D0B-2D8A2D9C1A11","name":"Water","goal":2000,"step":250,"log":{}}]"#
        let decoded = try JSONDecoder().decode([Habit].self, from: Data(json.utf8))
        XCTAssertEqual(decoded.first?.type, .count)
        XCTAssertNil(decoded.first?.deadlineHour)
    }

    // MARK: Reminders go quiet once done (1.0.1)

    func testReminderSkippedOnceCountGoalReached() {
        var h = Habit(name: "Water", emoji: "💧", color: .ocean, goal: 2000, unit: "ml", step: 250)
        XCTAssertFalse(h.reminderNotNeeded(on: day(0)))
        h.log[Habit.key(day(0))] = 2000
        XCTAssertTrue(h.reminderNotNeeded(on: day(0)))
        XCTAssertFalse(h.reminderNotNeeded(on: day(1)))
    }

    func testReminderSkippedAfterLateCheckIn() {
        var h = Habit(name: "Wake up early", emoji: "🌅", color: .sunny, goal: 1, unit: "days", step: 1,
                      type: .checkIn, deadlineHour: 6, deadlineMinute: 30)
        let key = Habit.key(day(0))
        h.log[key] = 1
        h.lateDays.append(key)
        XCTAssertTrue(h.reminderNotNeeded(on: day(0)))
    }

    func testReminderIDIsPerDay() {
        let id = UUID()
        XCTAssertNotEqual(Habit.reminderID(id, day: day(0)), Habit.reminderID(id, day: day(1)))
        XCTAssertTrue(Habit.reminderID(id, day: day(0)).hasPrefix("habit-"))
    }

    // MARK: Reminder text and widget day (1.0.2)

    func testTodayReminderSaysWhatIsLeft() {
        var h = Habit(name: "Water", emoji: "💧", color: .ocean, goal: 3000, unit: "ml", step: 250)
        h.log[Habit.key(day(0))] = 1750
        let body = h.reminderBody(on: day(0), isToday: true)
        XCTAssertTrue(body.contains("1,250") || body.contains("1250"), body)
        XCTAssertFalse(body.contains("3,000") || body.contains("3000"), body)
    }

    func testWidgetShowsTheEntryDayNotYesterday() {
        var h = Habit(name: "Water", emoji: "💧", color: .ocean, goal: 3000, unit: "ml", step: 250)
        h.log[Habit.key(day(-1))] = 1750
        let morning = day(0).addingTimeInterval(6 * 3600)
        XCTAssertTrue(h.widgetStatus(at: morning).hasPrefix("0 "), h.widgetStatus(at: morning))
        XCTAssertTrue(h.widgetStatus(at: day(-1).addingTimeInterval(20 * 3600)).hasPrefix("1"))
        XCTAssertEqual(h.barProgress(at: morning), 0)
    }
}
