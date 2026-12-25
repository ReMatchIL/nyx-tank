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
            Dials()
                .containerBackground(for: .widget) { Color.black }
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
    var body: some Widget { NyxTankWidget() }
}

/// Eight hands with known periods, to read off where iOS starts counting.
struct Dials: View {
    static let periods: [Double] = [10, 37, 74, 101.3]
    static let zones = ["UTC", "Asia/Jerusalem"]
    var body: some View {
        VStack(spacing: 10) {
            ForEach(0 ..< 2, id: \.self) { z in
                HStack(spacing: 10) {
                    ForEach(0 ..< 4, id: \.self) { i in
                        ZStack {
                            Color.black
                            Circle().fill(.red).frame(width: 12, height: 12).offset(y: -26)
                                .frame(width: 66, height: 66)
                                .clockHandRotationEffect(period: .custom(Self.periods[i]), in: TimeZone(identifier: Self.zones[z])!)
                            Circle().fill(z == 0 && i == 0 ? .green : .blue).frame(width: 10, height: 10)
                        }
                        .frame(width: 66, height: 66)
                    }
                }
            }
        }
    }
}
