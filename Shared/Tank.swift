import Foundation

/// One container on the server is one creature in the tank.
struct Container: Hashable, Identifiable, Sendable {
    enum State: String, Sendable { case running, asleep, crashed }
    var name: String
    var mb: Double
    var state: State

    var id: String { name }
    /// "shop-api" and "shop-web" are one family, so they get one color and swim together.
    var family: String { name.split(separator: "-").first.map(String.init) ?? name }

    var size: String {
        if mb >= 1000 { return String(format: "%.1f GB", mb / 1024) }
        if mb >= 1 { return "\(Int(mb.rounded())) MB" }
        return "\(Int((mb * 1024).rounded())) KB"
    }
}

/// What the tank shows: read from tank.json, which holds made-up fish in this repo.
struct Tank: Sendable {
    var at: Date?
    /// Where to ask for fresher fish, if there is such a place.
    var feed: URL?
    var running: [Container]
    var asleep: [Container]
    var crashed: [Container]

    var count: Int { running.count + asleep.count + crashed.count }
    var all: [Container] { running + crashed + asleep }

    private struct File: Decodable {
        var at: Double?
        var feed: String?
        var running: [String: Double]
        var asleep: [String]?
        var crashed: [String]?
    }

    init(json: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: json)
        // A tank this size is full. Longer names wouldn't fit on a tag either.
        func tidy(_ names: [String]) -> [String] { Array(Set(names.map { String($0.prefix(40)) })).sorted() }
        at = file.at.map { Date(timeIntervalSince1970: $0) }
        feed = file.feed.flatMap(URL.init(string:))
        running = file.running
            .map { Container(name: String($0.key.prefix(40)), mb: min(1_000_000, max(0, $0.value)), state: .running) }
            .sorted { $0.mb == $1.mb ? $0.name < $1.name : $0.mb > $1.mb }
        if running.count > 90 { running.removeLast(running.count - 90) }
        asleep = tidy(file.asleep ?? []).map { Container(name: $0, mb: 0, state: .asleep) }
        crashed = tidy(file.crashed ?? []).map { Container(name: $0, mb: 0, state: .crashed) }
    }

    static let empty = try! Tank(json: Data(#"{"running":{}}"#.utf8))

    /// The one that came with the app.
    static let packed: Tank = {
        guard let url = Bundle.main.url(forResource: "tank", withExtension: "json"),
              let data = try? Data(contentsOf: url), let tank = try? Tank(json: data) else { return .empty }
        return tank
    }()

    /// The whale is whoever eats at least twice as much as the next one.
    var whale: Container? {
        guard let first = running.first else { return nil }
        guard running.count > 1 else { return first }
        return first.mb >= running[1].mb * 2 ? first : nil
    }

    /// What the crab has to say. Bad news first, and then nothing else.
    var lines: [String] {
        if let dead = crashed.first {
            return [crashed.count == 1 ? "\(dead.name) is belly-up" : "\(crashed.count) are belly-up"]
        }
        guard !running.isEmpty else { return ["Nobody home"] }
        var out = ["\(count) containers. One user."]
        let total = running.reduce(0) { $0 + $1.mb }
        if let whale, total > 0 {
            let share = Int((whale.mb / total * 100).rounded())
            if share >= 15 { out.append("\(whale.name) ate \(share)% of the food") }
        }
        if let tiny = running.last, tiny.mb < 1 { out.append("\(tiny.name) lives on \(tiny.size)") }
        if total >= 1024 { out.append(String(format: "%.1f GB of fish in here", total / 1024)) }
        if asleep.count > 1 { out.append("\(asleep.count) asleep. Let them.") }
        let families = Dictionary(grouping: running, by: \.family).filter { $0.value.count > 2 }
        if let big = families.max(by: { ($0.value.count, $1.key) < ($1.value.count, $0.key) }) {
            out.append("\(big.key) is a family of \(big.value.count)")
        }
        return out
    }
}
