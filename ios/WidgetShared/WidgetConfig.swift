import AppIntents
import WidgetKit

/// A pet you can put on a widget (iOS's "Edit Widget" lists your adopted pets).
struct PetEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Pet"
    static var defaultQuery = PetQuery()

    var id: String
    var name: String
    private var picture: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(named: "pet_\(picture)_idle"))
    }

    init(id: String, state st: WidgetStore.AppState = WidgetStore.state()) {
        self.id = id
        if id == WidgetStore.autoPet {
            let now = WidgetStore.petFor(configured: nil, st)
            name = now.map { st.nameOf($0) } ?? "Your pet"
            picture = now ?? "cat"
        } else {
            name = st.nameOf(id)
            picture = id
        }
    }
}

struct PetQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [PetEntity] {
        let st = WidgetStore.state()
        return identifiers.filter { $0 == WidgetStore.autoPet || WidgetPets.byId($0) != nil }.map { PetEntity(id: $0, state: st) }
    }

    func suggestedEntities() async throws -> [PetEntity] {
        let st = WidgetStore.state()
        return st.adopted.filter { WidgetPets.byId($0) != nil }.map { PetEntity(id: $0, state: st) }
    }

    /// Never empty: Edit Widget would show a bare "Pet" instead of a name.
    func defaultResult() async -> PetEntity? {
        let st = WidgetStore.state()
        return PetEntity(id: WidgetStore.petFor(configured: nil, st) ?? WidgetStore.autoPet, state: st)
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
