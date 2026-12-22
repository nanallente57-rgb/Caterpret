import AppKit
import SwiftUI

/// Whoever keeps the windows company listens to the captions too, and the bar is drawn for her: it becomes a cloth in her
/// colours on a rail, and the rail gives her a place. She is always outside the bar, so the captions keep all of it.
///
///   bar low, in the middle or a column   behind the rail: she comes up slowly and leans on it; now and then she looks round one end
///   no room above it                     under it: on a swing, on a rope, in the moon
///
/// Nothing said yet, or nothing for a while: she sleeps, and wakes up with the next words. One click and she hides: she goes
/// down behind the rail until only the top of her hair shows, or is pulled up with the rope. Another click brings her back
/// with something else to do. What she does: CaptionPoses.swift.
enum CaptionSide { case above, below }

@available(macOS 26.0, *)
@MainActor
final class CaptionCompany: ObservableObject {
    enum Spot: Equatable { case rail, beside(CaptionPose.Edge) }
    /// `hair`: only the bit that stays when she hides, and she is on her way from there or back to it
    enum Stage { case away, above, hair, out }

    @Published private(set) var who: Mascot?
    @Published private(set) var up = !UserDefaults.standard.bool(forKey: "live.mascotDown") { didSet { UserDefaults.standard.set(!up, forKey: "live.mascotDown") } }
    @Published private(set) var side = CaptionSide.above
    private(set) var heading = CaptionSide.above            // the side she is on her way to
    @Published private(set) var spot = Spot.rail
    @Published private(set) var pose: CaptionPose?
    @Published private(set) var stage = Stage.away
    @Published private(set) var behind = true               // she is behind the rail, not in front of it
    @Published private(set) var rest = false                // the bit of her that stays
    @Published private(set) var beat = 0                    // a small movement: she nods, swings, hovers
    @Published var near = false
    /// Set by the bar: puts her window where she is now, and whether there is room for her next to the bar
    var place: () -> Void = {}
    var room = (leading: false, trailing: false)
    private var asleep = true, here = false, seen: Set<String> = [], calm = 0, heard = Date.distantPast, play: Task<Void, Never>?
    private var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    func arrive(_ m: Mascot?) {
        guard who != m else { return }
        (who, pose, stage, rest, seen) = (m, nil, .away, false, [])
        if here { run { [self] in await come() } }
    }

    /// Not before the windows have drawn once
    func appear(_ v: Bool) {
        play?.cancel()
        here = v
        if side != heading { side = heading }
        if !v { (stage, rest, near) = (.away, false, false); return }
        run { [self] in if await wait(0.15) { await come() } }
    }

    func toggle() {
        arrived()       // a click while she was on her way
        up.toggle()
        near = false
        run { [self] in
            if up {
                let next = choose()
                if rest, stage == .away, spot == .rail, side == .above, let next, peeks(next) {     // the hair is hers already: she only has to rise
                    pose = next; behind = true; stage = .hair; rest = false
                    if await wait(0.05) { await rise() }
                    return
                }
                withAnimation(still ? nil : .easeIn(duration: 0.25)) { rest = false }
                if await wait(0.27) { await come(next) }
            } else if let pose, peeks(pose), stage == .out {
                withAnimation(still ? nil : .easeInOut(duration: 0.8)) { stage = .hair }
                guard await wait(0.82) else { return }
                rest = true; stage = .away
            } else {
                await leave()
                await hide()
            }
        }
    }

    /// The bar was moved: she goes to the side where there is room
    func move(to s: CaptionSide) {
        guard s != heading else { return }
        heading = s
        guard here else { side = s; return }
        run { [self] in
            withAnimation(still ? nil : .easeIn(duration: 0.12)) { (stage, rest) = (.away, false) }
            guard await wait(0.14) else { return }
            arrived()
            await come()
        }
    }
    private func arrived() { if side != heading { side = heading; place() } }

    /// Words: she is awake
    func hear() { heard = Date(); if asleep { asleep = false; change() } }
    /// Not listening, or nothing said yet
    func doze() { if !asleep { asleep = true; change() } }
    func dozeIfQuiet() { if Date().timeIntervalSince(heard) > 45 { doze() } }

    /// Something else for a change
    func another() { if !asleep { change() } }
    private func change() {
        guard here, up else { return }
        run { [self] in await leave(); await come() }
    }

