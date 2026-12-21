import SwiftUI
import UIKit

/// Everything one Wide widget frame shows.
struct WideModel: Hashable {
    enum Mode: Hashable { case normal, empty, swapped }

    var pet: WPet?
    var mode: Mode
    var line: WidgetStore.Line?
    /// idle, or the face it has on (a reaction after a boop, or bored / asleep
    /// when left alone), and what it's wearing.
    var pose: String = "idle"
    var wear: String?
    var seed: Int = 0
    var phase: SkyPhase = .day
    /// Reacting to a boop (it jumps, particles fly).
    var reacting = false
    /// The app's picture of this pose, if it drew one (else the bundled art).
    var art: String?
    /// Boops so far, shown under the bubble.
    var boops: Int?
    var habitat: String { pet?.habitat ?? "land" }

    /// quippets://pet/<id> plus the line on show, so the app keeps saying it.
    var openURL: URL {
        guard let pet, mode == .normal else { return URL(string: "quippets://home")! }
        var c = URLComponents()
        c.scheme = "quippets"
        c.host = "pet"
        c.path = "/\(pet.id)"
        if let line {
            c.queryItems = [
                URLQueryItem(name: "tag", value: line.tag),
                URLQueryItem(name: "dot", value: line.dot),
                URLQueryItem(name: "text", value: line.text),
            ] + (line.answer.map { [URLQueryItem(name: "answer", value: $0)] } ?? [])
        }
        return c.url ?? URL(string: "quippets://pet/\(pet.id)")!
    }

    var accessibilityLabel: String {
        switch mode {
        case .empty: return "No pets yet. Tap to open Quippets and adopt some."
        case .swapped: return line?.text ?? "Pick a new pet."
        case .normal: return "\(line?.text ?? ""). Tap to boop."
        }
    }
}

/// Day, dusk or night: which pre-rendered scene the widget shows.
enum SkyPhase: String, Hashable, CaseIterable {
    case night, dusk, day

    /// 0 = night, 1 = day; dawn 5-7h, dusk 17:30-19:30 (Scene.kt, scene.dart).
    static func daylight(_ date: Date, calendar: Calendar = .current) -> Double {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let h = Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60
        func ss(_ a: Double, _ b: Double, _ x: Double) -> Double {
            let v = min(1, max(0, (x - a) / (b - a)))
            return v * v * (3 - 2 * v)
        }
        return ss(5, 7, h) * (1 - ss(17.5, 19.5, h))
    }

    static func at(_ date: Date) -> SkyPhase {
        let d = daylight(date)
        return d >= 0.75 ? .day : (d <= 0.25 ? .night : .dusk)
    }

    /// The moments in the next [hours] when the scene changes.
    static func changes(after start: Date, hours: Double = 24) -> [Date] {
        var out: [Date] = []
        var last = at(start)
        var t = start
        let end = start.addingTimeInterval(hours * 3600)
        while t < end {
            t = t.addingTimeInterval(300)
            let p = at(t)
            if p != last {
                out.append(t)
                last = p
            }
        }
        return out
    }
}

/// The scene behind the widget (the widget's container background).
struct WideBackground: View {
    let model: WideModel

    var body: some View {
        Image("scene_\(model.habitat)_\(model.phase.rawValue)")
            .resizable()
            .interpolation(.none)
            .aspectRatio(contentMode: .fill)
    }
}

/// The corner icon that opens the pet's page.
struct OpenIcon: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(Color.black.opacity(0.3))
            .frame(width: 30, height: 30)
            .overlay(Image("icon_open").resizable().interpolation(.none).frame(width: 16, height: 16))
            .accessibilityLabel("Open")
    }
}

/// The widget's content: pet, particles and the tagged speech bubble, laid
/// out like Android's WidgetRenderer (in points instead of dp).
struct WideWidgetView: View {
    let model: WideModel

    private static let bubble = Color(hex: "#F4EFFC")

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let size = min(h * 0.6, 96)
            let cell = max(1, floor(size / 16))
            let sw = cell * 16
            let left: CGFloat = 14
            let feet = h - 12
            let lift: CGFloat = model.reacting ? 6 : 0
            let ac: CGFloat = cell // the app's pictures: 26 × 30 cells, feet at (13, 27)
            let bubbleLeft = left + sw + 10
            let maxW = min(w - 12 - bubbleLeft, 236)
            let topLimit: CGFloat = 46
            let bottom = h - 30
            let shadowW: CGFloat = sw * 0.62 / (1 + lift / 30)
            let shadowX: CGFloat = left + sw / 2 - shadowW / 2
            let petY: CGFloat = feet - sw - lift
            let maxLines: Int = max(1, Int((bottom - topLimit - 30) / 15))
            let petOpacity: Double = model.mode == .empty ? 0.35 : (model.mode == .swapped ? 0.5 : 1)

