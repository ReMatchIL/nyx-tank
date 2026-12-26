import Foundation
import OSLog
import WidgetKit

/// The line to the server. turn.json says where it is, and in this repo it says nothing: then the projects are made up.
enum Line {
    private struct Settings: Decodable { var feed: String?, key: String? }

    private static let settings: Settings = {
        guard let url = Bundle.main.url(forResource: "turn", withExtension: "json"), let data = try? Data(contentsOf: url),
              let settings = try? JSONDecoder().decode(Settings.self, from: data) else { return Settings() }
        return settings
    }()

    static var address: URL? { settings.feed.flatMap(URL.init(string:)) }
    static var isReal: Bool { address != nil }

    private static let log = Logger(subsystem: "com.yhirsh.nyxtank", category: "turn")
    private static let memory = UserDefaults.standard

    private static let session: URLSession = {
        let how = URLSessionConfiguration.ephemeral
        how.timeoutIntervalForRequest = 8
        how.timeoutIntervalForResource = 9
        how.waitsForConnectivity = false
        how.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: how)
    }()

    private static func send(_ url: URL, _ body: Data? = nil) async -> Data? {
        var ask = URLRequest(url: url)
        if let key = settings.key { ask.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        if let body {
            ask.httpMethod = "POST"
            ask.httpBody = body
            ask.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        do {
            let (data, reply) = try await session.data(for: ask)
            guard let status = (reply as? HTTPURLResponse)?.statusCode, 200 ..< 300 ~= status, data.count < 200_000 else { return nil }
            return data
        } catch {
            log.notice("no answer: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    // MARK: The projects

    /// The last answer, also when the server can't be reached now.
    static var latest: [Project] { (memory.data(forKey: "board").flatMap { try? JSONDecoder().decode(File.self, from: $0) })?.all ?? [] }
    /// How fresh the last answer is. The server may have it from someone who looked earlier.
    static var heard: Date? { memory.object(forKey: "heard") as? Date }

    /// Says when it's worth asking again: soon after a failure, but not again and again while the phone is away from home.
    @discardableResult
    static func ask() async -> TimeInterval {
        let usual: TimeInterval = 20 * 60
        guard let address else { return usual }
        var answer = await send(address)
        // The very first try can time out while iOS is still waking everything up.
        if answer == nil, heard == nil { answer = await send(address) }
        guard let data = answer, let file = try? JSONDecoder().decode(File.self, from: data) else {
            let failed = min(memory.integer(forKey: "failed"), 5)
            memory.set(failed + 1, forKey: "failed")
            return min(usual, 120 * pow(2, Double(failed)))
        }
        memory.set(0, forKey: "failed")
        memory.set(data, forKey: "board")
        memory.set(min(.now, file.at.map(Date.init(timeIntervalSince1970:)) ?? .now), forKey: "heard")
        return usual
    }

    private struct File: Decodable {
        struct Item: Decodable {
            var side: String, what: String, since: Double
            var waiting: Waiting? {
                Side(rawValue: side).map { Waiting(side: $0, what: String(what.prefix(300)), since: min(.now, Date(timeIntervalSince1970: since))) }
            }
        }
        struct Entry: Decodable { var id: String, name: String, turn: Item?, others: [Item]? }
        var at: Double?
        var projects: [Entry]

        var all: [Project] {
            projects.prefix(100).map {
                Project(id: $0.id, name: String($0.name.prefix(80)), turn: $0.turn?.waiting, others: ($0.others ?? []).compactMap(\.waiting))
            }
        }
    }

    // MARK: Push

    /// Tells the server how to reach this phone. Again after a day, in case the server forgot.
    static func report(_ token: Data?) async {
        guard let address, let token else { return }
        let hex = token.map { String(format: "%02x", $0) }.joined()
        if memory.string(forKey: "token") == hex, let told = memory.object(forKey: "told") as? Date, told > .now.addingTimeInterval(-86_400) { return }
        guard let body = try? JSONEncoder().encode(["token": hex]),
              await send(address.deletingLastPathComponent().appending(path: "phone"), body) != nil else { return }
        memory.set(hex, forKey: "token")
        memory.set(Date.now, forKey: "told")
        log.notice("the server knows this phone")
    }
}

/// iOS calls this when the phone gets an address for widget push. That needs an app signed with the push entitlement.
struct TurnPush: WidgetPushHandler {
    func pushTokenDidChange(_ pushInfo: WidgetPushInfo, widgets: [WidgetInfo]) {
        let token = pushInfo.token
        Task { await Line.report(token) }
    }
}
