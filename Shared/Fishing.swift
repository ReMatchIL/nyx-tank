import AppIntents
import SwiftUI
import WidgetKit

// The fishing game. A tap in the water drops a hook, the next tap pulls it up. iOS tells a widget nothing about
// where its moving parts are, but they turn by the clock, so the time of the tap says who was at the hook.

/// How far a hand has turned. The same sum iOS does for the hands in Hand.swift.
enum Clock {
    static func turn(_ period: Double, at date: Date) -> Double {
        let zone = Double(TimeZone.current.secondsFromGMT(for: date))
        return ((date.timeIntervalSinceReferenceDate + zone) / period).truncatingRemainder(dividingBy: 1) * 2 * .pi
    }
}

/// What the line is doing, for one widget size.
struct Game: Codable, Equatable {
    struct Fish: Codable, Equatable {
        var name: String, size: String, isWhale: Bool
        /// How often it was caught, this time included.
        var times: Int
    }

    enum Line: Codable, Equatable {
        case idle
        case waiting
        case caught(Fish)
        case missed(String)
        /// Everyone caught so far.
        case album
    }

    var line = Line.idle
    /// Where the hook hangs.
    var x: CGFloat = 0, y: CGFloat = 0
    var since = Date.distantPast, until = Date.distantPast

    /// By then the hook is up again and the water is calm.
    func at(_ date: Date) -> Game { date < until ? self : Game() }

    /// Up to a few seconds after the last tap.
    var isPlayed: Bool { until > .now || since.timeIntervalSinceNow > -5 }

    /// Someone plays in a widget of any size.
    static var isOn: Bool {
        UserDefaults.standard.dictionaryRepresentation().keys.contains { $0.hasPrefix("game ") && now(String($0.dropFirst(5))).isPlayed }
    }

    static func now(_ family: String) -> Game {
        guard let data = UserDefaults.standard.data(forKey: "game \(family)"),
              let game = try? JSONDecoder().decode(Game.self, from: data) else { return Game() }
        return game
    }

    static func set(_ line: Line, x: CGFloat = 0, y: CGFloat = 0, for seconds: Double, _ family: String) {
        let game = Game(line: line, x: x, y: y, since: .now, until: .now.addingTimeInterval(seconds))
        UserDefaults.standard.set(try? JSONEncoder().encode(game), forKey: "game \(family)")
    }
}

/// Everyone ever caught, and how often. All sizes fill the same album.
enum Album {
    private static let key = "album"
    static var all: [String: Int] { UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:] }

    static func add(_ name: String) -> Int {
        var album = all
        album[name, default: 0] += 1
        UserDefaults.standard.set(album, forKey: key)
        return album[name]!
    }
}

// MARK: Who is at the hook

extension Layout {
    /// Where the middle of a school is, and which way it looks. The same oval as `swims`.
    func whereabouts(_ g: Group, at date: Date) -> (x: CGFloat, y: CGFloat, way: CGFloat) {
        let a = g.phase + Clock.turn(g.period, at: date)
        return (g.cx + g.X * CGFloat(cos(a)), g.cy + g.Y * CGFloat(sin(a)), sin(a) < 0 ? 1 : -1)
    }

    /// Whose mouth is at the hook. The whale has to be met right at the mouth, everyone else is easier.
    func bite(_ x: CGFloat, _ y: CGFloat, at date: Date) -> Member? {
        var best: Member?, least: CGFloat = 1
        for g in groups {
            let here = whereabouts(g, at: date)
            for m in g.members {
                // Who swims alone is drawn in a mirror when it turns. In a school everyone keeps their place.
                let mx = here.x + (g.members.count == 1 ? here.way * m.x : m.x) + here.way * m.s * (g.isWhale ? 0.9 : 0.55)
                let my = here.y + m.y
                let far = max(abs(mx - x) / (g.isWhale ? 0.2 * m.s : 0.75 * m.s + 7), abs(my - y) / (g.isWhale ? 0.32 * m.s : 0.55 * m.s + 7))
                if far < least { (best, least) = (m, far) }
            }
        }
        return best
    }

