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

/// So the action is there without setting anything up.
struct TankShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: RefreshTank(), phrases: ["Refresh the tank in \(.applicationName)"], shortTitle: "Refresh the Tank", systemImageName: "fish.fill")
    }
}
