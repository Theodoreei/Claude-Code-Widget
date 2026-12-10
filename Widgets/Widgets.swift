import WidgetKit
import SwiftUI
import Charts

// MARK: - Timeline

struct UsageEntry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot
    var isPlaceholder = false
    /// Snapshot is old enough that the companion app probably isn't running.
    var isStale: Bool { !isPlaceholder && date.timeIntervalSince(snapshot.generatedAt) > 15 * 60 }
}

struct UsageProvider: TimelineProvider {
    func placeholder(in context: Context) -> UsageEntry {
        UsageEntry(date: Date(), snapshot: .preview, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        if context.isPreview, SnapshotStore.load() == nil {
            completion(UsageEntry(date: Date(), snapshot: .preview, isPlaceholder: true))
        } else {
            completion(UsageEntry(date: Date(), snapshot: SnapshotStore.load() ?? .empty))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        let entry = UsageEntry(date: Date(), snapshot: SnapshotStore.load() ?? .empty)
        // The app pushes reloads whenever data changes; this is just a fallback.
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(5 * 60))))
    }
}

// MARK: - Design system
//
// Every widget is built from the same few pieces so spacing and type stay consistent:
//   WidgetHeader · Hero · StatPanel (equal columns) · KeyValueList · WeekChart / HourChart · ProjectList
// Vertical rhythm: 10pt between sections, 6pt inside a section.

enum Typo {
    static func hero(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static let value = Font.system(size: 14, weight: .semibold, design: .rounded)
    static let smallValue = Font.system(size: 11, weight: .semibold, design: .rounded)
    static let label = Font.system(size: 9, weight: .medium)
    static let section = Font.system(size: 9, weight: .bold, design: .rounded)
    static let axis = Font.system(size: 8.5, weight: .medium, design: .rounded)
}

enum Space {
    static let section: CGFloat = 10
    static let inner: CGFloat = 6
}

/// A hairline / panel tint that works on both the midnight and the cream background.
enum Tint {
    static let hairline = Color.primary.opacity(0.09)
    static let panel = Color.primary.opacity(0.055)
}

struct CardBackground: ViewModifier {
    @Environment(\.colorScheme) var scheme
    func body(content: Content) -> some View {
        content.containerBackground(for: .widget) { Palette.background(scheme) }
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
}

struct WidgetHeader: View {
    var title: String
    var mood: ClawdMood = .happy
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            ClawdView(mood: mood).frame(width: 19, height: 12)
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold, design: .rounded)).tracking(0.8)
                .foregroundStyle(.secondary)
            Spacer(minLength: 4)
            if let trailing {
                Text(trailing).font(Typo.label).foregroundStyle(.tertiary).lineLimit(1)
            }
        }
        .frame(height: 14)
    }
}

struct SectionLabel: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased()).font(Typo.section).tracking(0.6).foregroundStyle(.secondary)
    }
}

/// The big number. Stacked: value over caption. Inline: caption sits on the value's baseline.
struct Hero: View {
    var value: String
    var caption: String
    var size: CGFloat = 28
    var inline = false

    private var number: some View {
        Text(value).font(Typo.hero(size)).monospacedDigit()
            .foregroundStyle(Palette.clay)
            .lineLimit(1).minimumScaleFactor(0.6)
    }
    private var label: some View {
        Text(caption).font(Typo.label).foregroundStyle(.secondary).lineLimit(1)
    }

    var body: some View {
        if inline {
            HStack(alignment: .firstTextBaseline, spacing: 6) { number; label; Spacer(minLength: 0) }
        } else {
            VStack(alignment: .leading, spacing: 0) { number; label }
        }
    }
}

struct StatItem {
    var label: String
    var value: String
}

/// A row of equal-width cells, each value centered over its label, separated by hairlines.
struct StatPanel: View {
    var items: [StatItem]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                if i > 0 { Rectangle().fill(Tint.hairline).frame(width: 1, height: 20) }
                VStack(spacing: 1) {
                    Text(item.value).font(Typo.value).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                    Text(item.label).font(Typo.label).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Tint.panel))
    }
}