    /// The bar was moved and she has no room where she is
    func squeezed() { if case .beside(let e) = spot, !fits(e), here { if up { change() } else { run { [self] in rest = false; await hide() } } } }
    private func fits(_ e: CaptionPose.Edge) -> Bool { switch e { case .leading: room.leading; case .trailing: room.trailing } }

    /// A sentence is complete, or a few seconds went by
    func move() { if up, !asleep, !still { beat += 1 } }

    /// All of them once before any comes again
    private func choose() -> CaptionPose? {
        guard let who else { return nil }
        let all = who.captionPoses.filter { p in
            switch p.way {
            case .sit, .lean: side == .above && (p.asleep != nil) == asleep
            case .hang, .swing: side == .below && (p.asleep != nil) == asleep
            case .beside: side == .above && !asleep && fits(p.edge)
            }
        }
        calm += 1
        if calm > 5, let egg = all.filter({ $0.egg && !seen.contains($0.id) }).randomElement() ?? all.first(where: \.egg), Int.random(in: 0..<4) == 0 { calm = 0; seen.insert(egg.id); return egg }
        let usual = all.filter { !$0.egg }
        var fresh = usual.filter { !seen.contains($0.id) }
        if fresh.isEmpty { seen.subtract(usual.map(\.id)); fresh = usual.count > 1 ? usual.filter { $0 != pose } : usual }
        let p = fresh.randomElement()
        if let p, !asleep { seen.insert(p.id) }
        return p
    }

    private func peeks(_ p: CaptionPose) -> Bool { p.way == .lean && p.name == who?.captionHiding.name }

    /// From behind the bar slowly, and never further than she reaches: her picture ends there
    private func rise() async {
        withAnimation(still ? nil : .easeInOut(duration: 1.3)) { stage = .out }
        _ = await wait(1.4)
    }

    private func come(_ next: CaptionPose? = nil) async {
        (stage, behind) = (.away, true)
        arrived()
        guard up else { return await hide() }
        pose = next ?? choose()
        guard let pose else { return }
        spot = pose.way == .beside ? .beside(pose.edge) : .rail
        place()
        guard await wait(0.05) else { return }
        if pose.way == .sit, !still {       // up from behind the rail, and down on it
            withAnimation(.easeOut(duration: 0.26)) { stage = .above }
            guard await wait(0.27) else { return }
            behind = false
            withAnimation(.spring(duration: 0.36, bounce: 0.35)) { stage = .out }
        } else if pose.way == .hang || pose.way == .swing {     // let down slowly
            withAnimation(still ? nil : .easeInOut(duration: 1.3)) { stage = .out }
            guard await wait(0.8) else { return }
        } else {
            behind = pose.way != .sit
            return await rise()
        }
        if await wait(0.5), !still, !asleep { beat += 1 }
    }

    /// Off the rail backwards, down behind it, or up with the rope
    private func leave() async {
        guard let pose, stage != .away else { return }
        if pose.way == .sit, !still {
            withAnimation(.easeOut(duration: 0.17)) { stage = .above }
            guard await wait(0.18) else { return }
            behind = true
            withAnimation(.easeIn(duration: 0.24)) { stage = .away }
            _ = await wait(0.26)
        } else {
            withAnimation(still ? nil : .easeIn(duration: 0.6)) { stage = .away }
            _ = await wait(0.62)
        }
    }

    /// Only a bit of her stays: beside the bar if that is where she is held on to it, else behind the rail or at the end of the rope
    private func hide() async {
        guard !Task.isCancelled else { return }
        if case .beside(let e) = spot, pose?.over ?? 0 > 0, fits(e) {} else { go(to: .rail) }
        guard await wait(0.05) else { return }
        withAnimation(still ? nil : .easeOut(duration: 0.5)) { rest = true }
    }

    private func go(to s: Spot) { if spot != s { spot = s; place() } }
    /// How wide she is in this picture
    var wide: CGFloat { if let pose, let i = who?.image(named: "cap-\(pose.name)") { pose.tall * i.size.width / i.size.height } else { 0 } }
    private func run(_ s: @escaping @MainActor () async -> Void) { play?.cancel(); play = Task { await s() } }
    private func wait(_ s: Double) async -> Bool { try? await Task.sleep(for: .seconds(s)); return !Task.isCancelled }
}

