import AppIntents

/// A project in the list under Edit Widget.
struct ProjectChoice: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Project"
    static let defaultQuery = ProjectChoices()

    let id: String
    let name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct ProjectChoices: EntityQuery {
    private var all: [ProjectChoice] { Board.projects.map { ProjectChoice(id: $0.id, name: $0.name) } }

    /// Also the ones the server doesn't mention now, or the widget would forget what was picked.
    func entities(for ids: [String]) async throws -> [ProjectChoice] {
        let all = all
        return ids.compactMap { id in all.first { $0.id == id } ?? (Line.isReal ? ProjectChoice(id: id, name: id) : nil) }
    }
    func suggestedEntities() async throws -> [ProjectChoice] {
        await Line.ask()
        return all
    }
    func defaultResult() async -> ProjectChoice? { all.first }
}

struct PickProject: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Pick a project"

    @Parameter(title: "Project") var project: ProjectChoice?
}

/// The round arrow on the widget.
struct LookAgain: AppIntent {
    static let title: LocalizedStringResource = "Look again"
    static let isDiscoverable = false

    @Parameter(title: "Project") var project: String

    init() {}
    init(_ project: String) { self.project = project }

    func perform() async throws -> some IntentResult {
        Board.playNext(project)
        return .result()
    }
}
