import SwiftUI

// MARK: - Undo toast

/// "+250 ml · Drink water   [Undo]" for a few seconds after every + tap.
struct UndoToast: View {
    @EnvironmentObject var store: HabitStore

    var body: some View {
        VStack {
            Spacer()
            if let event = store.lastLog {
                HStack(spacing: 12) {
                    Text(event.text)
                        .font(.cartoon(15, .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { store.undo(event) }
                    } label: {
                        Text("Undo")
                            .font(.cartoon(15))
                            .foregroundStyle(Ink.color)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(HabitColor.sunny.main))
                    }
                    .buttonStyle(BouncyButtonStyle())
                }
                .padding(.leading, 18)
                .padding(.trailing, 8)
                .padding(.vertical, 8)
                .background(Capsule().fill(Ink.color))
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(event.id)
                .task(id: event.id) {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    if store.lastLog?.id == event.id {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { store.lastLog = nil }
                    }
                }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: store.lastLog)
    }
}

// MARK: - Weekly recap

/// A report card for the last 7 days (shown Sunday evening / Monday, or from Settings).
struct WeeklyRecapView: View {
    @EnvironmentObject var store: HabitStore
    @Environment(\.dismiss) private var dismiss

    enum Mode: String, CaseIterable { case week = "Week", month = "Month" }
    @State private var mode: Mode = .week
    /// 0 = latest week/month, 1 = the one before, ...
    @State private var offset = 0

    private let cal = Calendar.current

    /// Latest week = the last 7 days including today (today's habits count once they're done).
    private var latestWeekEnd: Date { Date() }

    private var range: (start: Date, end: Date) {
        switch mode {
        case .week:
            let end = cal.date(byAdding: .day, value: -7 * offset, to: latestWeekEnd) ?? latestWeekEnd
            return (cal.date(byAdding: .day, value: -6, to: end) ?? end, end)
        case .month:
            let thisMonth = cal.date(from: cal.dateComponents([.year, .month], from: Date())) ?? Date()
            let start = cal.date(byAdding: .month, value: -offset, to: thisMonth) ?? thisMonth
            let end = cal.date(byAdding: DateComponents(month: 1, day: -1), to: start) ?? start
            return (start, end)
        }
    }

    /// Earliest day with any log, so we know how far back the ‹ arrow can go.
    private var earliest: Date? { store.habits.compactMap(\.firstLogDay).min() }

    private var canGoBack: Bool {
        guard let e = earliest else { return false }
        return range.start > cal.startOfDay(for: e)
    }

    /// Report numbers are computed once per period and reused; recomputing them on every
    /// redraw (scrolling, springs) made the sheet stutter.
    @State private var cache = ReportCache()

    private var cacheKey: String {
        let logs = store.habits.reduce(0) { $0 + $1.log.count + $1.lateDays.count }
        return "\(mode)-\(offset)-\(store.habits.count)-\(logs)-\(Habit.key(Date()))"
    }

    private var stats: [(habit: Habit, done: Int, scheduled: Int, amount: Double)] {
        if cache.key == cacheKey, let rows = cache.rows { return rows }
        let rows = computeStats()
        cache.key = cacheKey
        cache.rows = rows
        cache.previous = nil
        cache.perfect = nil
        return rows
    }

    private func computeStats() -> [(habit: Habit, done: Int, scheduled: Int, amount: Double)] {
        let r = range
        return store.habits.compactMap { h in
            let s = h.stats(from: r.start, to: r.end)
            // Latest week keeps the old rule (active habits); older periods show anything that had days.
            if offset == 0 && mode == .week && h.isPaused { return nil }
            if offset > 0 || mode == .month, s.scheduled == 0 && s.amount == 0 { return nil }
            return (h, s.done, s.scheduled, s.amount)
        }
    }

    private var totalDone: Int { stats.reduce(0) { $0 + $1.done } }
    private var totalScheduled: Int { stats.reduce(0) { $0 + $1.scheduled } }

    private var star: Habit? {
        stats.filter { $0.scheduled > 0 && $0.done > 0 }
            .max { Double($0.done) / Double($0.scheduled) < Double($1.done) / Double($1.scheduled) }?
            .habit
    }