/// "label ........ value" rows for narrow side columns.
struct KeyValueList: View {
    var items: [StatItem]

    var body: some View {
        VStack(spacing: 5) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(item.label).font(Typo.label).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(item.value).font(Typo.smallValue).monospacedDigit().lineLimit(1)
                }
            }
        }
    }
}

/// "≈ $56.17 API cost" in a soft capsule; sits on the hero number's baseline.
struct CostPill: View {
    var cost: Double?
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("≈ " + Fmt.cost(cost ?? 0)).font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
            Text("API cost").font(Typo.label).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(Capsule().fill(Tint.panel))
    }
}

struct StaleNote: View {
    var body: some View {
        Label("Open the app to refresh", systemImage: "exclamationmark.arrow.circlepath")
            .font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
    }
}

// MARK: - Charts

struct WeekChart: View {
    var days: [DayUsage]
    var today: Date
    var showPeak = true

    var body: some View {
        let peak = days.max { $0.totals.total < $1.totals.total }
        let top = max(peak?.totals.total ?? 0, 1)
        Chart(days) { d in
            BarMark(x: .value("Day", d.date, unit: .day), y: .value("Tokens", d.totals.total), width: .ratio(0.56))
                .foregroundStyle(Calendar.current.isDate(d.date, inSameDayAs: today) ? Palette.clay : Palette.clay.opacity(0.58))
                .cornerRadius(3)
                .annotation(position: .top, spacing: 3) {
                    if showPeak, d.id == peak?.id, d.totals.total > 0 {
                        Text(Fmt.tokens(d.totals.total)).font(Typo.axis).foregroundStyle(.secondary)
                    }
                }
        }
        .chartYScale(domain: 0...Int(Double(top) * (showPeak ? 1.2 : 1.05)))
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { v in
                AxisValueLabel(centered: true) {
                    if let d = v.as(Date.self) {
                        Text(d, format: .dateTime.weekday(.narrow)).font(Typo.axis)
                    }
                }
            }
        }
        .chartPlotStyle { plot in
            plot.overlay(alignment: .bottom) { Rectangle().fill(Tint.hairline).frame(height: 1) }
        }
    }
}

struct HourChart: View {
    var hours: [HourUsage]
    var now: Date

    var body: some View {
        let current = Calendar.current.component(.hour, from: now)
        Chart(hours) { h in
            BarMark(x: .value("Hour", h.hour), y: .value("Tokens", h.tokens), width: .fixed(4))
                .foregroundStyle(h.hour == current ? Palette.clay : Palette.clay.opacity(0.58))
                .cornerRadius(1.5)
        }
        .chartXScale(domain: -0.5...23.5)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: [0, 6, 12, 18]) { v in
                AxisValueLabel(centered: false, anchor: .top) {
                    if let h = v.as(Int.self) {
                        Text(h == 0 ? "12a" : h == 12 ? "12p" : h < 12 ? "\(h)a" : "\(h - 12)p").font(Typo.axis)
                    }
                }
            }
        }
        .chartPlotStyle { plot in
            plot.overlay(alignment: .bottom) { Rectangle().fill(Tint.hairline).frame(height: 1) }
        }
    }
}

struct ProjectList: View {
    var projects: [ProjectUsage]
    var limit = 4

