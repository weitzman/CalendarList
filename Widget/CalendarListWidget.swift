import AppIntents
import SwiftUI
import WidgetKit

struct EventsEntry: TimelineEntry {
    let date: Date
    let sections: [DaySection]
    let hasAccess: Bool
    var page = 0
}

/// The page each widget size is turned to. A turned page lasts `lifetime`, then the widget goes back to today.
enum PageStore {
    static let lifetime: TimeInterval = 15 * 60

    static func set(_ page: Int, family: String) {
        UserDefaults.standard.set(page, forKey: "page.\(family)")
        UserDefaults.standard.set(Date().timeIntervalSinceReferenceDate, forKey: "pageSetAt.\(family)")
    }

    /// The stored page and when it stops applying, if it still applies at `now`.
    static func current(family: String, now: Date) -> (page: Int, expires: Date)? {
        let page = UserDefaults.standard.integer(forKey: "page.\(family)")
        let setAt = Date(timeIntervalSinceReferenceDate: UserDefaults.standard.double(forKey: "pageSetAt.\(family)"))
        let expires = setAt.addingTimeInterval(lifetime)
        return page > 0 && expires > now ? (page, expires) : nil
    }
}

/// Runs when a page button is tapped; WidgetKit reloads the widget afterwards.
struct PageIntent: AppIntent {
    static var title: LocalizedStringResource = "Turn Page"
    static var isDiscoverable = false

    @Parameter(title: "Size") var family: String
    @Parameter(title: "Page") var page: Int

    init() {}

    init(family: String, page: Int) {
        self.family = family
        self.page = page
    }

    func perform() async throws -> some IntentResult {
        PageStore.set(page, family: family)
        return .result()
    }
}

struct Provider: AppIntentTimelineProvider {
    private func sampleEntry() -> EventsEntry {
        let now = Date()
        return EventsEntry(date: now, sections: CalendarEvents.sections(from: CalendarEvents.sample(now: now), now: now), hasAccess: true)
    }

    func placeholder(in context: Context) -> EventsEntry { sampleEntry() }

    func snapshot(for configuration: FilterIntent, in context: Context) async -> EventsEntry {
        guard CalendarEvents.hasAccess, !context.isPreview else { return sampleEntry() }
        let now = Date()
        let events = CalendarEvents.fetch(from: now, filter: configuration.filter, calendarIDs: configuration.calendarIDs)
        return EventsEntry(date: now, sections: CalendarEvents.sections(from: events, now: now), hasAccess: true)
    }

    func timeline(for configuration: FilterIntent, in context: Context) async -> Timeline<EventsEntry> {
        let now = Date()
        let hasAccess = CalendarEvents.hasAccess
        let events = CalendarEvents.fetch(from: now, filter: configuration.filter, calendarIDs: configuration.calendarIDs)

        // One entry now, one as each event ends, one at midnight.
        let calendar = Calendar.current
        let horizon = now.addingTimeInterval(24 * 3600)
        var dates: Set<Date> = [now]
        for event in events where event.end > now && event.end < horizon { dates.insert(event.end) }
        if let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) { dates.insert(midnight) }

        // A turned page applies until it expires, then the widget returns to today.
        let turned = PageStore.current(family: context.family.description, now: now)
        if let turned { dates.insert(turned.expires) }

        let entries = dates.sorted().prefix(40).map { date in
            EventsEntry(date: date, sections: CalendarEvents.sections(from: events, now: date), hasAccess: hasAccess,
                        page: turned.map { date < $0.expires ? $0.page : 0 } ?? 0)
        }
        // Calendar edits are picked up on the next reload.
        return Timeline(entries: Array(entries), policy: .after(now.addingTimeInterval(30 * 60)))
    }
}

struct CalendarListWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: EventsEntry

    var body: some View {
        if entry.hasAccess {
            EventListView(sections: entry.sections, now: entry.date, columns: family == .systemMedium ? 2 : 1, page: entry.page) { page, pageCount in
                AnyView(HStack(spacing: 12) {
                    pageButton("chevron.left", label: "Earlier events", to: page - 1, enabled: page > 0)
                    pageButton("chevron.right", label: "Later events", to: page + 1, enabled: page < pageCount - 1)
                }.offset(y: -5))
            }
            .widgetURL(CalendarEvents.calendarURL(for: entry.date))
        } else {
            Text("Open Calendar MW to allow calendar access.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private func pageButton(_ symbol: String, label: String, to page: Int, enabled: Bool) -> some View {
        Button(intent: PageIntent(family: family.description, page: page)) {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }
}

struct CalendarListWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: FilterIntent.widgetKind, intent: FilterIntent.self, provider: Provider()) { entry in
            CalendarListWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Calendar MW")
        .description("Upcoming events, with titles you choose hidden.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct CalendarListWidgetBundle: WidgetBundle {
    var body: some Widget {
        CalendarListWidget()
    }
}
