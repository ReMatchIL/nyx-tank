import Foundation

/// Who has to do something next.
enum Side: String { case you, claude }

/// Something that waits, and since when.
struct Waiting: Hashable {
    let side: Side
    let what: String
    let since: Date
}

/// One Claude project, the way the clock shows it.
struct Project: Identifiable {
    let id: String
    let name: String
    /// Nothing here means nobody waits for anybody.
    let turn: Waiting?
    var others: [Waiting] = []
    /// Said in place of "nobody is waiting", when there is a reason that we don't know.
    var note: String?

    /// From this moment the flag is down.
    var flagFalls: Date? { turn?.side == .you ? turn?.since.addingTimeInterval(3600) : nil }
}

/// Where the clock gets its projects: from the server if turn.json names one. If not they are made up,
/// and "Look again" plays the next move, so that you can see the turn change hands.
enum Board {
    private struct Story {
        let id: String, name: String
        /// Minutes it has been waiting when the widget first appears.
        let head: Double
        let moves: [(Side?, String)]
        var others: [(Side, String, Double)] = []
    }

    private static let stories = [
        Story(id: "bakery", name: "Moon Bakery", head: 23.7,
              moves: [(.you, "Vanilla or black sesame frosting on the moon cake?"), (.claude, "Frosting the moon cake"), (nil, "")],
              others: [(.claude, "Oven timer page", 4.2)]),
        Story(id: "garden", name: "Robot Garden", head: 6.1,
              moves: [(.claude, "Teaching the watering robot to skip rainy days"), (.you, "Should it water the cactus at all?"), (nil, "")],
              others: [(.claude, "Seed catalog", 2.5)]),
        Story(id: "boats", name: "Paper Boats", head: 72.5,
              moves: [(.you, "Can I use blue paper for the harbor race?"), (.claude, "Folding the blue fleet"), (nil, "")],
              others: [(.you, "Pick a sail shape", 38), (.claude, "Race poster", 11.8)]),
        Story(id: "library", name: "Night Library", head: 0,
              moves: [(nil, ""), (.you, "Should the owl get a library card?"), (.claude, "Printing the owl's card")]),
    ]

    private static let memory = UserDefaults.standard

    /// The moment the made-up projects began, so that their clocks keep running between two looks.
    private static var began: Date {
        if let date = memory.object(forKey: "began") as? Date { return date }
        let now = Date.now
        memory.set(now, forKey: "began")
        return now
    }

    static var projects: [Project] { Line.isReal ? Line.latest : madeUp }

    private static var madeUp: [Project] {
        let began = Self.began
        return stories.map { story in
            let played = memory.integer(forKey: "move \(story.id)"), (side, what) = story.moves[played % story.moves.count]
            let since = memory.object(forKey: "since \(story.id)") as? Date ?? began.addingTimeInterval(-story.head * 60)
            return Project(
                id: story.id, name: story.name,
                turn: side.map { Waiting(side: $0, what: what, since: since) },
                others: side == nil ? [] : story.others.map { Waiting(side: $0.0, what: $0.1, since: began.addingTimeInterval(-$0.2 * 60)) })
        }
    }

    static func project(_ id: String?, name: String? = nil) -> Project {
        let all = projects
        if let found = all.first(where: { $0.id == id }) { return found }
        // Picked, but the server doesn't mention it. Another project in its place would be a lie.
        if let id, Line.isReal { return Project(id: id, name: name ?? id, turn: nil, note: "The server doesn't mention this project.") }
        return all.first ?? Project(id: "", name: "Whose Turn", turn: nil, note: "No word from the server yet.")
    }

    static func playNext(_ id: String) {
        guard !Line.isReal else { return }
        memory.set(memory.integer(forKey: "move \(id)") + 1, forKey: "move \(id)")
        memory.set(Date.now, forKey: "since \(id)")
    }
}
