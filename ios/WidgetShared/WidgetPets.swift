import CoreText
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

    static var all: [String: WPet] { data.pets }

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

/// Pixelify Sans, with Quippets Digits for numbers (Pixelify's 5 reads as S),
/// like the app and the Android widget.
enum WidgetFonts {
    private static let registered: Bool = {
        for name in ["PixelifySans", "QuippetsDigits-Regular", "QuippetsDigits-Bold"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
        return true
    }()

    static func font(size: CGFloat, weight: CGFloat) -> Font {
        _ = registered
        let wght: NSNumber = 0x7767_6874 // 'wght'
        var pix = UIFontDescriptor(fontAttributes: [.name: "PixelifySans-Regular"])
        pix = pix.addingAttributes([UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [wght: weight]])
        let digits = UIFontDescriptor(fontAttributes: [.name: weight >= 600 ? "QuippetsDigitsBold" : "QuippetsDigits"])
            .addingAttributes([.cascadeList: [pix]])
        let ui = UIFont(descriptor: digits, size: size)
        // If the digits font is missing, fall back to Pixelify alone.
        if ui.fontName.hasPrefix("QuippetsDigits") { return Font(ui as CTFont) }
        return Font(UIFont(descriptor: pix, size: size) as CTFont)
    }
}

extension Color {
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