// MARK: colours

/// How the bar is drawn for one of them
struct CaptionLook {
    let deep: Color         // the glass
    let hair: Color         // the light around her
    let second: Color
    let line: Color         // outline, and the mark next to the sentence being spoken
    let rail: [Color]       // light, middle, dark
    let ring: Color
    let rope: Color
}

extension Mascot {
    var captionLook: CaptionLook {
        switch self {
        case .claude: CaptionLook(deep: Color(hex: 0x23120B), hair: Color(hex: 0xD9622B), second: Color(hex: 0xF2C27E), line: Color(hex: 0xF0935F),
                                  rail: [Color(hex: 0xB06A3E), Color(hex: 0x6B361D), Color(hex: 0x35180D)], ring: Color(hex: 0xEDBE6C), rope: Color(hex: 0xE3B878))
        case .gpt: CaptionLook(deep: Color(hex: 0x1D1C2A), hair: Color(hex: 0xB9B2E4), second: Color(hex: 0xE9E4F7), line: Color(hex: 0xCFC9F2),
                               rail: [Color(hex: 0xFFFFFF), Color(hex: 0xCDC5EE), Color(hex: 0x8379B8)], ring: Color(hex: 0x6F64A8), rope: Color(hex: 0xDAD4F3))
        case .gemini: CaptionLook(deep: Color(hex: 0x12112F), hair: Color(hex: 0x5F5CE0), second: Color(hex: 0xC07BEA), line: Color(hex: 0x9B95FF),
                                  rail: [Color(hex: 0x9C8CFF), Color(hex: 0x5144C4), Color(hex: 0x231B6B)], ring: Color(hex: 0xF3CF93), rope: Color(hex: 0xF0CC93))
        }
    }
}

private extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

@available(macOS 26.0, *)
private extension CaptionPrefs {
    /// She and the rail fade together with the glass: all there on a dark bar, a mere hint when the bar is clear
    var presence: Double { 0.26 + 0.74 * min(1, opacity / 0.55) }
}

// MARK: the rail

/// The bar hangs from a rail on her side of it, her ornament at the ends. A window of its own, in front of the bar and
/// a little larger; the pointer goes right through it.
@available(macOS 26.0, *)
struct CaptionRail: View {
    @ObservedObject var company: CaptionCompany
    @ObservedObject var prefs: CaptionPrefs
    static let thick: CGFloat = 7, margin: CGFloat = 60

