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

/// Where everything goes, for each widget size. Wide and Extra Large put the
/// bubble beside the pet; Large is square, so the bubble sits above it.
struct WidgetLayout {
    let square: Bool
    /// Text and chip size, compared with Wide.
    let scale: CGFloat
    let cell: CGFloat
    let left: CGFloat
    let feet: CGFloat
    /// The bubble may use all of this, apart from the arrow's corner.
    let bubble: CGRect

    var pet: CGFloat { cell * 16 }

    /// Kept clear for the arrow, top right.
    static let arrow: CGFloat = 38

    init(_ size: CGSize) {
        let w = size.width, h = size.height
        square = w / h < 1.3
        let big = h > 250
        scale = square ? 1.25 : (big ? 1.6 : 1)
        let k: CGFloat = big ? 2 : 1
        cell = max(1, floor((square ? h * 0.34 : min(h * 0.6, 96 * k)) / 16))
        let sprite = cell * 16
        left = square ? (w - sprite) / 2 : 14 * k
        feet = h - (square ? 22 : 12 * k)
        if square {
            // Room above the head for hats and the jump.
            bubble = CGRect(x: 14, y: 8, width: w - 28, height: feet - cell * 20 - 10 - 8)
        } else {
            let x = left + sprite + 10 * k
            bubble = CGRect(x: x, y: 8, width: w - 12 * k - x, height: h - 12 * k - 8)
        }
    }
}