    private var title: String {
        switch mode {
        case .week: return offset == 0 ? "Last 7 days" : (offset == 1 ? "The 7 days before" : "\(offset) weeks back")
        case .month: return range.start.formatted(.dateTime.month(.wide).year())
        }
    }

    private var subtitle: String {
        let r = range
        switch mode {
        case .week: return "\(r.start.formatted(.dateTime.day().month())) – \(r.end.formatted(.dateTime.day().month()))"
        case .month: return offset == 0 ? "This month so far" : "Whole month"
        }
    }

    var body: some View {
        ZStack {
            Paper.color.ignoresSafeArea()
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 18) {
                    HStack {
                        Text("Reports")
                            .font(.cartoon(30))
                            .foregroundStyle(Ink.text)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 16, weight: .black))
                                .foregroundStyle(Ink.text)
                                .frame(width: 42, height: 42)
                                .background(Circle().fill(Card.color))
                                .overlay(Circle().stroke(Ink.color, lineWidth: 2.5))
                        }
                        .buttonStyle(BouncyButtonStyle())
                        .accessibilityLabel("Close")
                    }

                    modePicker
                    periodBar

                    summaryCard

                    if mode == .month {
                        MonthOverview(habits: stats.map(\.habit), month: range.start)
                    }

                    let rows = stats
                    if rows.isEmpty {
                        Text("Nothing logged in this period.")
                            .font(.cartoon(15, .semibold))
                            .foregroundStyle(Ink.text.opacity(0.55))
                            .padding(.vertical, 20)
                    }
                    ForEach(rows.indices, id: \.self) { i in
                        recapRow(rows[i].habit, done: rows[i].done, scheduled: rows[i].scheduled, amount: rows[i].amount)
                    }