    var body: some View {
        if let who = company.who {
            GeometryReader { g in
                let bar = CGRect(origin: .zero, size: g.size).insetBy(dx: Self.margin, dy: Self.margin)
                if min(g.size.width, g.size.height) > 2 * Self.margin {        // not before the window has its size
                    let y = company.side == .above ? bar.minY : bar.maxY
                    rail(who, bar.width + 10).position(x: bar.midX, y: y)
                    knob(who).position(x: bar.minX - 3, y: y + drop(who)); knob(who).scaleEffect(x: -1).position(x: bar.maxX + 3, y: y + drop(who))
                }
            }
            .opacity(prefs.presence)
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    private func rail(_ who: Mascot, _ length: CGFloat) -> some View {
        let look = who.captionLook
        return Capsule().fill(LinearGradient(colors: look.rail, startPoint: .top, endPoint: .bottom))
            .overlay {
                Canvas { c, size in         // rings, closer together towards the ends
                    for x in [9.0, 13.0, size.width - 13, size.width - 9] { c.fill(Path(CGRect(x: x - 0.9, y: 0, width: 1.8, height: size.height)), with: .color(look.ring)) }
                    c.fill(Path(CGRect(x: 4, y: 1.4, width: size.width - 8, height: 1)), with: .color(.white.opacity(0.35)))
                }
                .clipShape(Capsule())
            }
            .overlay(Capsule().strokeBorder(look.rail[2].opacity(0.75), lineWidth: 0.6))
            .frame(width: length, height: Self.thick)
            .shadow(color: .black.opacity(0.4), radius: 2.5, y: 2)
    }

    @ViewBuilder private func knob(_ who: Mascot) -> some View {
        if let i = who.image(named: "bar-knob") {
            Image(nsImage: i).resizable().interpolation(.high).aspectRatio(contentMode: .fit).frame(height: tall(who)).shadow(color: .black.opacity(0.35), radius: 2, y: 1)
        }
    }
    private var k: CGFloat { prefs.vertical ? 0.78 : 1 }
    private func tall(_ who: Mascot) -> CGFloat { switch who { case .claude: 46 * k; case .gpt: 42 * k; case .gemini: 25 * k } }
    /// The flower or the star sits on the end of the rail, ribbons and tassels hang
    private func drop(_ who: Mascot) -> CGFloat { switch who { case .claude: 11 * k; case .gpt: 10 * k; case .gemini: 0 } }
}

// MARK: her

@available(macOS 26.0, *)
struct CaptionFigure: View {
    @ObservedObject var company: CaptionCompany
    @ObservedObject var prefs: CaptionPrefs

    /// Size of her window, and where the outer line of the rail, or the edge of the bar, is in it
    static func frame(_ spot: CaptionCompany.Spot, _ s: CaptionSide, column: Bool) -> (size: CGSize, line: CGFloat) {
        let k = scale(s, column: column)
        if spot != .rail { return (CGSize(width: 14 + 146 * k, height: 28 + 168 * k), 14) }
        return s == .above ? (CGSize(width: 236 * k, height: 176 * k + 30), 176 * k) : (CGSize(width: 190, height: 212), 12)
    }
    /// How large she is: a column is narrow, and under the bar all of her shows
    static func scale(_ s: CaptionSide, column: Bool) -> CGFloat { s == .below ? 0.69 : column ? 0.66 : 1 }

    var body: some View {
        if let who = company.who {
            let (size, line) = Self.frame(company.spot, company.side, column: prefs.vertical)
            Group {
                if case .beside(let e) = company.spot { beside(who, size, line, e) }
                else if company.side == .above { above(who, size, line) }
                else { below(who, size, line) }
            }
            .frame(width: size.width, height: size.height)
            .compositingGroup().opacity(company.near ? 1 : prefs.presence).animation(.easeOut(duration: 0.2), value: company.near)
        }
    }

    private var out: Bool { company.stage == .out }
    private var k: CGFloat { Self.scale(company.side, column: prefs.vertical) }
    private var pose: CaptionPose? { company.pose?.scaled(k) }
    /// For what comes over the rail: not before she is up, and gone before she goes down
    private var settled: Animation { out ? .easeOut(duration: 0.18).delay(1.15) : .easeOut(duration: 0.1) }

    // MARK: on the rail

    @ViewBuilder private func above(_ who: Mascot, _ size: CGSize, _ line: CGFloat) -> some View {
        let x = size.width / 2, h = who.captionHiding, hide = (name: h.name, tall: h.tall * k, shows: h.shows * k), foot = UnitPoint(x: 0.5, y: line / size.height)
        ZStack {
            if let p = pose, p.way == .sit || p.way == .lean, let i = picture(who, p.name) {
                let sits = p.way == .sit, top = line - p.tall * p.line + (sits ? 1 : 0), hang = p.tall * (1 - p.line)
                let shift: CGFloat = switch company.stage { case .out: 0; case .above: -hang - 9; case .hair: p.tall * p.line - hide.shows; case .away: p.tall * p.line + 16 }
                Ellipse().fill(.black.opacity(0.55)).frame(width: p.tall * i.size.width / i.size.height * 0.6, height: 6).blur(radius: 2).position(x: x, y: line + 4).opacity((sits || p.asleep != nil) && out ? 1 : 0).animation(sits ? nil : settled, value: out)
                ZStack {
                    Picture(i: i, tall: p.tall).position(x: x, y: top + p.tall / 2)
                    if let z = p.asleep { Snooze(color: who.captionLook.line).position(x: x + (z.x - 0.5) * p.tall * i.size.width / i.size.height, y: top + z.y * p.tall - 6).opacity(out ? 1 : 0).animation(settled, value: out) }
                }
                .modifier(Nod(beat: company.beat, foot: foot, sits: sits, deep: p.over > 0 ? 2.5 : 5))
                .offset(y: shift)
                .mask(alignment: .top) { Rectangle().frame(height: sits && !company.behind ? size.height : line).animation(nil, value: company.behind) }
                .id(p.id)
                if p.over > 0 {         // up at last, she puts her fingers on the rail, or lies down on it
                    Picture(i: i, tall: p.tall).position(x: x, y: top + p.tall / 2).mask(alignment: .bottom) { Rectangle().frame(height: size.height - line) }
                        .opacity(out ? 1 : 0).animation(settled, value: out).id("fingers " + p.id)
                }
            }
            if let i = picture(who, hide.name) {
                Picture(i: i, tall: hide.tall).modifier(Hop(beat: company.beat)).position(x: x, y: line - hide.shows + hide.tall / 2).offset(y: company.rest ? 0 : hide.shows + 12)
                    .mask(alignment: .top) { Rectangle().frame(height: line) }
            }
        }
    }

    // MARK: under the bar

    @ViewBuilder private func below(_ who: Mascot, _ size: CGSize, _ line: CGFloat) -> some View {
        let x = size.width / 2, look = who.captionLook, hook = UnitPoint(x: 0.5, y: line / size.height)
        ZStack {
            if let p = pose, p.way == .hang || p.way == .swing, let i = picture(who, p.name) {
                let wide = p.tall * i.size.width / i.size.height
                Group {
                    if let g = p.grip {
                        let top = line + (p.hangs ? 12 : 26), at = x + (g.x - 0.5) * wide, end = top + g.y * p.tall + (p.hangs ? 52 : 3)
                        ZStack {
                            Rope(color: look.rope, tail: p.hangs).frame(width: 7, height: end).position(x: at, y: end / 2)
                            Picture(i: i, tall: p.tall).position(x: x, y: top + p.tall / 2)
                        }
                        .modifier(Swing(beat: company.beat, by: 4, hook: UnitPoint(x: at / size.width, y: hook.y)))
                    } else if let moon = picture(who, "crescent") {        // her swing hangs in the moon
                        let tall: CGFloat = 150, top = line + 26, seat = top + tall * 0.775, at = x + tall * 0.065, w = tall * 0.17
                        let inner = Swing(beat: company.beat, by: 3.5, hook: UnitPoint(x: at / size.width, y: (top + tall * 0.1) / size.height))
                        ZStack {
                            Rope(color: look.rope).frame(width: 7, height: top + 3).position(x: x, y: (top + 3) / 2)
                            Picture(i: moon, tall: tall).position(x: x, y: top + tall / 2)
                            rod(under: top + tall * 0.118, to: seat).position(x: at - w, y: (top + tall * 0.118 + seat) / 2).modifier(inner)
                            rod(under: top + tall * 0.072, to: seat).position(x: at + w, y: (top + tall * 0.072 + seat) / 2).modifier(inner)
                            ZStack {
                                board(who, 2 * w + 3).position(x: at, y: seat + 1)
                                Picture(i: i, tall: p.tall).position(x: at, y: seat + p.tall * (0.5 - p.line))
                                if let z = p.asleep { Snooze(color: look.line).position(x: at + (z.x - 0.5) * wide, y: seat + p.tall * (z.y - p.line) - 2) }
                            }
                            .modifier(inner)
                        }
                        .modifier(Swing(beat: company.beat, by: 2.5, hook: hook))
                    } else {
                        let plank = line + 16 + p.tall * p.line, w: CGFloat = 42
                        ZStack {
                            ForEach([x - w, x + w], id: \.self) { Rope(color: look.rope).frame(width: 3, height: plank).position(x: $0, y: plank / 2) }
                            board(who, 2 * w + 12).position(x: x, y: plank + 2)
                            Picture(i: i, tall: p.tall).position(x: x, y: plank + p.tall * (0.5 - p.line))
                            if let z = p.asleep { Snooze(color: look.line).position(x: x + (z.x - 0.5) * wide, y: plank + p.tall * (z.y - p.line) - 4) }
                        }
                        .modifier(Swing(beat: company.beat, by: 4, hook: hook))
                    }
                }
                .offset(y: out ? 0 : -size.height)
                .id(p.id)
            }
            // a cord to call her with
            ZStack {
                Rope(color: look.rope).frame(width: 7, height: line + 16).position(x: x, y: (line + 16) / 2)
                if let i = who.image(named: "bar-knob") { Picture(i: i, tall: who == .gemini ? 25 : 40).position(x: x, y: line + 16 + (who == .gemini ? 10 : 17)) }
            }
            .modifier(Swing(beat: company.beat, by: 7, hook: hook))
            .offset(y: company.rest ? 0 : -70)
        }
        .mask(alignment: .bottom) { Rectangle().frame(height: size.height - line) }
    }

    /// With the ring it hangs from
    private func rod(under a: CGFloat, to b: CGFloat) -> some View {
        let dark = Color(red: 0.35, green: 0.28, blue: 0.40), gold = LinearGradient(colors: [Color(red: 0.95, green: 0.89, blue: 0.87), Color(red: 0.72, green: 0.62, blue: 0.62)], startPoint: .leading, endPoint: .trailing)
        return VStack(spacing: -1) {
            Circle().strokeBorder(dark, lineWidth: 2.6).overlay { Circle().inset(by: 0.5).strokeBorder(gold, lineWidth: 1.6) }.frame(width: 8, height: 8)
            Rectangle().fill(gold).frame(width: 2.2).background(dark.padding(.horizontal, -0.5))
        }
        .frame(width: 8, height: b - a)
    }

    private func board(_ who: Mascot, _ w: CGFloat) -> some View {
        let look = who.captionLook
        return RoundedRectangle(cornerRadius: 2.5).fill(LinearGradient(colors: look.rail, startPoint: .top, endPoint: .bottom)).overlay(RoundedRectangle(cornerRadius: 2.5).strokeBorder(look.rail[2].opacity(0.8), lineWidth: 0.6)).frame(width: w, height: 5.5)
            .shadow(color: .black.opacity(0.35), radius: 2, y: 2)
    }

    // MARK: beside the bar

    @ViewBuilder private func beside(_ who: Mascot, _ size: CGSize, _ line: CGFloat, _ e: CaptionPose.Edge) -> some View {
        if let p = pose, p.way == .beside, let i = picture(who, p.name) {
            let wide = p.tall * i.size.width / i.size.height, seen = wide * (1 - p.line), out = out || company.rest, away: CGFloat = company.rest ? seen - 27 * k : seen + 16, right = e == .trailing
            let her = Picture(i: i, tall: p.tall).modifier(Hover(beat: company.beat)).position(x: right ? line + seen - wide / 2 : size.width - line - seen + wide / 2, y: size.height - 14 - p.tall / 2), there = out && !company.rest
            ZStack {
                her.offset(x: there ? 0 : right ? -away : away).mask(alignment: right ? .trailing : .leading) { Rectangle().frame(width: size.width - line) }
                her.mask(alignment: right ? .leading : .trailing) { Rectangle().frame(width: line) }        // her fingers on the edge
                    .opacity(there ? 1 : 0).animation(there ? .easeOut(duration: 0.18).delay(1.15) : .easeOut(duration: 0.1), value: there)
            }
            .id(p.id)
        }
    }

    private func picture(_ who: Mascot, _ n: String) -> NSImage? { who.image(named: "cap-\(n)") }
}

private struct Picture: View {
    let i: NSImage, tall: CGFloat
    var body: some View { Image(nsImage: i).resizable().interpolation(.high).frame(width: tall * i.size.width / i.size.height, height: tall) }
}

/// z z z
@available(macOS 26.0, *)
private struct Snooze: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        TimelineView(.periodic(from: .now, by: still ? 60 : 0.8)) { t in
            let n = still ? 2 : Int(t.date.timeIntervalSinceReferenceDate / 0.8) % 4
            ZStack { ForEach(0..<3, id: \.self) { k in Text(verbatim: "z").font(.system(size: 8 + 2.5 * CGFloat(k), weight: .heavy, design: .rounded)).foregroundStyle(color).offset(x: CGFloat(k) * 7, y: -CGFloat(k) * 8).opacity(k < n ? 1 : 0) } }
                .shadow(color: .black.opacity(0.4), radius: 1).animation(.easeInOut(duration: 0.3), value: n)
        }
        .accessibilityHidden(true)
    }
}

