import EventKit
import SwiftUI
import WidgetKit

@main
struct CalendarListApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var hasAccess = CalendarEvents.hasAccess
    @State private var sections: [DaySection] = []
    @State private var now = Date()

    // The first placed widget's settings; the widget's defaults until one is placed.
    @State private var filter = TitleFilter(text: "Busy")
    @State private var calendarIDs: Set<String> = []
    @State private var hasWidget = false

    private var previewTitle: String {
        let needle = filter.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return needle.isEmpty ? "Preview" : "Preview, hiding “\(needle)”"
    }

    private var previewFooter: String {
        let calendars = calendarIDs.isEmpty ? "All calendars" : "\(calendarIDs.count) selected calendar\(calendarIDs.count == 1 ? "" : "s")"
        return hasWidget ? "\(calendars), from your widget’s settings." : "\(calendars). Add the widget to preview its settings here."
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Calendar access") {
                    if hasAccess {
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Allow Calendar Access") { Task { await requestAccess() } }
                    }
                }
                Section("Set the filter") {
                    Text("Add the Calendar MW widget to your Home Screen. Touch and hold it, tap Edit Widget, and enter the text to hide. Events whose title contains that text are left out. The default is “Busy”.")
                        .font(.callout)
                }
                if hasAccess {
                    Section {
                        EventListView(sections: sections, now: now)
                            .frame(height: 330)
                    } header: {
                        Text(previewTitle)
                    } footer: {
                        Text(previewFooter)
                    }
                }
            }
            .navigationTitle("Calendar MW")
        }
        .onAppear(perform: refresh)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in refresh() }
        // Taps on widget rows arrive here; pass them on to the Calendar app.
        .onOpenURL { url in
            if url.scheme == "calshow" { openURL(url) }
        }
    }

    private func requestAccess() async {
        _ = try? await EKEventStore().requestFullAccessToEvents()
        refresh()
    }

    private func refresh() {
        now = Date()
        hasAccess = CalendarEvents.hasAccess
        reloadPreview()
        WidgetCenter.shared.reloadAllTimelines()
        // Pick up the settings of the first Calendar MW widget on the Home Screen.
        WidgetCenter.shared.getCurrentConfigurations { result in
            let intent = (try? result.get())?
                .first { $0.kind == FilterIntent.widgetKind }?
                .widgetConfigurationIntent(of: FilterIntent.self)
            DispatchQueue.main.async {
                hasWidget = intent != nil
                filter = intent?.filter ?? TitleFilter(text: "Busy")
                calendarIDs = intent?.calendarIDs ?? []
                reloadPreview()
            }
        }
    }

    private func reloadPreview() {
        sections = CalendarEvents.sections(
            from: CalendarEvents.fetch(from: now, filter: filter, calendarIDs: calendarIDs), now: now)
    }
}