            ZStack(alignment: .topLeading) {
                // Shadow, smaller while in the air.
                Rectangle()
                    .fill(Color.black.opacity(0.25))
                    .frame(width: shadowW, height: cell * 1.2)
                    .offset(x: shadowX, y: feet - cell * 0.5)

                if let pet = model.pet {
                    Group {
                        if let path = model.art, let img = UIImage(contentsOfFile: path) {
                            Image(uiImage: img)
                                .resizable()
                                .interpolation(.none)
                                .frame(width: ac * 26, height: ac * 30)
                                .offset(x: left + sw / 2 - ac * 13, y: feet - lift - ac * 27)
                        } else {
                            Image(pet.image(WideModel.bundled(model.pose, reacting: model.reacting)))
                                .resizable()
                                .interpolation(.none)
                                .frame(width: sw, height: sw)
                                .offset(x: left, y: petY)
                        }
                    }
                    .opacity(petOpacity)
                    .id(model.pose + (model.wear ?? "") + "\(model.seed)")
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.86, anchor: .bottom).combined(with: .opacity),
                        removal: .opacity))
                    .accessibilityHidden(true)

                    if model.reacting && model.pose != "dizzy" {
                        Particles(kind: pet.particles, seed: model.seed, cell: max(2, floor(cell / 2)))
                            .frame(width: sw + 16, height: 44)
                            .offset(x: left - 4, y: petY - 30)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }

                if let line = model.line, maxW >= 60 {
                    SpeechBubble(line: line, tail: model.pet != nil, maxLines: maxLines)
                        .frame(width: maxW, height: bottom - topLimit, alignment: .bottomLeading)
                        .offset(x: bubbleLeft, y: topLimit)
                        .id(line)
                        .transition(.push(from: .bottom))
                }

                if let n = model.boops, n > 0, model.mode == .normal {
                    BoopChip(count: n)
                        .frame(width: w - 12, height: h - 6, alignment: .bottomTrailing)
                        .contentTransition(.numericText())
                }
            }
            .frame(width: w, height: h, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.accessibilityLabel)
    }
}

/// "123 boops" in a small chip, as on the pet's page.
private struct BoopChip: View {
    let count: Int

    var body: some View {
        HStack(spacing: 0) {
            Text(count.formatted())
                .font(WidgetFonts.font(size: 12.5, weight: 700))
                .foregroundStyle(Color(hex: "#FFCF4A"))
            Text(count == 1 ? " boop" : " boops")
                .font(WidgetFonts.font(size: 11, weight: 600))
                .foregroundStyle(Color.white.opacity(0.9))
        }
        .padding(.horizontal, 8)
        .frame(height: 20)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.black.opacity(0.3)))
    }
}

/// A few pixel particles over the pet after a boop.
private struct Particles: View {
    let kind: String
    let seed: Int
    let cell: CGFloat

    private struct Bit {
        let x: CGFloat
        let y: CGFloat
        let color: Int
    }

    private var bits: [Bit] {
        let n = max(1, WidgetPets.particleColors(kind))
        var r = SeededRandom(seed: UInt64(truncatingIfNeeded: seed))
        var out: [Bit] = []
        for i in 0..<5 {
            let jitter = CGFloat(r.next() - 0.5) * 0.1
            let x = CGFloat(i) * 0.2 + 0.1 + jitter
            let y = CGFloat(r.next()) * 0.6
            let c = Int(r.next() * Double(n)) % n
            out.append(Bit(x: x, y: y, color: c))
        }
        return out
    }

    var body: some View {
        let items = bits
        let side: CGFloat = cell * 5
        return GeometryReader { g in
            ForEach(0..<items.count, id: \.self) { i in
                let b = items[i]
                Image("particle_\(kind)_\(b.color)")
                    .resizable()
                    .interpolation(.none)
                    .frame(width: side, height: side)
                    .position(x: b.x * g.size.width, y: b.y * g.size.height + side / 2)
            }
        }
    }
}

/// Tiny deterministic random numbers, so a frame always looks the same.
struct SeededRandom {
    private var s: UInt64
    init(seed: UInt64) { s = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> Double {
        s = s &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(s >> 11) / Double(1 << 53)
    }
}

/// The speech bubble: a coloured tag and the line.
///
/// Short lines start big and long ones small (same length steps as the app's
/// `widgetLineSize` in bubble_fit.dart and the Android widget), then the size
/// steps down 1pt at a time until the whole line fits; only at the smallest
/// size is it cut with "…".
struct SpeechBubble: View {
    let line: WidgetStore.Line
    let tail: Bool
    let maxLines: Int

    static let minSize: CGFloat = 12

    static func startSize(_ text: String) -> CGFloat {
        let n = text.count
        if n <= 20 { return 20 }
        if n <= 45 { return 17 }
        if n <= 90 { return 15 }
        return 14
    }

