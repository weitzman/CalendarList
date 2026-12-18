import SwiftUI

/// Day headers and event rows, modeled on the Calendar app's List widget.
/// Rows flow into `columns` columns per page; `page` picks which page shows.
struct EventListView: View {
    let sections: [DaySection]
    let now: Date
    @Environment(\.colorScheme) private var colorScheme
    var columns = 1
    var page = 0
    /// Page controls for the top trailing corner, given the shown page and the page count.
    var pager: ((_ page: Int, _ pageCount: Int) -> AnyView)? = nil

    /// Room kept free beside the first row of the last column for the page controls.
    static let pagerWidth: CGFloat = 66

    private enum Row: Identifiable {
        /// `copy` is non-zero for a header repeated at the top of a later page.
        case header(Date, copy: Int)
        case event(EventItem, day: Date)
        case empty

        var id: String {
            switch self {
            case .header(let day, let copy): "h\(day.timeIntervalSinceReferenceDate)-\(copy)"
            case .event(let event, let day): "e\(event.id)-\(day.timeIntervalSinceReferenceDate)"
            case .empty: "empty"
            }
        }

        var isEvent: Bool {
            if case .event = self { return true }
            return false
        }

        var height: CGFloat {
            switch self {
            case .header: 20
            case .event(let event, _): event.isAllDay ? 24 : 42
            case .empty: 24
            }
        }
    }

    private var rows: [Row] {
        sections.flatMap { section -> [Row] in
            [.header(section.day, copy: 0)] + (section.events.isEmpty ? [.empty] : section.events.map { .event($0, day: section.day) })
        }
    }

    /// Every row laid out into pages of `columns` columns of whole rows.
    private func pages(height: CGFloat) -> [[[Row]]] {
        var cols: [[Row]] = [[]]
        var used: CGFloat = 0
        var currentDay: Date?
        let all = rows
        for (index, row) in all.enumerated() {
            var isHeader = false
            if case .header(let day, _) = row {
                isHeader = true
                currentDay = day
            }
            var needed = row.height
            // A header never sits alone at the bottom of a column.
            if isHeader, index + 1 < all.count { needed += all[index + 1].height }
            if used + needed > height, !cols[cols.count - 1].isEmpty {
                cols.append([])
                used = 0
                // A page that starts mid-day repeats that day's header.
                if (cols.count - 1) % columns == 0, !isHeader, let day = currentDay {
                    let header = Row.header(day, copy: cols.count)
                    cols[cols.count - 1].append(header)
                    used += header.height
                }
            }
            cols[cols.count - 1].append(row)
            used += row.height
        }
        return stride(from: 0, to: cols.count, by: columns).map { Array(cols[$0..<min($0 + columns, cols.count)]) }
    }

    /// Extra height for each event row so the column's rows add up to `height`.
    private static func stretch(_ rows: [Row], height: CGFloat) -> CGFloat {
        let events = rows.filter(\.isEvent).count
        let spare = height - rows.reduce(0) { $0 + $1.height }
        return events > 0 && spare > 0 ? spare / CGFloat(events) : 0
    }

    var body: some View {
        GeometryReader { geo in
            let all = pages(height: geo.size.height)
            let index = min(max(page, 0), all.count - 1)
            let cols = all[index]
            let showsPager = pager != nil && all.count > 1
            HStack(alignment: .top, spacing: 16) {
                ForEach(0..<columns, id: \.self) { column in
                    VStack(alignment: .leading, spacing: 0) {
                        if column < cols.count {
                            // A column that overflowed into another one stretches its event rows to use its full height.
                            let isFull = index < all.count - 1 || column < cols.count - 1
                            let stretch = isFull ? Self.stretch(cols[column], height: geo.size.height) : 0
                            ForEach(Array(cols[column].enumerated()), id: \.element.id) { rowIndex, row in
                                rowView(row)
                                    .padding(.trailing, showsPager && column == columns - 1 && rowIndex == 0 ? Self.pagerWidth : 0)
                                    .frame(height: row.height + (row.isEvent ? stretch : 0))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .overlay(alignment: .topTrailing) {
                if showsPager, let pager { pager(index, all.count) }
            }
        }
    }

    @ViewBuilder
    private func rowView(_ row: Row) -> some View {
        switch row {
        case .header(let day, _):
            Text(headerText(day))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Calendar.current.isDate(day, inSameDayAs: now) ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .padding(.bottom, 2)
        case .empty:
            Text("No more events today")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .event(let event, let day):
            Link(destination: CalendarEvents.calendarURL(for: max(event.start, day))) {
                if event.isAllDay {
                    Text(event.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(event.titleColor(dark: colorScheme == .dark))
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
                        .background(event.color.opacity(0.3), in: RoundedRectangle(cornerRadius: 5))
                } else {
                    let times = timeLines(event, day: day)
                    HStack(alignment: .top, spacing: 6) {
                        Capsule().fill(event.color).frame(width: 3.5)
                        Text(event.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(event.titleColor(dark: colorScheme == .dark))
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(times.first)
                                .foregroundStyle(.primary)
                            if let second = times.second {
                                Text(second)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .font(.caption2)
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize()
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(event.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
                    .padding(.vertical, 1.5)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func headerText(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDate(day, inSameDayAs: now) {
            return "TODAY"
        }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(day, inSameDayAs: tomorrow) {
            return "TOMORROW"
        }
        return day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()).uppercased()
    }

    /// The right-hand time column: start over end, adjusted for events that span days.
    private func timeLines(_ event: EventItem, day: Date) -> (first: String, second: String?) {
        let calendar = Calendar.current
        let startsToday = calendar.isDate(event.start, inSameDayAs: day)
        let endsToday = calendar.isDate(event.end, inSameDayAs: day)
        let time = Date.FormatStyle.dateTime.hour().minute()
        switch (startsToday, endsToday) {
        case (true, true): return (event.start.formatted(time), event.end.formatted(time))
        case (true, false): return (event.start.formatted(time), nil)
        case (false, true): return ("Ends", event.end.formatted(time))
        case (false, false): return ("All day", nil)
        }
    }
}