/// A twisted cord, with a knot at its end if it hangs free
private struct Rope: View {
    let color: Color
    var tail = false
    var body: some View {
        Canvas { c, s in
            let x = s.width / 2, end = tail ? s.height - 9 : s.height
            c.stroke(Path { $0.move(to: CGPoint(x: x, y: 0)); $0.addLine(to: CGPoint(x: x, y: end)) }, with: .color(color), lineWidth: 2.4)
            for y in stride(from: 1.0, to: end, by: 4) { c.stroke(Path { $0.move(to: CGPoint(x: x - 1.2, y: y + 1.6)); $0.addLine(to: CGPoint(x: x + 1.2, y: y)) }, with: .color(.black.opacity(0.35)), lineWidth: 0.8) }
            if tail {
                c.fill(Path(ellipseIn: CGRect(x: x - 2.6, y: end - 3, width: 5.2, height: 5)), with: .color(color))
                for d in [-2.0, -0.7, 0.7, 2.0] { c.stroke(Path { $0.move(to: CGPoint(x: x, y: end)); $0.addLine(to: CGPoint(x: x + d, y: s.height)) }, with: .color(color), lineWidth: 0.9) }
            }
        }
    }
}

// MARK: small movements, one for every beat

/// Where she sits stays where it is. Behind the bar she goes down a little and comes up again, never higher: her picture ends there.
private struct Nod: ViewModifier {
    let beat: Int, foot: UnitPoint, sits: Bool, deep: Double
    func body(content: Content) -> some View {
        let lean = sits ? (beat % 2 == 0 ? 1.7 : -1.7) : deep
        content.keyframeAnimator(initialValue: CGPoint.zero, trigger: beat) { v, m in
            v.scaleEffect(x: 1, y: sits ? 1 - m.y * 0.012 : 1, anchor: foot).rotationEffect(.degrees(sits ? m.x : 0), anchor: foot).offset(y: sits ? 0 : max(0, m.x))
        } keyframes: { _ in
            KeyframeTrack(\.x) { CubicKeyframe(lean, duration: 0.4); CubicKeyframe(lean, duration: 0.9); CubicKeyframe(0, duration: 0.5) }
            KeyframeTrack(\.y) { CubicKeyframe(3, duration: 0.18); SpringKeyframe(0, duration: 0.5, spring: .bouncy) }
        }
    }
}
private struct Hop: ViewModifier {
    let beat: Int
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: beat) { v, m in v.offset(y: -m) } keyframes: { _ in
            KeyframeTrack { CubicKeyframe(5, duration: 0.14); CubicKeyframe(0, duration: 0.14); CubicKeyframe(4, duration: 0.14); SpringKeyframe(0, duration: 0.4, spring: .bouncy) }
        }
    }
}
private struct Hover: ViewModifier {
    let beat: Int
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: beat) { v, m in v.offset(y: m * 1.5) } keyframes: { _ in
            KeyframeTrack { CubicKeyframe(-1, duration: 0.7); CubicKeyframe(0.8, duration: 0.9); CubicKeyframe(-0.5, duration: 0.8); CubicKeyframe(0, duration: 0.7) }
        }
    }
}
/// Swings out like a real one: a push, then less and less
private struct Swing: ViewModifier {
    let beat: Int, by: Double, hook: UnitPoint
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: beat) { v, m in v.rotationEffect(.degrees(m * by), anchor: hook) } keyframes: { _ in
            KeyframeTrack { CubicKeyframe(1, duration: 0.55); CubicKeyframe(-0.85, duration: 0.95); CubicKeyframe(0.65, duration: 0.95); CubicKeyframe(-0.42, duration: 0.95); CubicKeyframe(0.2, duration: 0.95); CubicKeyframe(0, duration: 0.8) }
        }
    }
}
// MARK: the glass