/// The widget's content: pet, particles and the tagged speech bubble.
struct WideWidgetView: View {
    let model: WideModel

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let lay = WidgetLayout(g.size)
            let cell = lay.cell
            let sw = lay.pet
            let left = lay.left
            let feet = lay.feet
            let lift: CGFloat = model.reacting ? cell : 0
            let ac: CGFloat = cell // the app's pictures: 26 × 30 cells, feet at (13, 27)
            let shadowW: CGFloat = sw * 0.62 / (1 + lift / (cell * 5))
            let shadowX: CGFloat = left + sw / 2 - shadowW / 2
            let petY: CGFloat = feet - sw - lift
            let petOpacity: Double = model.mode == .empty ? 0.35 : (model.mode == .swapped ? 0.5 : 1)
            // Particles fly over the pet, or either side of it under a bubble.
            let partW: CGFloat = lay.square ? sw * 2.4 : sw + 16
            let partH: CGFloat = cell * 7.5
            let partY: CGFloat = lay.square ? petY : petY - cell * 5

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
                            .frame(width: partW, height: partH)
                            .offset(x: left + sw / 2 - partW / 2, y: partY)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }

                if let line = model.line, lay.bubble.width >= 60 {
                    SpeechBubble(line: line, tail: model.pet == nil ? .none : (lay.square ? .down : .left),
                                 scale: lay.scale, room: lay.bubble.size)
                        .frame(width: lay.bubble.width, height: lay.bubble.height,
                               alignment: lay.square ? .bottom : .bottomLeading)
                        .offset(x: lay.bubble.minX, y: lay.bubble.minY)
                        .id(line)
                        .transition(.push(from: .bottom))
                }

                if let n = model.boops, n > 0, model.mode == .normal {
                    // Over the pet, so the bubble gets the widget's full height.
                    BoopChip(count: n, scale: lay.scale)
                        .padding(10)
                        .frame(width: w, height: h, alignment: lay.square ? .bottomTrailing : .topLeading)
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
    let scale: CGFloat

    /// Exact up to 9,999, then 10k, 12.3k, 123k, 1.2M (shortCount in state.dart).
    static func short(_ n: Int) -> String {
        if n < 10_000 { return n.formatted() }
        let unit = n < 1_000_000 ? 1_000 : 1_000_000
        let mark = n < 1_000_000 ? "k" : "M"
        let tenths = n / (unit / 10)
        return tenths >= 1_000 || tenths % 10 == 0 ? "\(tenths / 10)\(mark)" : "\(tenths / 10).\(tenths % 10)\(mark)"
    }

    var body: some View {
        HStack(spacing: 0) {
            Text(BoopChip.short(count))
                .font(WidgetFonts.font(size: 12.5 * scale, weight: 700))
                .foregroundStyle(Color(hex: "#FFCF4A"))
            Text(count == 1 ? " boop" : " boops")
                .font(WidgetFonts.font(size: 11 * scale, weight: 600))
                .foregroundStyle(Color.white.opacity(0.9))
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 8 * scale)
        .frame(height: 20 * scale)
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
/// steps down 1pt at a time until the whole line fits below the arrow. Lines
/// too long for that go up beside the arrow, a little narrower. Every line in
/// assets/lines fits one way or the other, down to the smallest iPad widget.
struct SpeechBubble: View {
    enum Tail { case none, left, down }

    let line: WidgetStore.Line
    let tail: Tail
    let scale: CGFloat
    /// The most it can take up.
    let room: CGSize

    private var smallest: CGFloat { scale > 1.5 ? 15 : 10 }

    private var start: CGFloat {
        let n = line.text.count
        let base: CGFloat = n <= 20 ? 20 : (n <= 45 ? 17 : (n <= 90 ? 15 : 14))
        return (base * scale).rounded()
    }

    private struct Fit {
        let size: CGFloat
        let beside: Bool
        var lines: Int?
    }

    /// The biggest size that shows the whole line. Measured here rather than
    /// with ViewThatFits: the widget then carries one bubble, not one per size.
    private var fit: Fit {
        for size in stride(from: start, through: min(start, smallest + 2), by: -1)
        where fits(size, CGSize(width: room.width, height: room.height - WidgetLayout.arrow)) {
            return Fit(size: size, beside: false)
        }
        let narrow = CGSize(width: room.width - WidgetLayout.arrow, height: room.height)
        for size in stride(from: min(start, smallest + 4), through: smallest, by: -1) where fits(size, narrow) {
            return Fit(size: size, beside: true)
        }
        return Fit(size: smallest, beside: true, lines: max(1, Int((room.height - 30 * scale) / (smallest * 1.32))))
    }

    private func fits(_ size: CGFloat, _ room: CGSize) -> Bool {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = size * 0.12
        let width = max(1, room.width - 20 * scale - 1)
        let box = (line.text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: WidgetFonts.uiFont(size: size, weight: 600), .paragraphStyle: style],
            context: nil)
        return ceil(box.height) + 28 * scale + 2 <= room.height
    }

    var body: some View {
        let f = fit
        bubble(size: f.size, lines: f.lines)
            .padding(.top, f.beside ? 0 : WidgetLayout.arrow)
            .padding(.trailing, f.beside ? WidgetLayout.arrow : 0)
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
        .padding(.horizontal, 10 * scale)
        .padding(.vertical, 7 * scale)
        .background(background)
    }

    private var tagRow: some View {
        HStack(spacing: 4 * scale) {
            Rectangle().fill(Color(hex: line.dot)).frame(width: 5 * scale, height: 5 * scale)
            Text(line.tag)
                .font(WidgetFonts.font(size: 10.5 * scale, weight: 700))
                .foregroundStyle(Color(hex: "#1A1430").opacity(0.65))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(height: 14 * scale)
    }

    private var background: some View {
        ZStack(alignment: tail == .down ? .bottom : .bottomLeading) {
            RoundedRectangle(cornerRadius: 9 * scale, style: .continuous)
                .fill(Color.black.opacity(0.25))
                .offset(y: 3)
            RoundedRectangle(cornerRadius: 9 * scale, style: .continuous)
                .fill(Color(hex: "#F4EFFC"))
            if tail != .none {
                BubbleTail(down: tail == .down)
                    .fill(Color(hex: "#F4EFFC"))
                    .frame(width: tail == .down ? 14 : 8 * scale, height: 10 * scale)
                    .offset(x: tail == .down ? 0 : -7 * scale, y: tail == .down ? 9 * scale : -6 * scale)
            }
        }
    }
}

private struct BubbleTail: Shape {
    let down: Bool

    func path(in r: CGRect) -> Path {
        var p = Path()
        if down {
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        } else {
            p.move(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - 1))
        }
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
