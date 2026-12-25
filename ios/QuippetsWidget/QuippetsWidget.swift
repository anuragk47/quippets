import AppIntents
import SwiftUI
import WidgetKit

/// The home-screen widget: Wide, Large and (on iPad) Extra Large. Tap the pet
/// to boop it: it reacts with a happy face and particles and says the next line
/// the app queued. Five fast taps make it dizzy. The arrow opens the pet's page,
/// still saying the line on show. Pick who lives here with "Edit Widget".
@main
struct QuippetsWidgetBundle: WidgetBundle {
    var body: some Widget {
        QuippetsWideWidget()
    }
}

struct QuippetsWideWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetStore.widgetKind, intent: QuippetsWidgetConfig.self, provider: WideProvider()) { entry in
            WideEntryView(entry: entry)
        }
        .configurationDisplayName("Your pet")
        .description("Boop your pet. Touch and hold, then Edit Widget to pick who lives here.")
        .supportedFamilies([.systemMedium, .systemLarge, .systemExtraLarge])
        .contentMarginsDisabled()
    }
}

struct WideEntry: TimelineEntry {
    let date: Date
    let model: WideModel
}

struct WideProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WideEntry {
        let cat = WidgetPets.byId("cat")
        return WideEntry(date: .now, model: WideModel(pet: cat, mode: .normal,
                                                      line: .init(tag: "sound", dot: WidgetStore.soundDot, text: cat?.greeting ?? "Meow!"),
                                                      phase: SkyPhase.at(.now)))
    }

    func snapshot(for configuration: QuippetsWidgetConfig, in context: Context) async -> WideEntry {
        WideEntry(date: .now, model: .resolve(configured: configuration.pet?.id, at: .now, preview: context.isPreview))
    }

    func timeline(for configuration: QuippetsWidgetConfig, in context: Context) async -> Timeline<WideEntry> {
        let now = Date()
        let pet = configuration.pet?.id
        var dates = [now]
        // After a boop: the reaction, then back to idle.
        let st = WidgetStore.state()
        if let id = WidgetStore.petFor(configured: pet, st), let r = WidgetStore.reaction(pet: id) {
            let until = Date(timeIntervalSince1970: r.until)
            if until > now { dates.append(until) }
        }
        // The scene follows the clock: day, dusk and night.
        dates += SkyPhase.changes(after: now)
        // Left alone, the pet gets bored and dozes off: look again every half
        // hour for the next 12 hours.
        dates += (1...24).map { now.addingTimeInterval(Double($0) * 1800) }
        dates.sort()
        let entries = dates.map { WideEntry(date: $0, model: .resolve(configured: pet, at: $0)) }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

struct WideEntryView: View {
    let entry: WideEntry

    var body: some View {
        let m = entry.model
        ZStack(alignment: .topTrailing) {
            if m.mode == .normal, let pet = m.pet {
                Button(intent: BoopIntent(pet: pet.id)) {
                    WideWidgetView(model: m).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                WideWidgetView(model: m)
            }
            Link(destination: m.openURL) {
                OpenIcon().padding(8).contentShape(Rectangle())
            }
        }
        .widgetURL(URL(string: "quippets://home"))
        .containerBackground(for: .widget) { WideBackground(model: m) }
    }
}

/// One tap on the widget.
struct BoopIntent: AppIntent {
    static var title: LocalizedStringResource = "Boop"
    static var isDiscoverable = false

    @Parameter(title: "Pet")
    var pet: String

    init() {}

    init(pet: String) {
        self.pet = pet
    }

    func perform() async throws -> some IntentResult {
        WidgetBoop.boop(pet: pet, now: Date())
        return .result()
    }
}

enum WidgetBoop {
    static let reactions = ["happy", "joy", "love", "bliss", "excited", "surprised"]
    static let reactSeconds = 2.4

    /// Picks the next line and the pet's reaction; the timeline then shows it.
    static func boop(pet petId: String, now: Date) {
        let st = WidgetStore.state()
        guard st.isAdopted(petId), let pet = WidgetPets.byId(petId) else { return }
        let wasAsleep = WideModel.resting(pet: petId, at: now).face == "asleep"
        WidgetStore.addBoop(pet: petId)
        let seed = Int.random(in: 0..<1_000_000)

        // Five fast taps: dizzy.
        if WidgetStore.tap(pet: petId, now: now) {
            // This takes a riddle's place, so its answer goes too.
            WidgetStore.setPendingAnswer(pet: petId, nil)
            WidgetStore.setLine(pet: petId, .init(tag: "surprise", dot: WidgetStore.surpriseDot, text: "Whoa, so dizzy!"))
            WidgetStore.setReaction(pet: petId, .init(until: now.timeIntervalSince1970 + 2, pose: "dizzy", seed: seed))
            return
        }

        // Next line: a riddle's answer, else the app's queue, else a pet sound.
        let line: WidgetStore.Line
        if let answer = WidgetStore.pendingAnswer(pet: petId) {
            let prev = WidgetStore.currentLine(pet: petId)
            line = .init(tag: "answer", dot: prev?.dot ?? WidgetStore.soundDot, text: answer)
            WidgetStore.setPendingAnswer(pet: petId, nil)
        } else if let q = WidgetStore.popLine(pet: petId, cat: st.says[petId] ?? "random") {
            if let a = q.answer {
                WidgetStore.setPendingAnswer(pet: petId, a)
                line = .init(tag: "\(q.tag) · tap to answer", dot: q.dot, text: q.text, answer: a, face: q.face, wear: q.wear)
            } else {
                line = q
            }
        } else {
            let s = (pet.sounds + [pet.soundLine]).filter { !$0.isEmpty }
            line = .init(tag: "sound", dot: WidgetStore.soundDot, text: s.randomElement() ?? "...")
        }
        WidgetStore.setLine(pet: petId, line)
        // React with the line's face and accessory (picked by the app with the
        // line); a pet that was asleep wakes up first, nightcap on.
        let pose = wasAsleep ? "sleepy" : (line.face ?? reactions.randomElement() ?? "happy")
        let wear = wasAsleep ? "nightcap" : line.wear
        WidgetStore.setReaction(pet: petId, .init(until: now.timeIntervalSince1970 + reactSeconds,
                                                  pose: pose, seed: seed, wear: wear))
    }
}
