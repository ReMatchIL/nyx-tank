import AppIntents
import SwiftUI

// Only in the test build: every tap leaves out another part of the tank, to see on a real iPhone what makes it slow.

enum Trial: Int, CaseIterable {
    case all = 1, noTurning, oneButton, noLight, noBubbles, noTails, shoals, oneFish

    var name: String {
        switch self {
        case .all: "everything"
        case .noTurning: "no turning"
        case .oneButton: "one button"
        case .noLight: "no light"
        case .noBubbles: "no bubbles"
        case .noTails: "no tails"
        case .shoals: "shoals"
        case .oneFish: "one fish"
        }
    }

    static func now(_ family: String) -> Trial { Trial(rawValue: UserDefaults.standard.integer(forKey: "trial \(family)")) ?? .all }
}

struct NextTrial: AppIntent {
    static let title: LocalizedStringResource = "Next test"
    static let isDiscoverable = false

    @Parameter(title: "Widget") var family: String

    init() {}
    init(_ family: String) { self.family = family }

    func perform() async throws -> some IntentResult {
        let next = Trial.now(family).rawValue % Trial.allCases.count + 1
        UserDefaults.standard.set(next, forKey: "trial \(family)")
        UserDefaults.standard.set(Date.now, forKey: "tried")
        return .result()
    }
}

/// As many buttons as the game has, or a single one.
struct TrialTouch: View {
    let size: CGSize
    let family: String
    let many: Bool

    var body: some View {
        let columns = many ? max(4, Int(size.width / 60)) : 1, rows = many ? max(3, Int(size.height / 64)) : 1
        let w = size.width / CGFloat(columns), h = size.height / CGFloat(rows)
        ForEach(0 ..< columns * rows, id: \.self) { i in
            Button(intent: NextTrial(family)) { Color.white.opacity(0.02).frame(width: w, height: h).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel("Next test")
                .position(x: (CGFloat(i % columns) + 0.5) * w, y: (CGFloat(i / columns) + 0.5) * h)
        }
        .frame(width: size.width, height: size.height)
    }
}