    var body: some View {
        VStack(alignment: .leading, spacing: Space.inner) {
            SectionLabel("Top projects")
            if projects.isEmpty {
                Text("No sessions yet this week").font(Typo.label).foregroundStyle(.secondary)
            } else {
                let shown = Array(projects.prefix(limit))
                let top = max(shown.first?.tokens ?? 1, 1)
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                    ForEach(shown) { p in
                        GridRow(alignment: .center) {
                            Text(Fmt.shortName(p.name)).font(.system(size: 11, weight: .medium))
                                .lineLimit(1).fixedSize()
                            Capsule().fill(Palette.clay.opacity(0.13))
                                .overlay(alignment: .leading) {
                                    GeometryReader { g in
                                        Capsule().fill(Palette.clay.opacity(0.9))
                                            .frame(width: max(5, g.size.width * CGFloat(p.tokens) / CGFloat(top)))
                                    }
                                }
                                .frame(height: 5)
                            Text(Fmt.tokens(p.tokens)).font(.system(size: 10, weight: .medium, design: .rounded))
                                .monospacedDigit().foregroundStyle(.secondary)
                                .gridColumnAlignment(.trailing)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Week

struct WeekView: View {
    let entry: UsageEntry
    let family: WidgetFamily
    var s: Snapshot { entry.snapshot }
    var range: String? { s.days.first.flatMap { f in s.days.last.map { Fmt.dayRange(f.date, $0.date) } } }
    var mood: ClawdMood { ClawdMood(s.activity.state) }

    var body: some View {
        switch family {
        case .systemSmall: small
        case .systemLarge: large
        default: medium
        }
    }

    var small: some View {
        VStack(alignment: .leading, spacing: Space.section) {
            WidgetHeader(title: "This week", mood: mood)
            Hero(value: Fmt.tokens(s.week.total),
                 caption: s.costVisible ? "tokens · ≈ \(Fmt.cost(s.week.cost ?? 0)) API" : "tokens · 7 days", size: 24)
            WeekChart(days: s.days, today: entry.date, showPeak: false)
            if entry.isStale { StaleNote() }
        }
    }

    var medium: some View {
        VStack(alignment: .leading, spacing: Space.section) {
            WidgetHeader(title: "This week", mood: mood, trailing: range)
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    Hero(value: Fmt.tokens(s.week.total), caption: "tokens · 7 days", size: 26)
                    Spacer(minLength: Space.section)
                    KeyValueList(items: s.costVisible ? [
                        StatItem(label: "output", value: Fmt.tokens(s.week.output)),
                        StatItem(label: "active", value: Fmt.minutes(s.week.activeMinutes)),
                        StatItem(label: "API cost", value: "≈ " + Fmt.cost(s.week.cost ?? 0)),
                    ] : [
                        StatItem(label: "output", value: Fmt.tokens(s.week.output)),
                        StatItem(label: "sessions", value: "\(s.week.sessions)"),
                        StatItem(label: "active", value: Fmt.minutes(s.week.activeMinutes)),
                    ])
                }
                .frame(width: 100)
                WeekChart(days: s.days, today: entry.date)
            }
            if entry.isStale { StaleNote() }
        }
    }

    var large: some View {
        VStack(alignment: .leading, spacing: Space.section) {
            WidgetHeader(title: "This week", mood: mood, trailing: range)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Hero(value: Fmt.tokens(s.week.total), caption: "tokens · 7 days", size: 30, inline: true)
                if s.costVisible { CostPill(cost: s.week.cost) }
            }
            StatPanel(items: [
                StatItem(label: "output", value: Fmt.tokens(s.week.output)),
                StatItem(label: "sessions", value: "\(s.week.sessions)"),
                StatItem(label: "active", value: Fmt.minutes(s.week.activeMinutes)),
                StatItem(label: "tool calls", value: "\(s.week.toolCalls)"),
            ])
            WeekChart(days: s.days, today: entry.date)
                .padding(.top, 2)
            Rectangle().fill(Tint.hairline).frame(height: 1)
            ProjectList(projects: s.topProjects)
            if entry.isStale { StaleNote() }
        }
    }
}

struct WeekWidget: Widget {
    struct Content: View {
        @Environment(\.widgetFamily) var family
        let entry: UsageEntry
        var body: some View { WeekView(entry: entry, family: family).card() }
    }
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WeekUsage", provider: UsageProvider()) { Content(entry: $0) }
            .configurationDisplayName("Weekly Usage")
            .description("Claude Code tokens per day over the last 7 days.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

// MARK: - Today

struct TodayView: View {
    let entry: UsageEntry
    let family: WidgetFamily
    var t: UsageTotals { entry.snapshot.today }
    var mood: ClawdMood { ClawdMood(entry.snapshot.activity.state) }

    var body: some View {
        if family == .systemSmall { small } else { medium }
    }

    var small: some View {
        VStack(alignment: .leading, spacing: Space.section) {
            WidgetHeader(title: "Today", mood: mood)
            Hero(value: Fmt.tokens(t.total), caption: "tokens today", size: 28)
            Spacer(minLength: 0)
            if entry.isStale {
                StaleNote()
            } else {
                StatPanel(items: [
                    StatItem(label: "output", value: Fmt.tokens(t.output)),
                    entry.snapshot.costVisible
                        ? StatItem(label: "API cost", value: Fmt.cost(t.cost ?? 0))
                        : StatItem(label: "messages", value: "\(t.messages)"),
                ])
            }
        }
    }

    var medium: some View {
        VStack(alignment: .leading, spacing: Space.section) {
            WidgetHeader(title: "Today", mood: mood, trailing: "active \(Fmt.minutes(t.activeMinutes))")
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    Hero(value: Fmt.tokens(t.total), caption: "tokens today", size: 26)
                    Spacer(minLength: Space.section)
                    KeyValueList(items: entry.snapshot.costVisible ? [
                        StatItem(label: "output", value: Fmt.tokens(t.output)),
                        StatItem(label: "tool calls", value: "\(t.toolCalls)"),
                        StatItem(label: "API cost", value: "≈ " + Fmt.cost(t.cost ?? 0)),
                    ] : [
                        StatItem(label: "output", value: Fmt.tokens(t.output)),
                        StatItem(label: "sessions", value: "\(t.sessions)"),
                        StatItem(label: "tool calls", value: "\(t.toolCalls)"),
                    ])
                }
                .frame(width: 100)
                HourChart(hours: entry.snapshot.todayHourly, now: entry.date)
            }
            if entry.isStale { StaleNote() }
        }
    }
}

struct TodayWidget: Widget {
    struct Content: View {
        @Environment(\.widgetFamily) var family
        let entry: UsageEntry
        var body: some View { TodayView(entry: entry, family: family).card() }
    }
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayUsage", provider: UsageProvider()) { Content(entry: $0) }
            .configurationDisplayName("Today's Usage")
            .description("Claude Code tokens, messages and sessions so far today.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Right now

struct StatusPill: View {
    var state: ActivityState
    var label: (String, Color) {
        switch state {
        case .working: return ("Working", .green)
        case .waiting: return ("Your turn", .orange)
        case .idle: return ("Idle", .gray)
        }
    }
    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(label.1).frame(width: 6, height: 6)
            Text(label.0).font(.system(size: 10, weight: .semibold, design: .rounded))
        }
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(Capsule().fill(Tint.panel))
    }
}

struct NowView: View {
    let entry: UsageEntry
    let family: WidgetFamily
    var a: Activity { entry.snapshot.activity }
    var mood: ClawdMood { ClawdMood(a.state) }

    var updated: Text {
        if let last = a.lastEvent { return Text(last, style: .relative) + Text(" ago") }
        return Text("No activity yet")
    }

    var body: some View {
        if family == .systemSmall { small } else { medium }
    }

    var small: some View {
        VStack(alignment: .leading, spacing: Space.inner) {
            HStack { StatusPill(state: a.state); Spacer(minLength: 0) }
            ClawdBadge(mood: mood).frame(height: 32).frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            Spacer(minLength: 0)
            Text(a.headline).font(.system(size: 13, weight: .semibold, design: .rounded)).lineLimit(2)
            if let p = a.project {
                Text(p).font(Typo.label).foregroundStyle(.secondary).lineLimit(1)
            }
            if entry.isStale { StaleNote() }
        }
    }

    var medium: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(spacing: Space.section) {
                ClawdBadge(mood: mood).frame(width: 70, height: 44).padding(.top, 8)
                StatusPill(state: a.state)
                Spacer(minLength: 0)
            }
            .frame(width: 84)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    SectionLabel("Right now")
                    Spacer(minLength: 4)
                    updated.font(Typo.label).foregroundStyle(.tertiary).lineLimit(1)
                }
                .padding(.bottom, 2)
                Text(a.headline).font(.system(size: 15, weight: .bold, design: .rounded)).lineLimit(1)
                if let d = a.detail {
                    Text(d).font(.system(size: 9.5, design: .monospaced)).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle)
                }
                if let p = a.prompt {
                    Text("“\(p)”").font(.system(size: 11)).italic().lineLimit(2)
                        .foregroundStyle(.primary.opacity(0.8))
                        .padding(.top, 2)
                }
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    if let p = a.project { Label(p, systemImage: "folder").lineLimit(1) }
                    if let m = Fmt.model(a.model) { Label(m, systemImage: "cpu").lineLimit(1) }
                    if a.activeSessions > 1 { Label("\(a.activeSessions) sessions", systemImage: "square.stack") }
                }
                .font(Typo.label).foregroundStyle(.secondary)
                if entry.isStale { StaleNote() }
            }
        }
    }
}

