import Foundation

/// Storage shared by the app and the home-screen widget: UserDefaults in the
/// App Group. Same keys as Android's WidgetStore (lib/core/widget_bridge.dart
/// has the contract):
/// - written by the app: `state`, `queue.<pet>.<cat>`, `qsig.*`, `queues`
/// - written by the widget: `boops.<pet>` and `seen` (taken by the app), and per pet
///   `line.<pet>`, `answer.<pet>`, `taps.<pet>`, `react.<pet>`, `lastTap.<pet>`.
/// - pictures of each pose, drawn by the app, in the App Group's `widget_art`.
/// On iOS a widget's pet comes from its configuration (Edit Widget), so the
/// widget's own keys are per pet rather than per widget.
enum WidgetStore {
    static let group = "group.com.anuragk.quippets"
    static let widgetKind = "QuippetsWide"
    /// The "pet" of a widget added before any were adopted: whoever's around.
    static let autoPet = "auto"

    static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }

    // MARK: App state

    struct AppState {
        var adopted: [String] = []
        var nicknames: [String: String] = [:]
        var says: [String: String] = [:]
        var lastPet: String?
        var names: [String: String] = [:]

        func nameOf(_ id: String) -> String {
            nicknames[id] ?? names[id] ?? WidgetPets.byId(id)?.name ?? id
        }

        func isAdopted(_ id: String) -> Bool { adopted.contains(id) }
    }

    static func state() -> AppState {
        guard let raw = defaults.string(forKey: "state"),
              let data = raw.data(using: .utf8),
              let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else { return AppState() }
        var s = AppState()
        s.adopted = j["adopted"] as? [String] ?? []
        s.nicknames = j["nicknames"] as? [String: String] ?? [:]
        s.says = j["says"] as? [String: String] ?? [:]
        s.lastPet = j["lastPet"] as? String
        s.names = j["names"] as? [String: String] ?? [:]
        return s
    }

    /// The pet a widget shows: its own setting, else the last pet, else the
    /// first adopted one.
    static func petFor(configured: String?, _ st: AppState) -> String? {
        if let c = configured, c != autoPet { return c }
        if let l = st.lastPet, st.isAdopted(l) { return l }
        return st.adopted.first
    }

    // MARK: Lines

    struct Line: Codable, Equatable, Hashable {
        var tag: String
        var dot: String
        var text: String
        var answer: String?
        /// The line's fingerprint; handed back to the app when shown.
        var id: String?
        /// The face and accessory the pet shows it with (picked by the app).
        var face: String?
        var wear: String?
    }

    static let soundDot = "#7CD4FF"
    static let surpriseDot = "#FFCF4A"

    /// Takes the next line from a queue the app filled, or nil if it's empty.
    static func popLine(pet: String, cat: String) -> Line? {
        let key = "queue.\(pet).\(cat)"
        guard let raw = defaults.string(forKey: key), let data = raw.data(using: .utf8),
              var list = try? JSONDecoder().decode([Line].self, from: data), !list.isEmpty
        else { return nil }
        let first = list.removeFirst()
        if let out = try? JSONEncoder().encode(list), let s = String(data: out, encoding: .utf8) {
            defaults.set(s, forKey: key)
        }
        // Hand the line's fingerprint back to the app: it counts as seen now.
        if let id = first.id, !id.isEmpty {
            defaults.set((defaults.string(forKey: "seen") ?? "") + id + " ", forKey: "seen")
        }
        return first
    }

    static func currentLine(pet: String) -> Line? {
        guard let data = defaults.string(forKey: "line.\(pet)")?.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Line.self, from: data)
    }

    static func setLine(pet: String, _ line: Line?) {
        guard let line, let d = try? JSONEncoder().encode(line) else {
            defaults.removeObject(forKey: "line.\(pet)")
            return
        }
        defaults.set(String(data: d, encoding: .utf8), forKey: "line.\(pet)")
    }

    static func pendingAnswer(pet: String) -> String? { defaults.string(forKey: "answer.\(pet)") }

    static func setPendingAnswer(pet: String, _ answer: String?) {
        if let answer { defaults.set(answer, forKey: "answer.\(pet)") } else { defaults.removeObject(forKey: "answer.\(pet)") }
    }

    // MARK: Taps and reactions

    /// Records a tap; true when it makes five fast taps (the dizzy burst).
    static func tap(pet: String, now: Date, burstTaps: Int = 5, windowMs: Double = 1700) -> Bool {
        let key = "taps.\(pet)"
        let ms = now.timeIntervalSince1970 * 1000
        var taps = (defaults.string(forKey: key) ?? "").split(separator: ",")
            .compactMap { Double($0) }.filter { ms - $0 < windowMs }
        taps.append(ms)
        let burst = taps.count >= burstTaps
        defaults.set(burst ? "" : taps.map { String(Int64($0)) }.joined(separator: ","), forKey: key)
        return burst
    }

    /// The pet's reaction to the last boop: which face, until when.
    struct Reaction: Codable, Equatable {
        var until: Double // seconds since 1970
        var pose: String
        var seed: Int
        var wear: String?
    }

    static func reaction(pet: String) -> Reaction? {
        guard let data = defaults.string(forKey: "react.\(pet)")?.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Reaction.self, from: data)
    }

    static func setReaction(pet: String, _ r: Reaction) {
        if let d = try? JSONEncoder().encode(r) { defaults.set(String(data: d, encoding: .utf8), forKey: "react.\(pet)") }
    }

    // MARK: Boops

    static func addBoop(pet: String) {
        defaults.set(defaults.integer(forKey: "boops.\(pet)") + 1, forKey: "boops.\(pet)")
        defaults.set(Date().timeIntervalSince1970 * 1000, forKey: "lastTap.\(pet)")
    }

    private static func jsonMap(_ key: String) -> [String: Any] {
        guard let raw = defaults.string(forKey: key), let data = raw.data(using: .utf8),
              let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [:] }
        return j
    }

    /// All the pet's boops: what the app counted plus widget boops it hasn't taken yet.
    static func boopTotal(pet: String) -> Int {
        let app = (jsonMap("boopTotals")[pet] as? NSNumber)?.intValue ?? 0
        return app + defaults.integer(forKey: "boops.\(pet)")
    }

    /// When the pet was last booped, here or in the app (ms since 1970; 0 = never seen).
    static func lastActive(pet: String) -> Double {
        let app = (jsonMap("lastActive")[pet] as? NSNumber)?.doubleValue ?? 0
        return max(app, defaults.double(forKey: "lastTap.\(pet)"))
    }

    // MARK: Pictures from the app

    /// Where the app draws each pet's poses (lib/core/widget_art.dart).
    static var artDir: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("widget_art")
    }

    /// The app-drawn picture of a pose, if it's there.
    static func artPath(pet: String, face: String, wear: String?) -> String? {
        guard let dir = artDir else { return nil }
        let path = dir.appendingPathComponent("\(pet)/\(face)__\(wear ?? "none").png").path
        return FileManager.default.fileExists(atPath: path) ? path : nil
    }

    /// Fingerprints of queued lines shown since the app last asked; clears them.
    static func takeSeen() -> [String] {
        let raw = defaults.string(forKey: "seen") ?? ""
        defaults.removeObject(forKey: "seen")
        return raw.split(separator: " ").map(String.init)
    }

    /// Boops made on widgets since the app last asked; clears them.
    static func takeBoops() -> [String: Int] {
        var out: [String: Int] = [:]
        let d = defaults
        for (k, v) in d.dictionaryRepresentation() where k.hasPrefix("boops.") {
            let n = (v as? Int) ?? Int((v as? String) ?? "") ?? 0
            if n > 0 { out[String(k.dropFirst("boops.".count))] = n }
            d.removeObject(forKey: k)
        }
        return out
    }
}
