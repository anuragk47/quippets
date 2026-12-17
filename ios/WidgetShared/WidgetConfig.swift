import AppIntents
import WidgetKit

/// A pet you can put on a widget (iOS's "Edit Widget" lists your adopted pets).
struct PetEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Pet"
    static var defaultQuery = PetQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(named: "pet_\(id)_idle"))
    }

    init(id: String, state st: WidgetStore.AppState = WidgetStore.state()) {
        self.id = id
        name = st.nameOf(id)
    }
}

struct PetQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [PetEntity] {
        let st = WidgetStore.state()
        return identifiers.filter { WidgetPets.byId($0) != nil }.map { PetEntity(id: $0, state: st) }
    }

    func suggestedEntities() async throws -> [PetEntity] {
        let st = WidgetStore.state()
        return st.adopted.filter { WidgetPets.byId($0) != nil }.map { PetEntity(id: $0, state: st) }
    }

    func defaultResult() async -> PetEntity? {
        let st = WidgetStore.state()
        return WidgetStore.petFor(configured: nil, st).map { PetEntity(id: $0, state: st) }
    }
}

/// One widget's settings: who lives there. What the pet says comes from its
/// page in the app.
struct QuippetsWidgetConfig: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Pick a pet"
    static var description = IntentDescription("Who lives on this widget.")

    @Parameter(title: "Pet")
    var pet: PetEntity?

    init() {}
}
