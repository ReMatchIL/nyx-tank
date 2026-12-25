import AppIntents
import WidgetKit

/// For the Shortcuts app and its automations: the widgets ask the server now instead of at their next turn.
struct RefreshTank: AppIntent {
    static let title: LocalizedStringResource = "Refresh the Tank"
    static let description = IntentDescription("The fish on your Home Screen get the newest numbers from the server.")

    func perform() async throws -> some IntentResult {
        // For the app itself. The widgets ask on their own when they are drawn again.
        _ = await Feed.ask()
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// The same for the chess clock, on its own, so that the tank keeps its few refreshes a day.
struct RefreshTurn: AppIntent {
    static let title: LocalizedStringResource = "Refresh Whose Turn"
    static let description = IntentDescription("The chess clock on your Home Screen looks again how your project stands.")

    func perform() async throws -> some IntentResult {
        WidgetCenter.shared.reloadTimelines(ofKind: "WhoseTurn")
        return .result()
    }
}

/// So the action is there without setting anything up.
struct TankShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: RefreshTank(), phrases: ["Refresh the tank in \(.applicationName)"], shortTitle: "Refresh the Tank", systemImageName: "fish.fill")
        AppShortcut(intent: RefreshTurn(), phrases: ["Refresh whose turn in \(.applicationName)"], shortTitle: "Refresh Whose Turn", systemImageName: "clock.fill")
    }
}
