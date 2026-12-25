import SwiftUI
import WidgetKit

struct TankEntry: TimelineEntry {
    let date: Date
    let kit: Kit

    var mood: Mood { Mood(at: date) }
    var line: String {
        let hours = Int(date.timeIntervalSince1970 / 3600), lines = kit.tank.lines
        return lines[hours % lines.count]
    }
}

struct TankProvider: TimelineProvider {
    func placeholder(in context: Context) -> TankEntry { TankEntry(date: .now, kit: .of(Feed.latest, context.displaySize)) }

    func getSnapshot(in context: Context, completion: @escaping (TankEntry) -> Void) { completion(placeholder(in: context)) }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TankEntry>) -> Void) {
        let size = context.displaySize
        Task {
            let kit = Kit.of(await Feed.ask() ?? Feed.latest, size), now = Date.now
            // A new line from the crab and the light of the hour, four hours ahead. The swimming needs no entries.
            let hour = Calendar.current.dateInterval(of: .hour, for: now)?.end ?? now.addingTimeInterval(3600)
            let dates = [now] + (0 ..< 3).map { hour.addingTimeInterval(Double($0) * 3600) }
            // iOS allows a few dozen fresh looks a day.
            completion(Timeline(entries: dates.map { TankEntry(date: $0, kit: kit) }, policy: Feed.address == nil ? .atEnd : .after(now.addingTimeInterval(20 * 60))))
        }
    }
}

struct NyxTankWidget: Widget {
    private var sizes: [WidgetFamily] {
        #if NO_TALL
        [.systemSmall, .systemMedium, .systemLarge]
        #else
        [.systemSmall, .systemMedium, .systemLarge, .systemExtraLargePortrait]
        #endif
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NyxTank", provider: TankProvider()) { entry in
            TankScene(kit: entry.kit, mood: entry.mood, line: entry.line)
                .containerBackground(for: .widget) { entry.mood.water[2].color }
        }
        .configurationDisplayName("Nyx Tank")
        .description("Every container on the server is a fish.")
        .supportedFamilies(sizes)
        .contentMarginsDisabled()
        // The water is the widget, so iOS shouldn't take it away.
        .containerBackgroundRemovable(false)
    }
}

@main
struct NyxTankWidgets: WidgetBundle {
    var body: some Widget {
        NyxTankWidget()
        #if PROBE
        Probe()
        #endif
    }
}

#if PROBE
/// Only for the check on the simulated iPhone: one bare clock hand beside a running timer.
/// It tells a widget that is too heavy to move from a Home Screen that moves nothing.
struct Probe: Widget {
    struct Entry: TimelineEntry { let date: Date }
    struct Provider: TimelineProvider {
        func placeholder(in context: Context) -> Entry { Entry(date: .now) }
        func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: .now)) }
        func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
            completion(Timeline(entries: [Entry(date: .now)], policy: .never))
        }
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Probe", provider: Provider()) { entry in
            VStack {
                Rectangle().fill(.red).frame(width: 90, height: 8).hand(6)
                Text(timerInterval: entry.date ... entry.date.addingTimeInterval(3600), countsDown: false).font(.title2.monospacedDigit())
            }
            .containerBackground(.white, for: .widget)
        }
        .configurationDisplayName("Probe")
        .description("One bare hand.")
        .supportedFamilies([.systemSmall])
    }
}
#endif