struct NowWidget: Widget {
    struct Content: View {
        @Environment(\.widgetFamily) var family
        let entry: UsageEntry
        var body: some View { NowView(entry: entry, family: family).card() }
    }
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RightNow", provider: UsageProvider()) { Content(entry: $0) }
            .configurationDisplayName("What Claude's Doing")
            .description("Live status of your most recent Claude Code session.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Clawd

struct ClawdWidgetView: View {
    let entry: UsageEntry
    var a: Activity { entry.snapshot.activity }

    var line: String {
        switch a.state {
        case .working: return "On it!"
        case .waiting: return "Your move."
        case .idle:
            let h = Calendar.current.component(.hour, from: entry.date)
            if h < 6 || h >= 23 { return "Zzz…" }
            return entry.snapshot.today.messages == 0 ? "Ready when you are" : "Taking a break"
        }
    }

    var body: some View {
        VStack(spacing: Space.inner) {
            Text(line)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Tint.panel))
                .overlay(alignment: .bottom) {
                    Image(systemName: "arrowtriangle.down.fill").font(.system(size: 7))
                        .foregroundStyle(Tint.panel).offset(y: 5)
                }
            ClawdBadge(mood: ClawdMood(a.state))
                .frame(maxWidth: .infinity).frame(height: 52)
                .padding(.top, 4)
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                Text(Fmt.tokens(entry.snapshot.today.output)).bold().foregroundStyle(Palette.clay)
                Text("written today").foregroundStyle(.secondary)
            }
            .font(.system(size: 10, design: .rounded))
        }
    }
}

struct ClawdWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Clawd", provider: UsageProvider()) { ClawdWidgetView(entry: $0).card() }
            .configurationDisplayName("Clawd")
            .description("The Claude Code mascot, reacting to what Claude is up to.")
            .supportedFamilies([.systemSmall])
    }
}

#if !RENDER_PREVIEWS
@main
struct ClaudeWidgets: WidgetBundle {
    var body: some Widget {
        NowWidget()
        TodayWidget()
        WeekWidget()
        ClawdWidget()
    }
}

#Preview("Now", as: .systemMedium) { NowWidget() } timeline: { UsageEntry(date: .now, snapshot: .preview) }
#Preview("Week", as: .systemLarge) { WeekWidget() } timeline: { UsageEntry(date: .now, snapshot: .preview) }
#endif
