import SwiftUI
import UIKit

/// A screen that draws the Wide widget in every state, for screenshots in CI
/// (like Android's WidgetGalleryActivity). Launch the app with
/// `-quippetsWidgetGallery <page>` (pages 1...WidgetGallery.pages).
enum WidgetGallery {
    private static var shown = false

    static func showIfAsked(over vc: UIViewController?) {
        let page = UserDefaults.standard.integer(forKey: "quippetsWidgetGallery")
        guard page > 0, !shown, let vc else { return }
        shown = true
        let host = UIHostingController(rootView: GalleryPage(page: page))
        host.modalPresentationStyle = .fullScreen
        vc.present(host, animated: false)
    }

    static let pages = 3

    /// Every state worth looking at, four to a page.
    static func samples() -> [(String, WideModel)] {
        func pet(_ id: String) -> WPet? { WidgetPets.byId(id) }
        func line(_ tag: String, _ dot: String, _ text: String) -> WidgetStore.Line { .init(tag: tag, dot: dot, text: text) }
        return [
            ("Land, day, idle", WideModel(pet: pet("cat"), mode: .normal, line: line("sound", WidgetStore.soundDot, pet("cat")?.greeting ?? "Meow"), phase: .day, boops: 1234)),
            ("Land, dusk, booped", WideModel(pet: pet("dog"), mode: .normal, line: line("pun", "#FF8FB1", "I'm not barking up the wrong tree, I'm barking up the right one."), pose: "joy", seed: 3, phase: .dusk, reacting: true)),
            ("Sea, night, riddle", WideModel(pet: pet("whale"), mode: .normal, line: line("riddle · tap to answer", "#C9A9FF", "What has keys but can't open locks?"), phase: .night)),
            ("Sky, day, love", WideModel(pet: pet("owl"), mode: .normal, line: line("fact", "#7CD4FF", "Owls can turn their heads about 270 degrees."), pose: "love", seed: 7, phase: .day, reacting: true)),
            ("Space, night, excited", WideModel(pet: pet("alien"), mode: .normal, line: line("fortune", "#FFCF4A", "A pleasant surprise is waiting for you. Probably snacks."), pose: "excited", seed: 11, phase: .night, reacting: true)),
            ("Snow, dusk, dizzy", WideModel(pet: pet("snowman") ?? pet("penguin"), mode: .normal, line: line("surprise", WidgetStore.surpriseDot, "Whoa, so dizzy!"), pose: "dizzy", seed: 5, phase: .dusk, reacting: true)),
            ("Long line", WideModel(pet: pet("fox"), mode: .normal, line: line("motivation", "#5DA060", "You don't have to see the whole staircase. Just take the first step, then the next one, then maybe sit down for a snack because stairs are a lot."), phase: .day)),
            ("Numbers 0123456789", WideModel(pet: pet("bee"), mode: .normal, line: line("this week in history", "#FF9F43", "In 1903 the Wright brothers flew for 12 seconds. 5 more and it'd be 17."), pose: "happy", seed: 2, phase: .day, reacting: true)),
            ("No pets yet", WideModel(pet: pet("cat"), mode: .empty, line: line("quippets", WidgetStore.surpriseDot, "No pets yet! Tap to adopt some."), phase: .day)),
            ("Pet moved out", WideModel(pet: pet("frog"), mode: .swapped, line: line("moved out", WidgetStore.soundDot, "Frog went back to All pets. Touch and hold, then Edit Widget to pick who lives here."), phase: .night)),
            ("Crab, sea, day", WideModel(pet: pet("crab"), mode: .normal, line: line("joke", "#FF8FB1", "Why don't crabs share? They're shellfish."), pose: "bliss", seed: 9, phase: .day, reacting: true)),
            ("Koala, land, night", WideModel(pet: pet("koala"), mode: .normal, line: line("sound", WidgetStore.soundDot, "zzz..."), phase: .night)),
        ]
    }
}

private struct GalleryPage: View {
    let page: Int

    var body: some View {
        let all = WidgetGallery.samples()
        let items = Array(all.dropFirst((page - 1) * 4).prefix(4))
        VStack(alignment: .leading, spacing: 10) {
            ForEach(0..<items.count, id: \.self) { i in
                VStack(alignment: .leading, spacing: 4) {
                    Text(items[i].0).font(.caption).foregroundStyle(.white.opacity(0.7))
                    ZStack(alignment: .topTrailing) {
                        WideWidgetView(model: items[i].1)
                        OpenIcon().padding(8)
                    }
                    .frame(width: 364, height: 170)
                    .background(WideBackground(model: items[i].1))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(red: 0.11, green: 0.09, blue: 0.16))
    }
}
