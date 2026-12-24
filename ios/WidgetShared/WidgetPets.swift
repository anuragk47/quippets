import Foundation
import SwiftUI
import UIKit

/// A pet as the widget needs it (widget_pets.json, written by
/// tools/export_widget_assets.py with the sprites in WidgetArt.xcassets).
struct WPet: Hashable {
    let id: String
    let name: String
    let habitat: String
    let particles: String
    let hello: String
    let soundLine: String
    let sounds: [String]

    /// What the pet says before its first boop.
    var greeting: String { hello.isEmpty ? soundLine : hello }

    func image(_ pose: String) -> String { "pet_\(id)_\(pose)" }
}

enum WidgetPets {
    private static let data: (pets: [String: WPet], particleColors: [String: Int]) = load()

    static func byId(_ id: String?) -> WPet? { id.flatMap { data.pets[$0] } }

    static func particleColors(_ kind: String) -> Int { data.particleColors[kind] ?? 1 }

    private static func load() -> ([String: WPet], [String: Int]) {
        guard let url = Bundle.main.url(forResource: "widget_pets", withExtension: "json"),
              let raw = try? Data(contentsOf: url),
              let j = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any],
              let pets = j["pets"] as? [String: [String: Any]]
        else { return ([:], [:]) }
        var out: [String: WPet] = [:]
        for (id, p) in pets {
            out[id] = WPet(
                id: id,
                name: p["name"] as? String ?? id,
                habitat: p["habitat"] as? String ?? "land",
                particles: p["particles"] as? String ?? "spark",
                hello: p["hello"] as? String ?? "",
                soundLine: p["soundLine"] as? String ?? "...",
                sounds: p["sounds"] as? [String] ?? []
            )
        }
        return (out, j["particleColors"] as? [String: Int] ?? [:])
    }
}

/// Pixelify Sans with the Quippets Digits numbers built in
/// (tools/build_widget_fonts.py). iOS draws widgets in its own process, so the
/// fonts have to be listed under UIAppFonts in Info.plist; ones registered in
/// code only show up in the simulator.
enum WidgetFonts {
    static func font(size: CGFloat, weight: CGFloat) -> Font {
        .custom(name(weight), fixedSize: size)
    }

    /// The same font, for measuring.
    static func uiFont(size: CGFloat, weight: CGFloat) -> UIFont {
        UIFont(name: name(weight), size: size) ?? .systemFont(ofSize: size, weight: .semibold)
    }

    private static func name(_ weight: CGFloat) -> String {
        weight >= 700 ? "QuippetsWidget-Bold" : "QuippetsWidget-SemiBold"
    }
}

extension Color {
    /// The speech bubble and its text.
    static let bubble = Color(hex: "#F4EFFC")
    static let onBubble = Color(hex: "#1A1430")

    /// "#RRGGBB" (or "RRGGBB"); grey if it doesn't parse.
    init(hex: String) {
        let s = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard s.count == 6, let v = UInt32(s, radix: 16) else {
            self = Color(red: 0.65, green: 0.62, blue: 0.77)
            return
        }
        self = Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}