                    if mode == .week {
                        ShareCardButton(title: "\(Profile.possessive()) week on Blobby",
                                        card: WeekShareCard(habits: store.habits, endDay: offset == 0 ? Date() : range.end))
                            .padding(.top, 4)
                    }
                }
                .padding(20)
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: offset)
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: mode)
            }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(34)
        .presentationBackground(Paper.color)
        .appAppearance()
        .onAppear {
            WeeklyRecap.markShown()
            if LaunchOptions.reportMonth { mode = .month }
        }
    }

    private var modePicker: some View {
        HStack(spacing: 10) {
            ForEach(Mode.allCases, id: \.self) { m in
                let selected = mode == m
                Button {
                    mode = m
                    offset = 0
                } label: {
                    Text(m.rawValue)
                        .font(.cartoon(16))
                        .foregroundStyle(selected ? Ink.color : Ink.text)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .cartoonCard(radius: 16, fill: selected ? HabitColor.sunny.main : Card.color)
                }
                .buttonStyle(BouncyButtonStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private var periodBar: some View {
        HStack(spacing: 12) {
            arrow("chevron.left", enabled: canGoBack, label: "Previous \(mode == .week ? "week" : "month")") { offset += 1 }
            VStack(spacing: 2) {
                Text(title)
                    .font(.cartoon(20))
                    .foregroundStyle(Ink.text)
                Text(subtitle)
                    .font(.cartoon(13, .bold))
                    .foregroundStyle(Ink.text.opacity(0.5))
            }
            .frame(maxWidth: .infinity)
            arrow("chevron.right", enabled: offset > 0, label: "Next \(mode == .week ? "week" : "month")") { offset -= 1 }
        }
    }

    private func arrow(_ symbol: String, enabled: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .black))
                .foregroundStyle(Ink.text)
                .frame(width: 42, height: 42)
                .background(Circle().fill(Card.color))
                .overlay(Circle().stroke(Ink.color, lineWidth: 2.5))
                .background(Circle().fill(Ink.color).offset(y: 3))
        }
        .buttonStyle(BouncyButtonStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.3)
        .accessibilityLabel(label)
    }

    private var percent: Int {
        totalScheduled == 0 ? 0 : Int((Double(totalDone) / Double(totalScheduled) * 100).rounded())
    }

    /// Done-share for the same-length period just before this one (nil if nothing to compare).
    private var previousPercent: Int? {
        _ = stats   // refreshes the cache key
        if let p = cache.previous { return p.value }
        let value = computePreviousPercent()
        cache.previous = .init(value: value)
        return value
    }

    private func computePreviousPercent() -> Int? {
        let r = range
        let prevEnd = cal.date(byAdding: .day, value: -1, to: r.start) ?? r.start
        let prevStart: Date
        switch mode {
        case .week: prevStart = cal.date(byAdding: .day, value: -6, to: prevEnd) ?? prevEnd
        case .month: prevStart = cal.date(byAdding: .month, value: -1, to: r.start) ?? r.start
        }
        var done = 0, scheduled = 0
        for h in store.habits {
            let s = h.stats(from: prevStart, to: prevEnd)
            done += s.done; scheduled += s.scheduled
        }
        return scheduled == 0 ? nil : Int((Double(done) / Double(scheduled) * 100).rounded())
    }

    /// Days in the period (up to yesterday) where every habit due that day was done.
    private var perfectDays: Int {
        let rows = stats
        if let p = cache.perfect { return p }
        let value = computePerfectDays(rows)
        cache.perfect = value
        return value
    }

    private func computePerfectDays(_ rows: [(habit: Habit, done: Int, scheduled: Int, amount: Double)]) -> Int {
        let r = range
        let yesterday = cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: Date())) ?? Date()
        var day = cal.startOfDay(for: r.start)
        let last = min(cal.startOfDay(for: r.end), yesterday)
        var count = 0
        while day <= last {
            var done = 0, scheduled = 0
            for row in rows {
                let s = row.habit.stats(from: day, to: day)
                done += s.done; scheduled += s.scheduled
            }
            if scheduled > 0 && done == scheduled { count += 1 }
            guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return count
    }

    private var summaryCard: some View {
        let period = mode == .week ? "week" : "month"
        return VStack(spacing: 12) {
            HStack(spacing: 14) {
                // The user's own buddy: this number is for all habits together, not the top habit.
                BlobMascot(progress: Double(percent) / 100, color: Profile.color, kind: Profile.kind, size: 80,
                           celebrate: offset == 0 && percent >= 75, animated: false)
                VStack(alignment: .leading, spacing: 0) {
                    Text(totalScheduled == 0 ? (isFirstDays ? "Day 1" : "–") : "\(percent)%")
                        .font(.cartoon(46))
                        .foregroundStyle(Ink.text)
                    Text(totalScheduled == 0 && isFirstDays ? "your first week starts now" : "of all habits done")
                        .font(.cartoon(15, .semibold))
                        .foregroundStyle(Ink.text.opacity(0.7))
                }
                Spacer(minLength: 0)
            }

            // Plain progress bar: the same number, shown as a bar.
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Card.color)
                    Capsule().fill(HabitColor.sunny.main)
                        .frame(width: max(0, geo.size.width * CGFloat(percent) / 100))
                    Capsule().stroke(Ink.color, lineWidth: 2)
                }
            }
            .frame(height: 16)
            .accessibilityHidden(true)

            Text(totalScheduled == 0 ? headline : "\(totalDone) of \(totalScheduled) habit-days done. \(headline)")
                .font(.cartoon(14, .semibold))
                .foregroundStyle(Ink.text.opacity(0.65))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

            if totalScheduled > 0 {
                HStack(spacing: 8) {
                    chip("🎯", "\(perfectDays)", perfectDays == 1 ? "perfect day" : "perfect days")
                    if let prev = previousPercent {
                        let diff = percent - prev
                        chip(diff >= 0 ? "📈" : "📉", diff == 0 ? "Same" : "\(diff > 0 ? "+" : "")\(diff)%",
                             "vs last \(period)")
                    }
                    if let star = star {
                        chip("👑", star.name, "top habit")
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .cartoonCard(fill: HabitColor.sunny.light)
        .accessibilityElement(children: .combine)
    }

    private func chip(_ emoji: String, _ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(emoji) \(value)")
                .font(.cartoon(14))
                .foregroundStyle(Ink.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.cartoon(11, .bold))
                .foregroundStyle(Ink.text.opacity(0.55))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .cartoonCard(radius: 14, fill: Card.color)
    }

    /// Latest period, habits exist, but nothing has counted yet (brand new, today not finished).
    private var isFirstDays: Bool { offset == 0 && !stats.isEmpty }

    private var headline: String {
        guard totalScheduled > 0 else {
            if isFirstDays { return "Finish a habit today and it shows up here." }
            return offset == 0 ? "Add a habit to start your first week." : "No goals in this period."
        }
        let ratio = Double(totalDone) / Double(totalScheduled)
        let period = mode == .week ? "week" : "month"
        switch ratio {
        case 1: return "A perfect \(period)!"
        case 0.75...: return "Great \(period)!"
        case 0.4...: return "Small steps add up."
        default: return "Fresh start next time."
        }
    }

    private func recapRow(_ h: Habit, done: Int, scheduled: Int, amount: Double) -> some View {
        let ratio = scheduled > 0 ? Double(done) / Double(scheduled) : 0
        return HStack(spacing: 12) {
            BlobMascot(progress: ratio, color: h.color, kind: h.kind, size: 58, sticker: h.emoji,
                       sad: scheduled > 0 && ratio < 0.4, accessories: h.unlocked, animated: false)
            VStack(alignment: .leading, spacing: 6) {
                Text(h.name)
                    .font(.cartoon(17))
                    .foregroundStyle(Ink.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if mode == .week {
                    HStack(spacing: 5) {
                        ForEach(0..<7, id: \.self) { i in
                            dayDot(h, offset: 6 - i)
                        }
                    }
                    .fixedSize()   // never squeeze the day letters away
                }
                Text(rowNote(h, scheduled: scheduled, amount: amount))
                    .font(.cartoon(12, .bold))
                    .foregroundStyle(Ink.text.opacity(0.55))
            }
            .layoutPriority(1)   // the name + dots get space first; the count is short
            Spacer(minLength: 4)
            VStack(spacing: 0) {
                Text(scheduled == 0 ? "–" : "\(done)/\(scheduled)")
                    .font(.cartoon(22))
                    .foregroundStyle(Ink.text)
                Text("days")
                    .font(.cartoon(11, .bold))
                    .foregroundStyle(Ink.text.opacity(0.55))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(scheduled == 0 ? rowNote(h, scheduled: 0, amount: amount) : "\(done) of \(scheduled) days done")
        }
        .padding(14)
        .cartoonCard()
    }

    /// Line under a habit's name. Today's unfinished progress isn't a "day" yet, but it's not "nothing" either.
    private func rowNote(_ h: Habit, scheduled: Int, amount: Double) -> String {
        if scheduled > 0 || (amount > 0 && h.type != .checkIn) { return "Total: \(h.formatTotal(amount))" }
        if offset == 0 && h.isScheduled() { return "Due today, not finished yet" }
        return "Nothing due"
    }

    private func dayDot(_ h: Habit, offset: Int) -> some View {
        let end = range.end
        let day = cal.date(byAdding: .day, value: -offset, to: end) ?? end
        let started = h.firstLogDay.map { cal.startOfDay(for: day) >= cal.startOfDay(for: $0) } ?? false
        let scheduled = started && h.isScheduled(on: day) && day <= Date()
        let done = scheduled && h.isDone(on: day)
        let letter = cal.veryShortWeekdaySymbols[cal.component(.weekday, from: day) - 1]
        return VStack(spacing: 2) {
            ZStack {
                Circle().fill(done ? h.color.main : (scheduled ? h.color.light : Color.clear))
                Circle().stroke(scheduled ? Ink.text.opacity(0.6) : Ink.text.opacity(0.2),
                                style: StrokeStyle(lineWidth: 1.5, dash: scheduled ? [] : [2, 2]))
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .black))
                        .foregroundStyle(Ink.color)
                }
            }
            .frame(width: 18, height: 18)
            Text(letter)
                .font(.cartoon(9, .bold))
                .foregroundStyle(Ink.text.opacity(0.45))
        }
    }
}