/// The glass of the bar in her colours: her light comes from where she is, with a few petals, scales or stars drifting off
@available(macOS 26.0, *)
struct CaptionGlass: View {
    let who: Mascot
    let side: CaptionSide
    let awake: Bool
    let opacity: Double

    private var from: Alignment { side == .above ? .topTrailing : .bottomTrailing }

    var body: some View {
        let look = who.captionLook, light = (0.12 + 0.88 * min(1, opacity / 0.6)) * (awake ? 1 : 0.5), low = side == .below
        look.deep.opacity(opacity).overlay(alignment: from) { ZStack(alignment: from) {   // an overlay: the light is larger than the bar
            EllipticalGradient(stops: [.init(color: look.hair.opacity(0.55), location: 0), .init(color: look.hair.opacity(0.22), location: 0.45), .init(color: .clear, location: 1)], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                .frame(width: 620, height: 330).offset(x: 215, y: low ? 135 : -135).opacity(light)
            Drift(who: who).foregroundStyle(look.line).frame(width: 330, height: 130).scaleEffect(y: low ? -1 : 1).opacity(light * 0.6)
        } }
        .animation(.easeInOut(duration: 0.4), value: awake)
    }

    private struct Drift: View {
        let who: Mascot
        // x and y from her side of the bar, size, turn: thinning out towards the captions
        private static let bits: [(Double, Double, Double, Double)] = [(24, 30, 6, 20), (52, 62, 8, 75), (88, 26, 5, 130), (120, 84, 7, 40), (158, 40, 6, 200), (196, 98, 5, 10), (226, 24, 4, 95), (270, 62, 4, 150), (312, 30, 3, 60)]
        var body: some View {
            Canvas { c, size in
                for (k, b) in Self.bits.enumerated() {
                    var g = c
                    g.translateBy(x: size.width - b.0, y: b.1); g.rotate(by: .degrees(who == .gemini ? 0 : b.3))
                    g.opacity = 0.42 - Double(k) * 0.034
                    g.fill(bit(b.2), with: .foreground)
                }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
        private func bit(_ r: Double) -> Path {
            Path { p in
                switch who {
                case .claude:       // a petal
                    p.move(to: CGPoint(x: 0, y: -r)); p.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: r * 0.95, y: 0)); p.addQuadCurve(to: CGPoint(x: 0, y: -r), control: CGPoint(x: -r * 0.95, y: 0))
                case .gpt:          // a scale
                    p.move(to: CGPoint(x: 0, y: r)); p.addQuadCurve(to: CGPoint(x: -r * 0.8, y: -r * 0.5), control: CGPoint(x: -r * 0.9, y: r * 0.5)); p.addQuadCurve(to: CGPoint(x: r * 0.8, y: -r * 0.5), control: CGPoint(x: 0, y: -r * 1.1)); p.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: r * 0.9, y: r * 0.5))
                case .gemini:       // a star
                    p.move(to: CGPoint(x: 0, y: -r)); for (x, y) in [(r, 0.0), (0.0, r), (-r, 0.0), (0.0, -r)] { p.addQuadCurve(to: CGPoint(x: x, y: y), control: .zero) }
                }
            }
        }
    }
}