    /// A hook in the middle of nowhere catches nothing, so it goes to the depth of the nearest lane.
    func depth(_ x: CGFloat, _ y: CGFloat, within reach: CGFloat) -> CGFloat {
        let lanes = groups.filter { abs($0.cx - x) < 0.85 * $0.X }.map(\.cy)
        guard let lane = lanes.min(by: { abs($0 - y) < abs($1 - y) }), abs(lane - y) < reach else { return y }
        return lane
    }

    /// Who it would have been a moment earlier or later.
    func excuse(_ x: CGFloat, _ y: CGFloat, at date: Date) -> String {
        for step in 1 ... 30 {
            let s = Double(step) / 10
            if let m = bite(x, y, at: date.addingTimeInterval(-s)) { return String(format: "%.1f s too late for %@", s, m.c.name) }
            if let m = bite(x, y, at: date.addingTimeInterval(s)) { return String(format: "%.1f s too early for %@", s, m.c.name) }
        }
        return "Nothing but water"
    }
}

// MARK: What a tap does

// Apple wants these in the app and in the widget, although they run in the widget.

/// Drops the hook. It carries the widget's size along, because an intent can't ask for it.
struct Cast: AppIntent {
    static let title: LocalizedStringResource = "Drop the hook"
    static let isDiscoverable = false

    @Parameter(title: "Widget") var family: String
    @Parameter(title: "Width") var w: Double
    @Parameter(title: "Height") var h: Double
    @Parameter(title: "Across") var x: Double
    @Parameter(title: "Down") var y: Double
    @Parameter(title: "Reach") var reach: Double

    init() {}
    init(_ family: String, _ size: CGSize, x: CGFloat, y: CGFloat, reach: CGFloat) {
        self.family = family
        w = Double(size.width); h = Double(size.height)
        self.x = Double(x); self.y = Double(y); self.reach = Double(reach)
    }

    func perform() async throws -> some IntentResult {
        let layout = Layout(Feed.shown(family), size: CGSize(width: w, height: h))
        Game.set(.waiting, x: x, y: layout.depth(x, y, within: reach), for: 300, family)
        return .result()
    }
}

/// Pulls it up.
struct Reel: AppIntent {
    static let title: LocalizedStringResource = "Pull the hook up"
    static let isDiscoverable = false

    @Parameter(title: "Widget") var family: String
    @Parameter(title: "Width") var w: Double
    @Parameter(title: "Height") var h: Double

    init() {}
    init(_ family: String, _ size: CGSize) {
        self.family = family
        w = Double(size.width); h = Double(size.height)
    }

    func perform() async throws -> some IntentResult {
        // The finger was a little earlier than this line.
        let tapped = Date.now.addingTimeInterval(-0.1), game = Game.now(family).at(tapped)
        // A second tap before the widget has drawn the first one.
        guard game.line == .waiting else { return .result() }
        let tank = Feed.shown(family), layout = Layout(tank, size: CGSize(width: w, height: h))
        if let m = layout.bite(game.x, game.y, at: tapped) {
            let fish = Game.Fish(name: m.c.name, size: m.c.size, isWhale: m.c == tank.whale, times: Album.add(m.c.name))
            Game.set(.caught(fish), x: game.x, y: game.y, for: 9, family)
        } else {
            Game.set(.missed(layout.excuse(game.x, game.y, at: tapped)), x: game.x, y: game.y, for: 6, family)
        }
        return .result()
    }
}

/// Opens the album, or puts it away.
struct ShowAlbum: AppIntent {
    static let title: LocalizedStringResource = "Show the album"
    static let isDiscoverable = false

    @Parameter(title: "Widget") var family: String
    @Parameter(title: "Open") var open: Bool

    init() {}
    init(_ family: String, open: Bool) {
        self.family = family
        self.open = open
    }

    func perform() async throws -> some IntentResult {
        Game.set(open ? .album : .idle, for: open ? 60 : 0, family)
        return .result()
    }
}