/// Holds computed report numbers between redraws.
final class ReportCache {
    struct Box<T> { let value: T }
    var key = ""
    var rows: [(habit: Habit, done: Int, scheduled: Int, amount: Double)]?
    var previous: Box<Int?>?
    var perfect: Int?
}

/// All habits on one month calendar: each day's ring fills with the share of goals done.
struct MonthOverview: View {
    let habits: [Habit]
    let month: Date
    private let cal = Calendar.current

    private var days: [Date?] {
        guard let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let lead = (cal.component(.weekday, from: month) - cal.firstWeekday + 7) % 7
        let dates = range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: month) }
        return Array(repeating: nil, count: lead) + dates.map { Optional($0) }
    }

    private func ratio(_ day: Date) -> Double? {
        guard day <= Date() else { return nil }
        var done = 0, scheduled = 0
        for h in habits {
            let s = h.stats(from: day, to: day)
            done += s.done; scheduled += s.scheduled
        }
        return scheduled == 0 ? nil : Double(done) / Double(scheduled)
    }

    var body: some View {
        let ratios: [Date: Double] = Dictionary(uniqueKeysWithValues: days.compactMap { $0 }.compactMap { d in
            ratio(d).map { (d, $0) }
        })
        let symbols = cal.veryShortWeekdaySymbols
        let order = (0..<7).map { (cal.firstWeekday - 1 + $0) % 7 }
        VStack(spacing: 10) {
            HStack {
                ForEach(Array(order.enumerated()), id: \.offset) { _, i in
                    Text(symbols[i]).font(.cartoon(12, .bold)).foregroundStyle(Ink.text.opacity(0.5))
                        .frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day = day {
                        cell(day, r: ratios[day])
                    } else {
                        Color.clear.frame(height: 36)
                    }
                }
            }
            HStack(spacing: 10) {
                legend(HabitColor.sunny.main, "All done")
                legend(HabitColor.sunny.main.opacity(0.4), "Some")
                legend(Card.color, "Missed")
                legend(Color.clear, "Nothing due", dashed: true)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .cartoonCard()
    }

    private func cell(_ day: Date, r: Double?) -> some View {
        let n = cal.component(.day, from: day)
        let isToday = cal.isDateInToday(day)
        let full = (r ?? 0) >= 1
        return ZStack {
            Circle().fill(fill(for: r, isToday: isToday))
            Circle().stroke(isToday ? Ink.color : Ink.text.opacity(r == nil ? 0.15 : 0.45),
                            style: StrokeStyle(lineWidth: isToday ? 2.5 : 1.2, dash: r == nil && !isToday ? [2, 2] : []))
            Text("\(n)")
                .font(.cartoon(12, .bold))
                .foregroundStyle(full ? Ink.color : Ink.text.opacity(day > Date() ? 0.3 : 0.85))
        }
        .frame(height: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.formatted(.dateTime.day().month(.wide)))
        .accessibilityValue(r.map { "\(Int(($0 * 100).rounded())) percent of goals done" } ?? "No goals")
    }

    /// Three easy steps: none, some, all. Today stays neutral until the day is over.
    private func fill(for r: Double?, isToday: Bool) -> Color {
        guard let r = r else { return .clear }
        if r >= 1 { return HabitColor.sunny.main }
        if isToday { return Card.color }
        return r > 0 ? HabitColor.sunny.main.opacity(0.4) : Card.color
    }

    private func legend(_ color: Color, _ text: String, dashed: Bool = false) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 12, height: 12)
                .overlay(Circle().stroke(Ink.text.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: dashed ? [2, 2] : [])))
            Text(text).font(.cartoon(11, .bold)).foregroundStyle(Ink.text.opacity(0.6))
        }
    }
}

