import AppIntents
import UIKit
import WidgetKit

/// A calendar the widget can be limited to.
struct CalendarEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Calendar"
    static var defaultQuery = CalendarQuery()

    let id: String
    let title: String
    let source: String
    var red = 0.5
    var green = 0.5
    var blue = 0.5

    /// The calendar's name beside a dot in its color.
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", image: .init(data: dot))
    }

    /// A filled circle drawn in the calendar's color. A tinted symbol is not used because the picker recolors symbols.
    private var dot: Data {
        let color = UIColor(red: red, green: green, blue: blue, alpha: 1)
        return UIGraphicsImageRenderer(size: CGSize(width: 44, height: 44)).pngData { context in
            color.setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 6, y: 6, width: 32, height: 32))
        }
    }

    init(_ info: CalendarEvents.CalendarInfo) {
        id = info.id
        title = info.title
        source = info.source
        red = info.red
        green = info.green
        blue = info.blue
    }
}

struct CalendarQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [CalendarEntity] {
        CalendarEvents.calendars().filter { identifiers.contains($0.id) }.map(CalendarEntity.init)
    }

    /// The picker's list, grouped by account the way the Calendar app lists calendars.
    func suggestedEntities() async throws -> IntentItemCollection<CalendarEntity> {
        var sections: [IntentItemSection<CalendarEntity>] = []
        var group: [CalendarEntity] = []
        var groupName = ""
        func close() {
            if !group.isEmpty { sections.append(IntentItemSection("\(groupName)", items: group)) }
        }
        // calendars() is already sorted by account, then by name.
        for info in CalendarEvents.calendars() {
            if info.source != groupName {
                close()
                group = []
                groupName = info.source
            }
            group.append(CalendarEntity(info))
        }
        close()
        return IntentItemCollection(sections: sections)
    }
}

/// Edit Widget options. Shared with the app so its preview can read a placed widget's settings.
struct FilterIntent: WidgetConfigurationIntent {
    static let widgetKind = "CalendarListWidget"

    static var title: LocalizedStringResource = "Calendar MW"
    static var description = IntentDescription("Upcoming events, with titles you choose hidden.")

    /// Empty means every calendar.
    @Parameter(title: "Calendars")
    var calendars: [CalendarEntity]?

    var calendarIDs: Set<String> { Set((calendars ?? []).map(\.id)) }

    @Parameter(title: "Hide titles containing", default: "Busy")
    var hiddenText: String?

    @Parameter(title: "Match case", default: true)
    var matchCase: Bool

    var filter: TitleFilter { TitleFilter(text: hiddenText ?? "", matchCase: matchCase) }
}
