import Foundation
import OSLog

/// Where fresher fish come from: the address in tank.json. Without one, the tank stays as it was packed.
enum Feed {
    static var address: URL? { Tank.packed.feed }
    private static let key = "last tank"

    /// The newest tank this phone has heard of.
    static var latest: Tank {
        guard address != nil, let data = UserDefaults.standard.data(forKey: key), let tank = try? Tank(json: data),
              (tank.at ?? .now) > (Tank.packed.at ?? .distantPast) else { return .packed }
        return tank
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