/// When to auto-show the recap: Sunday from 5 pm, or Monday, once per week.
enum WeeklyRecap {
    private static let key = "recapShownWeek"

    private static var weekID: String {
        let cal = Calendar.current
        // Monday belongs to the week that just ended.
        let ref = cal.component(.weekday, from: Date()) == 2
            ? (cal.date(byAdding: .day, value: -1, to: Date()) ?? Date()) : Date()
        let c = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: ref)
        return "\(c.yearForWeekOfYear ?? 0)-\(c.weekOfYear ?? 0)"
    }

    static var isDue: Bool {
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: Date())
        let hour = cal.component(.hour, from: Date())
        let inWindow = (weekday == 1 && hour >= 17) || weekday == 2
        return inWindow && UserDefaults.standard.string(forKey: key) != weekID
    }

    static func markShown() {
        UserDefaults.standard.set(weekID, forKey: key)
    }
}

// MARK: - Onboarding

/// First launch: say hi, pick a first habit, optionally turn on a reminder.
struct OnboardingView: View {
    @EnvironmentObject var store: HabitStore
    let onFinish: () -> Void

    @State private var page = LaunchOptions.onboardingPage
    @State private var picked: HabitPreset?
    @State private var name = Profile.name
    @State private var buddyKind = Profile.kind
    @State private var buddyColor = Profile.color