    /// Sizes to try, biggest first, ending at the smallest.
    var sizes: [CGFloat] {
        let start = SpeechBubble.startSize(line.text)
        return Array(stride(from: start, through: SpeechBubble.minSize, by: -1))
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            ForEach(sizes, id: \.self) { size in
                bubble(size: size, lines: nil)
            }
            bubble(size: SpeechBubble.minSize, lines: maxLines)
        }
    }

    private func bubble(size: CGFloat, lines: Int?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            tagRow
            Text(line.text)
                .font(WidgetFonts.font(size: size, weight: 600))
                .foregroundStyle(Color(hex: "#1A1430"))
                .lineSpacing(size * 0.12)
                .lineLimit(lines)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(background)
    }

    private var tagRow: some View {
        HStack(spacing: 4) {
            Rectangle().fill(Color(hex: line.dot)).frame(width: 5, height: 5)
            Text(line.tag)
                .font(WidgetFonts.font(size: 10.5, weight: 700))
                .foregroundStyle(Color(hex: "#1A1430").opacity(0.65))
                .lineLimit(1)
        }
        .frame(height: 14)
    }

    private var background: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.black.opacity(0.25))
                .offset(y: 3)
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(hex: "#F4EFFC"))
            if tail {
                BubbleTail()
                    .fill(Color(hex: "#F4EFFC"))
                    .frame(width: 8, height: 10)
                    .offset(x: -7, y: -6)
            }
        }
    }
}

private struct BubbleTail: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - 1))
        p.closeSubpath()
        return p
    }
}

extension WideModel {
    /// What a widget showing [configured] (nil = not picked yet) looks like at
    /// [date]. [preview]: the widget gallery, which shows a pet even before
    /// any are adopted.
    static func resolve(configured: String?, at date: Date, preview: Bool = false) -> WideModel {
        let st = WidgetStore.state()
        let phase = SkyPhase.at(date)
        if st.adopted.isEmpty {
            let cat = WidgetPets.byId("cat")
            if preview, let cat {
                return WideModel(pet: cat, mode: .normal, line: .init(tag: "sound", dot: WidgetStore.soundDot, text: cat.greeting), phase: phase)
            }
            return WideModel(pet: cat, mode: .empty,
                             line: .init(tag: "quippets", dot: WidgetStore.surpriseDot, text: "No pets yet! Tap to adopt some."),
                             phase: phase)
        }
        let id = WidgetStore.petFor(configured: configured, st)
        guard let id, let pet = WidgetPets.byId(id), st.isAdopted(id) else {
            let pet = WidgetPets.byId(id)
            let name = id.map { st.nameOf($0) } ?? "Your pet"
            return WideModel(pet: pet, mode: .swapped,
                             line: .init(tag: "moved out", dot: WidgetStore.soundDot,
                                         text: "\(name) went back to All pets. Touch and hold, then Edit Widget to pick who lives here."),
                             phase: phase)
        }
        let line = WidgetStore.currentLine(pet: id) ?? .init(tag: "sound", dot: WidgetStore.soundDot, text: pet.greeting)
        var m = WideModel(pet: pet, mode: .normal, line: line, phase: phase)
        if let r = WidgetStore.reaction(pet: id), r.until > date.timeIntervalSince1970 {
            m.pose = r.pose
            m.wear = r.wear
            m.seed = r.seed
            m.reacting = true
        } else {
            let rest = resting(pet: id, at: date)
            m.pose = rest.face
            m.wear = rest.wear
        }
        let face = m.pose == "idle" ? "neutral" : m.pose
        m.art = WidgetStore.artPath(pet: id, face: face, wear: m.wear)
        m.boops = WidgetStore.boopTotal(pet: id)
        return m
    }

    /// The face a pet has when nobody's booping: bored after 3 hours alone,
    /// asleep after 8 (or at night after half an hour), in a nightcap.
    /// Same rules as Android's WideWidgetProvider.pose.
    static func resting(pet: String, at date: Date) -> (face: String, wear: String?) {
        let last = WidgetStore.lastActive(pet: pet)
        guard last > 0 else { return ("idle", nil) }
        let idle = date.timeIntervalSince1970 - last / 1000
        let night = SkyPhase.daylight(date) < 0.25
        if idle > 8 * 3600 || (night && idle > 1800) { return ("asleep", "nightcap") }
        if idle > 3 * 3600 { return ("bored", nil) }
        return ("idle", nil)
    }

    /// The closest bundled picture, when the app hasn't drawn this pose.
    static func bundled(_ pose: String, reacting: Bool) -> String {
        let have: Set<String> = ["idle", "happy", "joy", "love", "bliss", "excited", "surprised", "dizzy"]
        if have.contains(pose) { return pose }
        return reacting ? "happy" : "idle"
    }
}
