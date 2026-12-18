import EventKit
import SwiftUI
import UIKit

struct EventItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let red: Double
    let green: Double
    let blue: Double

    var color: Color { Color(red: red, green: green, blue: blue) }

    /// The calendar color shifted toward black (light mode) or white (dark mode) so titles stay readable on the tinted row.
    func titleColor(dark: Bool) -> Color {
        let target: Double = dark ? 1 : 0
        let amount = dark ? 0.55 : 0.5
        func mix(_ value: Double) -> Double { value + (target - value) * amount }
        return Color(red: mix(red), green: mix(green), blue: mix(blue))
    }
}

struct DaySection: Identifiable, Hashable, Sendable {
    let day: Date
    let events: [EventItem]
    var id: Date { day }
}

/// Hides events whose title contains `text`.
struct TitleFilter: Hashable, Sendable {
    var text: String = ""
    var matchCase: Bool = true

    func hides(_ title: String) -> Bool {
        let needle = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return false }
        return matchCase ? title.contains(needle) : title.localizedCaseInsensitiveContains(needle)
    }
}

enum CalendarEvents {
    static let dayCount = 30

    static var hasAccess: Bool {
        EKEventStore.authorizationStatus(for: .event) == .fullAccess
    }

    struct CalendarInfo: Hashable, Sendable {
        let id: String
        let title: String
        let source: String
        /// Sorts the device's own calendars first and subscribed ones last.
        let sourceRank: Int
        let red: Double
        let green: Double
        let blue: Double
    }

    /// The account heading a calendar is listed under.
    private static func sourceName(_ source: EKSource?) -> (name: String, rank: Int) {
        guard let source else { return ("Other", 2) }
        switch source.sourceType {
        case .local:
            let device = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : UIDevice.current.userInterfaceIdiom == .mac ? "Mac" : "iPhone"
            return ("On My \(device)", 0)
        case .subscribed: return ("Subscribed", 2)
        case .birthdays: return ("Other", 2)
        default: return (source.title.isEmpty ? "Other" : source.title, 1)
        }
    }

    /// Every event calendar on the device, for the widget's calendar picker.
    static func calendars() -> [CalendarInfo] {
        guard hasAccess else { return [] }
        return EKEventStore().calendars(for: .event)
            .map { calendar in
                let source = sourceName(calendar.source)
                var r: CGFloat = 0.5, g: CGFloat = 0.5, b: CGFloat = 0.5, a: CGFloat = 1
                UIColor(cgColor: calendar.cgColor).getRed(&r, green: &g, blue: &b, alpha: &a)
                return CalendarInfo(id: calendar.calendarIdentifier, title: calendar.title, source: source.name,
                                    sourceRank: source.rank, red: r, green: g, blue: b)
            }
            .sorted { ($0.sourceRank, $0.source, $0.title) < ($1.sourceRank, $1.source, $1.title) }
    }

    /// Events from the start of today through the next `dayCount` days, minus filtered titles.
    /// An empty `calendarIDs` means every calendar.
    static func fetch(from now: Date, filter: TitleFilter, calendarIDs: Set<String> = [], calendar: Calendar = .current) -> [EventItem] {
        guard hasAccess else { return [] }
        let store = EKEventStore()
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: dayCount, to: start)!
        // If none of the chosen calendars still exist, fall back to all of them.
        let chosen = store.calendars(for: .event).filter { calendarIDs.contains($0.calendarIdentifier) }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: chosen.isEmpty ? nil : chosen)
        return store.events(matching: predicate)
            .filter { event in
                let declined = event.attendees?.first(where: \.isCurrentUser)?.participantStatus == .declined
                return event.status != .canceled && !declined && !filter.hides(event.title ?? "")
            }
            .map { event in
                var r: CGFloat = 0.5, g: CGFloat = 0.5, b: CGFloat = 0.5, a: CGFloat = 1
                UIColor(cgColor: event.calendar.cgColor).getRed(&r, green: &g, blue: &b, alpha: &a)
                return EventItem(
                    id: "\(event.eventIdentifier ?? UUID().uuidString)-\(event.startDate.timeIntervalSinceReferenceDate)",
                    title: event.title ?? "New Event",
                    start: event.startDate,
                    end: event.endDate,
                    isAllDay: event.isAllDay,
                    red: r, green: g, blue: b
                )
            }
    }

    /// Groups events by day as of `now`. Today is always present, even when empty; ended events are dropped.
    static func sections(from events: [EventItem], now: Date, calendar: Calendar = .current) -> [DaySection] {
        let today = calendar.startOfDay(for: now)
        return (0..<dayCount).compactMap { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: today)!
            let next = calendar.date(byAdding: .day, value: 1, to: day)!
            let items = events
                .filter { $0.start < next && $0.end > day && $0.end > now }
                .sorted { ($0.isAllDay ? 0 : 1, $0.start, $0.title) < ($1.isAllDay ? 0 : 1, $1.start, $1.title) }
            return items.isEmpty && offset > 0 ? nil : DaySection(day: day, events: items)
        }
    }

    static func calendarURL(for date: Date) -> URL {
        URL(string: "calshow:\(Int(date.timeIntervalSinceReferenceDate))")!
    }

    static func sample(now: Date, calendar: Calendar = .current) -> [EventItem] {
        let hour = calendar.dateInterval(of: .hour, for: now)!.end
        func item(_ title: String, _ offset: Double, _ length: Double, _ rgb: (Double, Double, Double), allDay: Bool = false) -> EventItem {
            let start = hour.addingTimeInterval(offset * 3600)
            return EventItem(id: title, title: title, start: start, end: start.addingTimeInterval(length * 3600),
                             isAllDay: allDay, red: rgb.0, green: rgb.1, blue: rgb.2)
        }
        return [
            item("Team standup", 0, 0.5, (0.2, 0.55, 0.95)),
            item("Lunch with Sam", 2, 1, (0.3, 0.75, 0.4)),
            item("Design review", 24, 1, (0.2, 0.55, 0.95)),
            item("Dentist", 27, 1, (0.95, 0.35, 0.3)),
            item("Planning", 48, 2, (0.65, 0.4, 0.9)),
        ]
    }
}
