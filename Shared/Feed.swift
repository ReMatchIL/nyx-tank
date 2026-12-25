import Foundation
import OSLog

/// Where fresher fish come from: the address in tank.json. Without one, the tank stays as it was packed.
enum Feed {
    static var address: URL? { Tank.packed.feed }
    private static let key = "last tank"

    /// The newest tank this phone has heard of.
    static var latest: Tank {
        read(key) ?? .packed
    }

    private static func read(_ key: String) -> Tank? {
        guard address != nil, let data = UserDefaults.standard.data(forKey: key), let tank = try? Tank(json: data),
              (tank.at ?? .now) > (Tank.packed.at ?? .distantPast) else { return nil }
        return tank
    }

    /// The tank a widget of this size is showing. While someone is fishing in it, it has to stay the same.
    static func shown(_ family: String) -> Tank { read("shown \(family)") ?? .packed }

    /// The newest tank, from now on the one this size shows.
    static func show(_ family: String) -> Tank {
        UserDefaults.standard.set(UserDefaults.standard.data(forKey: key), forKey: "shown \(family)")
        return shown(family)
    }

    private static let line: URLSession = {
        let how = URLSessionConfiguration.ephemeral
        how.timeoutIntervalForRequest = 9
        how.timeoutIntervalForResource = 10
        how.waitsForConnectivity = false
        how.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: how)
    }()

    /// Asks the server. Nothing when it doesn't answer, for example away from home.
    static func ask() async -> Tank? {
        guard let address else { return nil }
        do {
            let (data, reply) = try await line.data(from: address)
            guard (reply as? HTTPURLResponse)?.statusCode == 200, data.count < 100_000 else { return nil }
            var tank = try Tank(json: data)
            UserDefaults.standard.set(data, forKey: key)
            tank.at = tank.at ?? .now
            return tank
        } catch {
            Logger(subsystem: "com.yhirsh.nyxtank", category: "feed").notice("no answer: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
