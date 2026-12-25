import OSLog
import SwiftUI
import WidgetKit

struct TankEntry: TimelineEntry {
    let date: Date
    let kit: Kit
    var game = Game()
    var family = ""
    var bare = false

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
            // Someone is playing: the same fish as before, and no waiting for the server.
            if !real || !Game.now(family).isPlayed { _ = await Feed.ask() }
            // Only now, because a tap may have come while the server was thinking.
            let game = real ? Game.now(family) : Game(), playing = game.isPlayed
            let kit = Kit.of(playing ? Feed.shown(family) : real ? Feed.show(family) : Feed.latest, size), now = Date.now
            #if targetEnvironment(simulator)
            // For the check: where the whale should be, to compare with the pictures.
            if let g = kit.layout.groups.first(where: \.isWhale) {
                Logger(subsystem: "com.yhirsh.nyxtank", category: "whale").notice("whale \(family, privacy: .public) \(size.width)x\(size.height) cx \(g.cx) cy \(g.cy) X \(g.X) Y \(g.Y) period \(g.period) phase \(g.phase)")
            }
            #endif
            // A new line from the crab and the light of the hour, two hours ahead. The swimming needs no entries.
            let hour = Calendar.current.dateInterval(of: .hour, for: now)?.end ?? now.addingTimeInterval(3600)
            // During the game only what it needs: it has to be quick, and every entry takes memory.
            let hours = (0 ..< (playing ? 0 : 2)).map { hour.addingTimeInterval(Double($0) * 3600) }
            let dates = ([now] + (game.until > now ? [game.until] : []) + hours).sorted()
            // iOS allows a few dozen fresh looks a day.
            completion(Timeline(entries: dates.map { TankEntry(date: $0, kit: kit, game: game.at($0), family: family) }, policy: Feed.address == nil ? .atEnd : .after(now.addingTimeInterval(20 * 60))))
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
            TankScene(kit: entry.kit, mood: entry.mood, line: entry.line, game: entry.game, family: entry.family, bare: entry.bare)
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