    private var nameOK: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }
    private let lastPage = 3
    @State private var remind = true
    @State private var notifDenied = false
    @State private var asking = false
    @State private var bump = 0
    @State private var shakes = 0

    var body: some View {
        ZStack {
            Paper.color.ignoresSafeArea()
            BackgroundBubbles(color: HabitColor.sunny.main)

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    // Skip still needs a name: jump to "About you" first.
                    Button("Skip") { if nameOK { finish() } else { withAnimation { page = 1 } } }
                        .font(.cartoon(16, .bold))
                        .foregroundStyle(Ink.text.opacity(0.5))
                        .opacity(page == 1 && !nameOK ? 0 : 1)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                TabView(selection: $page) {
                    welcome.tag(0)
                    aboutYou.tag(1)
                    pickHabit.tag(2)
                    reminder.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.spring(response: 0.45, dampingFraction: 0.85), value: page)
                .onChange(of: page) { old, new in
                    if new > 1 && !nameOK { withAnimation { page = 1 } }
                    if old == 1 && nameOK { Profile.save(name: name, kind: buddyKind, color: buddyColor) }
                }

                // Dots
                HStack(spacing: 8) {
                    ForEach(0...lastPage, id: \.self) { i in
                        Capsule()
                            .fill(i == page ? Ink.text : Ink.text.opacity(0.2))
                            .frame(width: i == page ? 22 : 8, height: 8)
                    }
                }
                .animation(.spring, value: page)
                .padding(.bottom, 16)

                Button {
                    if blocked {
                        withAnimation(.linear(duration: 0.4)) { shakes += 1 }   // say "not yet" physically
                    } else {
                        next()
                    }
                } label: {
                    Text(page == lastPage ? "Let's go!" : "Next")
                        .font(.cartoon(20))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 58)
                }
                .cartoonCard(radius: 20, fill: blocked ? .gray : (page == 1 ? buddyColor.main : (picked?.color.main ?? HabitColor.ocean.main)))
                .buttonStyle(BouncyButtonStyle())
                .modifier(ShakeEffect(shakes: CGFloat(shakes)))
                .sensoryFeedback(.error, trigger: shakes)
                .accessibilityHint(blocked ? (page == 1 ? "Enter your name first" : "Pick a habit first") : "")
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
        }
        .appAppearance()
    }

    private var welcome: some View {
        VStack(spacing: 18) {
            Spacer()
            HStack(spacing: -10) {
                BlobMascot(progress: 0.7, color: .ocean, kind: .drop, size: 110)
                BlobMascot(progress: 0.5, color: .mint, kind: .flame, size: 90)
                BlobMascot(progress: 0.9, color: .grape, kind: .sprout, size: 100)
            }
            Text("Hi, we're your habit buddies!")
                .font(.cartoon(28))
                .foregroundStyle(Ink.text)
                .multilineTextAlignment(.center)
            Text("Every habit gets its own little character. Log your progress and watch it fill up, grow, and level up with your streaks.")
                .font(.cartoon(17, .medium))
                .foregroundStyle(Ink.text.opacity(0.6))
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(.horizontal, 28)
    }

    /// Next is blocked until there's a name (page 1) and a habit (page 2).
    private var blocked: Bool { (page == 1 && !nameOK) || (page == 2 && picked == nil) }

    private var aboutYou: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 16) {
                Text("What should Blobby call you?")
                    .font(.cartoon(26))
                    .foregroundStyle(Ink.text)
                    .multilineTextAlignment(.center)
                    .padding(.top, 20)
                Text("And pick a buddy to be you. It shows up next to your name and on cards you share.")
                    .font(.cartoon(15, .medium))
                    .foregroundStyle(Ink.text.opacity(0.55))
                    .multilineTextAlignment(.center)
                AboutYouForm(name: $name, kind: $buddyKind, color: $buddyColor, bump: bump)
                Text("Stays on this phone. No account needed.")
                    .font(.cartoon(12, .bold))
                    .foregroundStyle(Ink.text.opacity(0.45))
            }
            .padding(.horizontal, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var pickHabit: some View {
        // Scrolls, and the mascot is smaller: eight presets + a 120 pt buddy didn't fit
        // and pushed the buddy off the top of the screen.
        ScrollView(.vertical, showsIndicators: false) {
        VStack(spacing: 14) {
            if let p = picked {
                BlobMascot(progress: 0.5, color: p.color, kind: p.kind, size: 92, bump: bump, sticker: p.emoji)
            } else {
                BlobMascot(progress: 0.3, color: .ocean, kind: .blob, size: 92, bump: bump)
            }
            Text("Pick your first habit")
                .font(.cartoon(26))
                .foregroundStyle(Ink.text)
            Text("You can add more and change everything later.")
                .font(.cartoon(15, .medium))
                .foregroundStyle(Ink.text.opacity(0.55))
            VStack(spacing: 10) {
                ForEach(HabitPreset.all) { preset in
                    let selected = picked?.name == preset.name
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) { picked = preset }
                        bump += 1
                        SoundFX.shared.play(.pop, pitch: preset.kind.popPitch)
                    } label: {
                        HStack {
                            Text("\(preset.emoji)  \(preset.name)")
                                .font(.cartoon(17))
                            Spacer()
                            Text(preset.summary)
                                .font(.cartoon(13, .bold))
                                .opacity(0.6)
                        }
                        .foregroundStyle(Ink.text)
                        .padding(.horizontal, 16)
                        .frame(height: 48)
                    }
                    .cartoonCard(radius: 16, fill: selected ? preset.color.light : Card.color)
                    .scaleEffect(selected ? 1.02 : 1)
                    .buttonStyle(BouncyButtonStyle())
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 16)
        .padding(.bottom, 8)
        }
    }

    private var reminder: some View {
        VStack(spacing: 18) {
            Spacer()
            if let p = picked {
                BlobMascot(progress: 0.5, color: p.color, kind: p.kind, size: 130, sticker: p.emoji)
            }
            Text("Want a daily nudge?")
                .font(.cartoon(26))
                .foregroundStyle(Ink.text)
            Text("\(picked?.kind.title ?? "Your buddy") can remind you every evening at 18:00. It stays quiet on days you've already finished.")
                .font(.cartoon(16, .medium))
                .foregroundStyle(Ink.text.opacity(0.6))
                .multilineTextAlignment(.center)
            HStack {
                Text("🔔 Remind me")
                    .font(.cartoon(18))
                    .foregroundStyle(Ink.text)
                Spacer()
                CartoonToggle(isOn: $remind, color: picked?.color ?? .ocean)
            }
            .padding(16)
            .cartoonCard(radius: 20)
            if notifDenied && remind {
                // Said "Don't Allow": tell them plainly, and how to fix it, instead of failing silently.
                VStack(spacing: 8) {
                    Text("Notifications are off for Blobby, so the nudge can't show. Your habit is saved either way.")
                        .font(.cartoon(14, .semibold))
                        .foregroundStyle(Ink.text.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Turn on in Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    .font(.cartoon(15, .bold))
                    .foregroundStyle(HabitColor.grape.tone)
                    .frame(minHeight: 44)
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .cartoonCard(radius: 18, fill: HabitColor.sunny.light)
                .transition(.scale.combined(with: .opacity))
            }
            Spacer()
        }
        .padding(.horizontal, 28)
    }

    private func next() {
        if page == 1 { Profile.save(name: name, kind: buddyKind, color: buddyColor) }
        if page < lastPage {
            withAnimation { page += 1 }
        } else if remind && picked != nil && !notifDenied && LaunchOptions.demo == nil {
            // Ask now, while the benefit is on screen; if refused, stay and explain once.
            guard !asking else { return }
            asking = true
            Task {
                let ok = await Reminders.shared.requestPermission()
                asking = false
                if ok { finish() } else { withAnimation(.spring) { notifDenied = true } }
            }
        } else {
            finish()
        }
    }

    private func finish() {
        if nameOK { Profile.save(name: name, kind: buddyKind, color: buddyColor) }
        if let p = picked {
            let habit = Habit(name: p.name, emoji: p.emoji, color: p.color, kind: p.kind,
                              goal: p.goal, unit: p.unit, step: p.step,
                              reminderHour: remind ? 18 : nil, reminderMinute: remind ? 0 : nil,
                              type: p.type, deadlineHour: p.deadline?.0, deadlineMinute: p.deadline?.1)
            store.add(habit)
            if remind {
                Task { _ = await Reminders.shared.requestPermission() }
            }
        }
        onFinish()
    }
}
