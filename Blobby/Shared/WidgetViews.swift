import SwiftUI
import WidgetKit
import AppIntents

/// Widget layouts. Shared by the widget extension and the in-app "Widget preview".
struct BlobbyWidgetView: View {
    /// All habits; the widget shows only the ones on today's schedule (not resting or paused).
    let allHabits: [Habit]
    /// The moment this widget entry is for. WidgetKit renders future entries ahead of time,
    /// so everything is computed for this date, never for "now" at render time.
    var now: Date = Date()
    private var habits: [Habit] { allHabits.filter { $0.isScheduled(on: now) } }
    /// Pass a family explicitly in the in-app preview; the widget reads it from the environment.
    var family: WidgetFamily? = nil
    @Environment(\.widgetFamily) private var envFamily

    private var size: WidgetFamily { family ?? envFamily }

    /// Unfinished habits first, so the widget shows what still needs doing.
    private var ordered: [Habit] {
        let open = habits.filter { !$0.good(at: now) }
        // Among unfinished ones, those you can log right now come before ones that open later.
        return open.filter { $0.widgetAction(now: now) != .tooEarly }
            + open.filter { $0.widgetAction(now: now) == .tooEarly }
            + habits.filter { $0.good(at: now) }
    }

    var body: some View {
        if habits.isEmpty {
            empty
        } else {
            switch size {
            case .systemMedium: medium
            case .systemLarge: large
            default: small
            }
        }
    }

    // MARK: Small: one buddy

    private var small: some View {
        let h = ordered[0]
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top, spacing: 0) {
                mascot(h, size: 74)
                    .padding(.top, 8)
                Spacer(minLength: 0)
                logButton(h, diameter: 34)
            }
            Spacer(minLength: 0)
            Text(h.name)
                .font(.cartoon(15))
                .foregroundStyle(Ink.text)
                .lineLimit(1)
            Text(h.widgetStatus(at: now))
                .font(.cartoon(11, .semibold))
                .foregroundStyle(Ink.text.opacity(0.7))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            ProgressPill(progress: h.barProgress(at: now), color: h.color, height: 8)
                .padding(.top, 3)
        }
    }

    // MARK: Medium: up to four buddies side by side

    private var medium: some View {
        let shown = habits.count > 4 ? 3 : min(habits.count, 4)
        let mascotSize: CGFloat = shown == 4 ? 48 : 58
        return HStack(alignment: .top, spacing: 8) {
            ForEach(Array(ordered.prefix(shown))) { h in
                VStack(spacing: 3) {
                    ZStack(alignment: .topTrailing) {
                        mascot(h, size: mascotSize)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 10)
                        logButton(h, diameter: 26)
                    }
                    Text(h.name)
                        .font(.cartoon(12))
                        .foregroundStyle(Ink.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(h.widgetStatus(at: now))
                        .font(.cartoon(10, .semibold))
                        .foregroundStyle(Ink.text.opacity(0.7))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    ProgressPill(progress: h.barProgress(at: now), color: h.color, height: 6)
                }
                .frame(maxWidth: .infinity)
            }
            if habits.count > 4 {
                // More habits than fit: say so instead of silently dropping them.
                VStack(spacing: 4) {
                    Text("+\(habits.count - 3)")
                        .font(.cartoon(22))
                        .foregroundStyle(Ink.text)
                    Text("more")
                        .font(.cartoon(11, .semibold))
                        .foregroundStyle(Ink.text.opacity(0.7))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if habits.count < 3 {
                ForEach(0..<(3 - habits.count), id: \.self) { _ in
                    Color.clear.frame(maxWidth: .infinity)
                }
            }
        }
    }

    // MARK: Large: header + up to six rows that share the height

    private var large: some View {
        let done = habits.filter { $0.good(at: now) }.count
        let rows = Array(ordered.prefix(6))
        let extra = habits.count - rows.count
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Today")
                    .font(.cartoon(22))
                    .foregroundStyle(Ink.text)
                Spacer()
                Text(extra > 0 ? "\(done) of \(habits.count) done · +\(extra) more" : "\(done) of \(habits.count) done")
                    .font(.cartoon(12, .bold))
                    .foregroundStyle(Ink.text.opacity(0.7))
            }
            // Rows split the space, so a few habits fill the widget instead of leaving a gap.
            VStack(spacing: 4) {
                ForEach(rows) { h in
                    HStack(spacing: 10) {
                        mascot(h, size: rows.count <= 4 ? 52 : 42)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(h.name)
                                    .font(.cartoon(rows.count <= 4 ? 16 : 14))
                                    .foregroundStyle(Ink.text)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text(h.widgetStatus(at: now))
                                    .font(.cartoon(11, .semibold))
                                    .foregroundStyle(Ink.text.opacity(0.7))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            ProgressPill(progress: h.barProgress(at: now), color: h.color, height: rows.count <= 4 ? 9 : 7)
                        }
                        logButton(h, diameter: rows.count <= 4 ? 34 : 30)
                    }
                    .frame(maxHeight: 76)
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private var empty: some View {
        VStack(spacing: 6) {
            BlobMascot(progress: 0.3, color: .ocean, kind: .drop, size: 64, animated: false)
            Text(allHabits.isEmpty ? "Add a habit in Blobby" : "Rest day! Nothing due today.")
                .font(.cartoon(13, .bold))
                .foregroundStyle(Ink.text)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Parts

    private func mascot(_ h: Habit, size: CGFloat) -> some View {
        BlobMascot(progress: h.progress(on: now), color: h.color, kind: h.kind, size: size,
                   sticker: h.emoji, accessories: h.unlocked, animated: false)
    }

    private func logButton(_ h: Habit, diameter: CGFloat) -> some View {
        let action = h.widgetAction(now: now)
        let icon: String = {
            switch action {
            case .add: return "plus"
            case .checkIn, .done: return "checkmark"
            case .tooEarly: return "clock"
            }
        }()
        let fill: Color = {
            switch action {
            case .add, .checkIn: return h.color.main
            case .done: return h.color.deep
            case .tooEarly: return Ink.text.opacity(0.3)
            }
        }()
        let label: String = {
            switch action {
            case .add: return "Log \(h.step.clean) \(h.unitLabel(for: h.step)) of \(h.name)"
            case .checkIn: return "Check in \(h.name)"
            case .done: return "\(h.name) done for today"
            case .tooEarly: return "\(h.name) opens later"
            }
        }()
        return Button(intent: LogHabitIntent(habitID: h.id)) {
            Image(systemName: icon)
                .font(.system(size: diameter * 0.42, weight: .black))
                .foregroundStyle(.white)
                .frame(width: diameter, height: diameter)
                .background(Circle().fill(fill))
                .overlay(Circle().stroke(Ink.color, lineWidth: 2.5))
        }
        .buttonStyle(.plain)
        .disabled(action == .tooEarly)
        .accessibilityLabel(label)
    }
}

/// In-app gallery showing all three widget sizes with the real habits (Settings → Widget preview).
struct WidgetPreviewGallery: View {
    let habits: [Habit]

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                frame(.systemSmall, width: 170, height: 170)
                frame(.systemMedium, width: 360, height: 170)
                frame(.systemLarge, width: 360, height: 376)
            }
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity)
        }
    }

    private func frame(_ family: WidgetFamily, width: CGFloat, height: CGFloat) -> some View {
        BlobbyWidgetView(allHabits: habits, family: family)
            .padding(16)
            .frame(width: width, height: height)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Paper.color))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Ink.color.opacity(0.15), lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
    }
}
