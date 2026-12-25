import OSLog
import SwiftUI
import WidgetKit

struct TankEntry: TimelineEntry {
    let date: Date
    let kit: Kit
    var game = Game()
    var family = ""
    var bare = false
    var trial = Trial.all

    var mood: Mood { Mood(at: date) }
    var line: String {
        switch game.line {
        case .waiting: return "Pull when one is at the hook"
        case .missed(let excuse): return excuse
        case .caught(let fish):
            let left = kit.tank.running.count - kit.caught(Album.all)
            return fish.isWhale ? "You caught the whale?!" : left == 0 ? "That's all of them!" : "Nice. \(left) to go."
        case .idle, .album: break
        }
        if !family.isEmpty, Album.all.isEmpty { return "Tap the water to fish" }
        let hours = Int(date.timeIntervalSince1970 / 3600), lines = kit.tank.lines
        return lines[hours % lines.count]
    }
}

struct TankProvider: TimelineProvider {
    func placeholder(in context: Context) -> TankEntry { TankEntry(date: .now, kit: .of(Feed.latest, context.displaySize), bare: true) }

    func getSnapshot(in context: Context, completion: @escaping (TankEntry) -> Void) {
        completion(TankEntry(date: .now, kit: .of(Feed.latest, context.displaySize), family: context.isPreview ? "" : "\(context.family)"))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TankEntry>) -> Void) {
        let size = context.displaySize, family = "\(context.family)", real = !context.isPreview
        Task {
            // iOS draws all sizes again after a tap in one of them, and shows the answer when the last one is done.
            // So while someone plays, nobody waits for the server, and everyone keeps their fish.
            let busy = real && (UserDefaults.standard.object(forKey: "tried") as? Date ?? .distantPast).timeIntervalSinceNow > -120
            if !busy { _ = await Feed.ask() }
            // Only now, because a tap may have come while the server was thinking.
            let game = Game(), playing = busy, trial = real ? Trial.now(family) : .all
            let kit = Kit.of(playing ? Feed.shown(family) : real ? Feed.show(family) : Feed.latest, size), now = Date.now
            #if targetEnvironment(simulator)
            // For the check: where the whale should be, to compare with the pictures.
            if let g = kit.layout.groups.first(where: \.isWhale) {
                Logger(subsystem: "com.yhirsh.nyxtank", category: "whale").notice("whale \(family, privacy: .public) \(size.width)x\(size.height) cx \(g.cx) cy \(g.cy) X \(g.X) Y \(g.Y) period \(g.period) phase \(g.phase)")
            }
            #endif
            // A new line from the crab and the light of the hour, two hours ahead. The swimming needs no entries.
            let hour = Calendar.current.dateInterval(of: .hour, for: now)?.end ?? now.addingTimeInterval(3600)
            // During the game only what it needs, because every entry takes time and memory. A catch goes away by
            // itself after a few seconds. A hook or an album mostly ends with a tap, so for them iOS asks again later.
            let hours = (0 ..< (playing ? 0 : 2)).map { hour.addingTimeInterval(Double($0) * 3600) }
            let open = game.until > now, long = game.line == .waiting || game.line == .album
            let dates = [now] + (open && !long ? [game.until] : []) + hours
            // iOS allows a few dozen fresh looks a day.
            let next = now.addingTimeInterval(20 * 60)
            let policy: TimelineReloadPolicy = open && long ? .after(game.until) : Feed.address == nil && !playing ? .atEnd : .after(next)
            completion(Timeline(entries: dates.sorted().map { TankEntry(date: $0, kit: kit, game: game.at($0), family: family, trial: trial) }, policy: policy))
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
            TankScene(kit: entry.kit, mood: entry.mood, line: entry.line, game: entry.game, family: entry.family, trial: entry.trial, bare: entry.bare)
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
    var body: some Widget { NyxTankWidget() }
}