// MARK: the two windows

/// A window that belongs to the bar and goes wherever the bar goes
@available(macOS 26.0, *)
class CaptionTrim: NSPanel {
    init(through: Bool, _ view: some View) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        if through { ignoresMouseEvents = true }        // set to false it would also catch the pointer where it is clear
        let host = FirstClickHost(rootView: AnyView(view))
        host.sizingOptions = []
        contentView = host
    }
    override var canBecomeKey: Bool { false }
    private final class FirstClickHost: NSHostingView<AnyView> { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true } }
}

/// The window with her in it
@available(macOS 26.0, *)
final class CaptionPerch: CaptionTrim {
    init(company: CaptionCompany, engine: LiveCaptionEngine, onClick: @escaping () -> Void) {
        super.init(through: false, Her(company: company, engine: engine, onClick: onClick))
    }

    private struct Her: View {
        @ObservedObject var company: CaptionCompany
        let engine: LiveCaptionEngine
        let onClick: () -> Void

        var body: some View {
            if let who = company.who {
                let label = company.up ? T("讓\(who.name)休息") : T("叫\(who.name)出來")
                Button(action: onClick) { CaptionFigure(company: company, prefs: engine.prefs).contentShape(Rectangle()) }
                    .buttonStyle(.plain).onHover { company.near = $0 }.help(label).accessibilityLabel(label)
                    .onReceive(engine.$partialSource.removeDuplicates()) { if !$0.isEmpty { company.hear() } }
                    .onReceive(engine.$lines.map(\.count).removeDuplicates().dropFirst()) { if $0 > 0 { company.move() } }
                    .onReceive(engine.$phase.map { $0 == .listening }.removeDuplicates()) { if !$0 { company.doze() } }
                    .task {
                        var until = 120.0
                        while !Task.isCancelled {
                            let s = Double.random(in: 4...9)
                            try? await Task.sleep(for: .seconds(s))
                            guard !Task.isCancelled, engine.phase == .listening else { continue }
                            company.dozeIfQuiet()
                            until -= s
                            if until < 0 { until = Double.random(in: 90...160); company.another() } else { company.move() }
                        }
                    }
            }
        }
    }
}
