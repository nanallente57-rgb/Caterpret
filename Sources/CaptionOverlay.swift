import AppKit
import Combine
import SwiftUI

// The live subtitle bar: a glass strip that floats over everything (full-screen video included), shows the last
// few phrases with the original small above the translation, and keeps its controls out of the way until the
// pointer is over it.
//
// A column at the side only shows the translation. Narrow, it is a hanging scroll with the captions set vertically
// (Chinese and Japanese); pulled wider, the lines run across again.
//
// Placement: drag it anywhere. Let go with the pointer at the left or right edge of the screen and it docks there
// as a tall column; at the top or bottom edge it docks as a wide strip; dragging a column back into the middle
// turns it into a strip again. 🔒 freezes position and size until it is unlocked.

enum CaptionDock: String { case top, bottom, left, right }

@available(macOS 26.0, *)
final class CaptionOverlay: NSPanel {
    private let prefs: CaptionPrefs
    private var snapTimer: Timer?
    private var adjusting = false     // our own setFrame calls must not trigger another snap
    private var observers: [NSObjectProtocol] = []
    private var lockSub: AnyCancellable?
    private var shadowSub: AnyCancellable?
    private let company = CaptionCompany()
    private var perch: CaptionPerch?, trim: CaptionTrim?

    init(engine: LiveCaptionEngine, onTranscript: @escaping () -> Void) {
        prefs = engine.prefs
        super.init(contentRect: NSRect(x: 0, y: 0, width: 820, height: 168),
                   styleMask: [.borderless, .nonactivatingPanel, .resizable], backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        let host = NSHostingView(rootView: CaptionView(engine: engine, prefs: engine.prefs, window: self, company: company, onTranscript: onTranscript))
        host.sizingOptions = []
        contentView = host
        adjusting = true
        if !setFrameUsingName("CaterpretCaptionOverlay") { dock(.bottom, animate: false) }
        setFrameAutosaveName("CaterpretCaptionOverlay")
        adjusting = false
        applyLock()
        // The lock can also be flipped from the menu bar or the home window.
        lockSub = prefs.$locked.dropFirst().receive(on: RunLoop.main).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.applyLock() }
        }
        // A clear bar has no edge to cast a shadow; the text would get one around every line
        shadowSub = prefs.$opacity.map { $0 >= 0.25 }.removeDuplicates().sink { [weak self] v in MainActor.assumeIsolated { self?.hasShadow = v } }
        observers.append(NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: self, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.moved() }
        })
        updateToolbarSide()
        observers.append(NotificationCenter.default.addObserver(forName: NSWindow.didEndLiveResizeNotification, object: self, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.rememberSize() }
        })
        observers.append(NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: self, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.placePerch() }
        })
    }

    override var canBecomeKey: Bool { true }

    var isVertical: Bool { prefs.vertical }

    func applyLock() {
        if prefs.locked { styleMask.remove(.resizable) } else { styleMask.insert(.resizable) }
        minSize = prefs.vertical ? NSSize(width: prefs.tategaki ? Self.slim : Self.wide, height: 260) : NSSize(width: 420, height: 110)
    }

    /// From here on the lines of a column run across
    static let wide: CGFloat = 240
    /// With vertical text: two lines of it
    static let slim: CGFloat = 96

    /// Other captions, other width: a language that cannot be set vertically needs a wider column
    func refit() {
        guard prefs.vertical else { return }
        applyLock()
        let w = max(minSize.width, prefs.verticalSize.width), v = (screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        guard abs(w - frame.width) > 1 else { return }
        setFrameQuietly(NSRect(x: frame.midX > v.midX ? frame.maxX - w : frame.minX, y: frame.minY, width: w, height: frame.height), animate: true)
    }

    /// Back on screen if a display it lived on is gone.
    func ensureOnScreen() {
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(frame) }) { dock(.bottom, animate: false) }
    }

    // MARK: her place on the edge

    func seat(_ who: Mascot?) {
        company.arrive(who)
        if isVisible { showPerch() }
    }

    override func orderFrontRegardless() { super.orderFrontRegardless(); showPerch() }

    override func orderOut(_ sender: Any?) {
        hidePerch()
        super.orderOut(sender)
    }

    private func showPerch() {
        guard company.who != nil else { return hidePerch() }
        if perch == nil {
            trim = CaptionTrim(through: true, CaptionRail(company: company, prefs: prefs))
            perch = CaptionPerch(company: company, engine: .shared) { [weak self] in self?.company.toggle() }
            company.place = { [weak self] in self?.placePerch() }
        }
        guard let perch, let trim, perch.parent == nil else { return }
        company.move(to: roomySide())
        placePerch()
        addChildWindow(trim, ordered: .above)
        addChildWindow(perch, ordered: .above)
        company.appear(true)
    }

    private func hidePerch() {
        for w in [perch, trim] { if let w, w.parent != nil { removeChildWindow(w); w.orderOut(nil) } }
        company.appear(false)
    }

    /// What she needs above the bar
    private var headroom: CGFloat { prefs.vertical ? 108 : 158 }

    /// Above the bar, unless it is too close to the top of the screen
    private func roomySide() -> CaptionSide {
        let v = (screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        return v.maxY - frame.maxY < (company.heading == .below ? headroom + 24 : headroom - 4) ? .below : .above
    }

    private func placePerch() {
        guard let perch, let trim, company.who != nil else { return }
        let v = (screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame, to = roomySide()
        let k0 = CaptionFigure.scale(.above, column: prefs.vertical), high = frame.height > 176 * k0       // she comes from behind the whole of it
        company.room = (high && frame.minX - v.minX > 134 * k0, high && v.maxX - frame.maxX > 134 * k0)
        company.squeezed()
        if to != company.heading { company.move(to: to) }       // calls this again when she is there
        let side = company.side
        trim.setFrame(frame.insetBy(dx: -CaptionRail.margin, dy: -CaptionRail.margin), display: true)
        let (size, line) = CaptionFigure.frame(company.spot, side, column: prefs.vertical), out = CaptionRail.thick / 2 - 0.5
        let k = CaptionFigure.scale(side, column: prefs.vertical), half = company.wide * k / 2 + 4, mid = max(v.minX + half, min(v.maxX - half, frame.midX))      // on a column in the middle, as far as the screen lets her
        let end = prefs.vertical ? mid - size.width / 2 : frame.maxX - 8 - size.width, low = frame.minY + (prefs.vertical ? frame.height * 0.3 : -22)
        let at = switch company.spot {
        case .rail: NSPoint(x: end, y: side == .above ? frame.maxY + out - (size.height - line) : frame.minY - out + line - size.height)
        case .beside(.leading): NSPoint(x: frame.minX + line - size.width, y: low)
        case .beside: NSPoint(x: frame.maxX - line, y: low)
        }
        perch.setFrame(NSRect(origin: at, size: size), display: true)
    }

    // MARK: docking

    private static let gap: CGFloat = 14

    func dock(_ edge: CaptionDock, animate: Bool = true) {
        let v = (screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let gap = Self.gap
        var f: NSRect
        switch edge {
        case .left, .right:
            prefs.vertical = true
            let w = min(max(prefs.verticalSize.width, prefs.tategaki ? Self.slim : Self.wide), v.width * 0.45), top = company.who == nil ? gap : headroom + gap      // she sits on it
            let h = min(prefs.verticalSize.height, v.height - gap - top)
            f = NSRect(x: edge == .left ? v.minX + gap : v.maxX - gap - w, y: min(v.midY - h / 2, v.maxY - top - h), width: w, height: h)
        case .top, .bottom:
            prefs.vertical = false
            let w = min(prefs.horizontalSize.width, v.width - 2 * gap)
            let h = prefs.horizontalSize.height
            f = NSRect(x: v.midX - w / 2, y: edge == .bottom ? v.minY + 48 : v.maxY - gap - h, width: w, height: h)
        }
        applyLock()
        setFrameQuietly(f, animate: animate)
    }

    private func setFrameQuietly(_ f: NSRect, animate: Bool) {
        adjusting = true
        setFrame(f, display: true, animate: animate)
        updateToolbarSide()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.adjusting = false; self?.updateToolbarSide() }
    }

    private func moved() {
        updateToolbarSide()
        placePerch()
        guard !adjusting, !prefs.locked else { return }
        // Wait for the mouse button to come up: the drop position decides where it docks.
        snapTimer?.invalidate()
        snapTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] t in
            guard NSEvent.pressedMouseButtons == 0 else { return }
            t.invalidate()
            MainActor.assumeIsolated { self?.dropped() }
        }
    }

    private func dropped() {
        let m = NSEvent.mouseLocation
        guard let s = NSScreen.screens.first(where: { NSMouseInRect(m, $0.frame, false) }) else { return }
        let v = s.visibleFrame, edge: CGFloat = 36
        if m.x <= v.minX + edge { dock(.left) }
        else if m.x >= v.maxX - edge { dock(.right) }
        else if m.y >= v.maxY - edge { dock(.top) }
        else if m.y <= v.minY + edge { dock(.bottom) }
        else if prefs.vertical {
            // A column dragged back into the middle becomes a strip again, centred under the pointer.
            prefs.vertical = false
            applyLock()
            let size = prefs.horizontalSize
            var f = NSRect(x: m.x - size.width / 2, y: m.y - size.height / 2, width: size.width, height: size.height)
            f.origin.x = min(max(f.minX, v.minX), v.maxX - f.width)
            f.origin.y = min(max(f.minY, v.minY), v.maxY - f.height)
            setFrameQuietly(f, animate: true)
        }
    }

    /// Strip in the lower half of its screen → toolbar along the bottom edge, next to where the eye already is.
    func updateToolbarSide() {
        let v = (screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let below = !prefs.vertical && frame.midY < v.midY
        if prefs.toolbarBelow != below { prefs.toolbarBelow = below }
    }

    func rememberSize() {
        if prefs.vertical { prefs.verticalSize = frame.size } else { prefs.horizontalSize = frame.size }
    }
}

@available(macOS 26.0, *)
private struct CaptionView: View {
    @ObservedObject var engine: LiveCaptionEngine
    @ObservedObject var prefs: CaptionPrefs
    weak var window: CaptionOverlay?
    @ObservedObject var company: CaptionCompany
    let onTranscript: () -> Void
    private var mascot = MascotChoice()
    @ObservedObject private var languages = TranslationLanguages.shared
    @AppStorage("uiLanguage") private var uiLanguage = "zh-Hant"     // redraw when the interface language changes
    @State private var hovering = false
    @State private var showLook = false

    init(engine: LiveCaptionEngine, prefs: CaptionPrefs, window: CaptionOverlay, company: CaptionCompany, onTranscript: @escaping () -> Void) {
        (self.engine, self.prefs, self.window, self.company, self.onTranscript) = (engine, prefs, window, company, onTranscript)
    }

    private var showsChrome: Bool { hovering || showLook || !isListening || engine.debugChrome }
    private var isListening: Bool { engine.phase == .listening }
    /// How see-through the background is; at 0 % opacity only the text (with a shadow) is left.
    private var clear: Bool { prefs.opacity < 0.25 }

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.width < 600, narrow = prefs.vertical && geo.size.width < CaptionOverlay.wide
            // Her feet hang over the edge next to her: the buttons go to the other one
            let side = company.who == nil ? nil : company.side, below = side == .above || side != .below && prefs.toolbarBelow
            let tight = prefs.vertical && geo.size.width < 290, slim = tight && geo.size.width < 150, bar: CGFloat = showsChrome ? (slim ? 142 : tight ? 118 : compact ? 60 : 24) : 0
            // The toolbar floats over the captions instead of taking a row, so with the pointer away the whole
            // bar is subtitles. At the bottom of the screen it sits along the bottom edge and the captions move
            // up out of its way while it shows.
            ZStack(alignment: below ? .bottom : .top) {
                background
                content(narrow: narrow)
                    .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .bottomLeading)   // too much text: the oldest line goes, at the top
                    .mask {
                        VStack(spacing: 0) { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 14); Color.black }
                            .padding(.horizontal, -22).padding(.top, -14).padding(.bottom, -16)
                    }
                    .padding(.horizontal, slim ? 9 : narrow ? 14 : compact ? 18 : 22)
                    .padding(.top, (side == .above ? (prefs.vertical ? 30 : 18) : 14) + (tight && !below ? bar : 0))
                    .padding(.bottom, (side == .below ? 20 : 16) + (below && showsChrome ? bar + 16 : 0))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .animation(.easeOut(duration: 0.18), value: showsChrome)
                toolbar(compact: compact, narrow: tight, slim: slim, below: below)
                    .frame(width: geo.size.width)
                    .background(LinearGradient(colors: [.black.opacity(0.6), .black.opacity(0.4), .clear],
                                               startPoint: below ? .bottom : .top, endPoint: below ? .top : .bottom)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)))
                    .opacity(showsChrome ? 1 : 0)
                    .animation(.easeOut(duration: 0.18), value: showsChrome)
                    .allowsHitTesting(showsChrome)
                if !prefs.locked {
                    ResizeGrip(window: window, top: below)
                        .opacity(hovering ? 1 : 0)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: below ? .topTrailing : .bottomTrailing)
                }
            }
        }
        .clipShape(shape)
        .overlay { outline.allowsHitTesting(false) }
        .gesture(WindowDragGesture(), isEnabled: !prefs.locked)
        .onHover { hovering = $0 }
        .onChange(of: engine.debugLook) { _, v in showLook = v }
        .onChange(of: mascot.who(), initial: true) { _, who in window?.seat(who) }
        .onChange(of: prefs.tategaki) { window?.refit() }
        .environment(\.colorScheme, .dark)
    }

    /// On her side the bar hangs from a rail, so its corners there are nearly square
    private var shape: UnevenRoundedRectangle {
        let side = company.who == nil ? nil : company.side, r = { (tight: Bool) -> CGFloat in tight ? 5 : 20 }
        return UnevenRoundedRectangle(topLeadingRadius: r(side == .above), bottomLeadingRadius: r(side == .below), bottomTrailingRadius: r(side == .below), topTrailingRadius: r(side == .above), style: .continuous)
    }

    @ViewBuilder private var outline: some View {
        let active = hovering && !prefs.locked
        if let look = company.who?.captionLook {
            shape.strokeBorder(look.line.opacity(active ? 0.6 : 0.32), lineWidth: 1).opacity(active ? 1 : min(1, prefs.opacity / 0.3))
        } else {
            shape.strokeBorder(.white.opacity(active ? 0.25 : (clear ? 0 : 0.09)), lineWidth: 1)
        }
    }

    private var background: some View {
        ZStack {
            VisualEffect(material: .hudWindow).opacity(min(1, prefs.opacity / 0.5))
            if let who = company.who { CaptionGlass(who: who, side: company.side, awake: company.up, opacity: prefs.opacity) } else { Color.black.opacity(prefs.opacity) }
            // Fully transparent still needs something under the pointer, or hovering/dragging stops working.
            Color.black.opacity(hovering && clear ? 0.25 : 0.001)
        }
        .animation(.easeOut(duration: 0.2), value: hovering)
    }

    // MARK: toolbar

    @ViewBuilder private func toolbar(compact: Bool, narrow: Bool, slim: Bool, below: Bool) -> some View {
        if narrow {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 0) { status; Spacer(minLength: 0) }
                languageMenu(true, slim: slim)
                sourceMenu(true)
                buttons(tight: true, slim: slim)
            }
            .padding(.horizontal, slim ? 8 : 10).padding(.top, below ? 16 : 12).padding(.bottom, below ? 12 : 16)
        } else if compact {
            VStack(alignment: .leading, spacing: 8) {
                if below {
                    HStack(spacing: 6) { languageMenu(true); sourceMenu(true); Spacer(minLength: 0) }
                    HStack(spacing: 6) { status; Spacer(minLength: 4); buttons }
                } else {
                    HStack(spacing: 6) { status; Spacer(minLength: 4); buttons }
                    HStack(spacing: 6) { languageMenu(true); sourceMenu(true); Spacer(minLength: 0) }
                }
            }
            .padding(.horizontal, 12).padding(.top, below ? 14 : 10).padding(.bottom, below ? 10 : 14)
        } else {
            HStack(spacing: 8) {
                status
                Spacer(minLength: 8)
                languageMenu(false)
                sourceMenu(false)
                Divider().frame(height: 16).overlay(.white.opacity(0.15))
                buttons
            }
            .padding(.horizontal, 14).padding(.top, below ? 14 : 10).padding(.bottom, below ? 10 : 14)
        }
    }

    private var status: some View {
        HStack(spacing: 8) {
            StatusDot(phase: engine.phase, pulsing: showsChrome)
            LevelBars(level: isListening ? engine.level : 0).frame(width: 22, height: 14)
            Text(statusText)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(1)
        }
    }

    private func languageMenu(_ compact: Bool, slim: Bool = false) -> some View {
        Menu {
            Section(T("說話的語言")) {
                ForEach(SpeechLanguage.all) { l in
                    Button { prefs.pickLanguage(l.id); engine.restartIfActive() } label: {
                        if l.id == prefs.languageID { Label(l.title, systemImage: "checkmark") } else { Text(l.title) }
                    }
                }
            }
            Section(T("翻成")) {
                ForEach(languages.installed, id: \.self) { targetButton($0) }
                if !languages.others.isEmpty {
                    Menu(T("需要下載語言包")) { ForEach(languages.others, id: \.self) { targetButton($0) } }
                }
            }
        } label: {
            Pill(symbol: "globe", text: slim && prefs.translates ? "→ \(prefs.target.title)" : prefs.translates ? "\(prefs.language.title) → \(prefs.target.title)" : T("\(prefs.language.title)（不翻譯）"))
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize(horizontal: !compact, vertical: true)
    }

    private func targetButton(_ id: String) -> some View {
        Button { prefs.targetID = id; engine.restartIfActive() } label: {
            if id == prefs.targetID { Label(L10n.languageName(id), systemImage: "checkmark") } else { Text(L10n.languageName(id)) }
        }
    }

    private func sourceMenu(_ compact: Bool) -> some View {
        Menu {
            ForEach(AudioSourceKind.allCases) { s in
                Button { prefs.source = s; engine.restartIfActive() } label: {
                    if s == prefs.source { Label(s.title, systemImage: "checkmark") } else { Label(s.title, systemImage: s.symbol) }
                }
            }
        } label: {
            Pill(symbol: prefs.source.symbol, text: prefs.source.title)
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize(horizontal: !compact, vertical: true)
    }

    private var buttons: some View { buttons(tight: false, slim: false) }
    @ViewBuilder private func buttons(tight: Bool, slim: Bool) -> some View {
        if slim {       // in two rows
            VStack(alignment: .leading, spacing: 2) { HStack(spacing: 4) { setup }; HStack(spacing: 4) { running } }
        } else {
            HStack(spacing: tight ? 0 : 6) { setup; running }
        }
    }

    @ViewBuilder private var setup: some View {
        IconButton(symbol: "slider.horizontal.3", help: T("透明度、字級與位置")) { showLook.toggle() }
            .popover(isPresented: $showLook, arrowEdge: prefs.toolbarBelow ? .top : .bottom) {
                LookPanel(prefs: prefs, window: window)
            }
        IconButton(symbol: prefs.locked ? "lock.fill" : "lock.open", help: prefs.locked ? T("解鎖位置與大小") : T("鎖定位置與大小"),
                   highlighted: prefs.locked) {
            prefs.locked.toggle()
            window?.applyLock()
        }
        if !prefs.vertical {        // a column only has room for the translation
            IconButton(symbol: prefs.showOriginal ? "text.bubble.fill" : "text.bubble", help: prefs.showOriginal ? T("隱藏原文") : T("顯示原文")) {
                prefs.showOriginal.toggle()
            }
        }
        IconButton(symbol: "list.bullet.rectangle", help: T("逐字稿")) { onTranscript() }
    }

    @ViewBuilder private var running: some View {
        IconButton(symbol: engine.isActive ? "pause.fill" : "play.fill", help: engine.isActive ? T("暫停") : T("繼續")) {
            engine.toggle()
        }
        IconButton(symbol: "xmark", help: T("關閉字幕（⌃⌘L）")) {
            engine.stop()
            window?.orderOut(nil)
        }
    }

    private var statusText: String {
        switch engine.phase {
        case .idle: return T("已暫停")
        case .preparing(let s): return s
        case .listening: return prefs.locked ? T("聆聽中 · 已鎖定") : T("聆聽中")
        case .failed: return T("發生問題")
        }
    }

    // MARK: captions

    @ViewBuilder private func content(narrow: Bool) -> some View {
        switch engine.phase {
        case .failed(let msg) where narrow:
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 18)).foregroundStyle(.yellow)
                Text(msg).font(.system(size: 13)).foregroundStyle(.white.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                Button(T("重試")) { engine.start() }.buttonStyle(.borderedProminent).tint(.white.opacity(0.25)).controlSize(.small)
                if let url = engine.lastError?.settingsURL { Button(T("打開系統設定")) { NSWorkspace.shared.open(url) }.buttonStyle(.bordered).controlSize(.small) }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .failed(let msg):
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 20)).foregroundStyle(.yellow)
                VStack(alignment: .leading, spacing: 10) {
                    Text(msg).font(.system(size: 14)).foregroundStyle(.white.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button(T("重試")) { engine.start() }.buttonStyle(.borderedProminent).tint(.white.opacity(0.25))
                        if let url = engine.lastError?.settingsURL {
                            Button(T("打開系統設定")) { NSWorkspace.shared.open(url) }.buttonStyle(.bordered)
                        }
                    }
                    .controlSize(.small)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .preparing(let s) where engine.lines.isEmpty && narrow:
            VStack(spacing: 12) {
                ProgressView().controlSize(.small)
                Text(s).font(.system(size: 13)).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .preparing(let s) where engine.lines.isEmpty:
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(s).font(.system(size: 15)).foregroundStyle(.white.opacity(0.7))
            }
        default:
            if engine.lines.isEmpty && engine.partialSource.isEmpty {
                if narrow, L10n.lang.hasPrefix("zh") { Tategaki(pieces: [Tategaki.Piece(text: waiting, light: 0.55)], size: prefs.fontSize * 0.8, language: L10n.lang, outlined: clear) } else { placeholder(narrow) }
            } else if narrow, prefs.tategaki {
                tategaki
            } else {
                captions
            }
        }
    }

    private var waiting: String { engine.isActive ? (prefs.source == .system ? T("正在聽這台 Mac 播放的聲音…") : T("正在聽麥克風…")) : T("字幕已暫停") }

    private func placeholder(_ narrow: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(waiting)
                .font(.system(size: narrow ? 15 : prefs.fontSize * 0.8, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
            Text(engine.isActive ? (prefs.translates ? T("有人說話時，\(prefs.language.title)會即時翻成\(prefs.target.title)，顯示在這裡。")
                                                      : T("有人說話時，\(prefs.language.title)會即時轉成文字，顯示在這裡。"))
                                 : T("按 ▶︎ 繼續，或按 ⌃⌘L 關閉。"))
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.35))
        }
        .shadow(color: .black.opacity(clear ? 0.9 : 0), radius: 2, y: 1)
    }

    /// The words as they come: what was said, and what is being said
    private var tategaki: some View {
        let shown = { (l: CaptionLine) in prefs.translates ? l.translation ?? "…" : l.source }, recent = Array(engine.lines.suffix(12)), live = !engine.partialSource.isEmpty
        var pieces = recent.enumerated().map { Tategaki.Piece(text: shown($1), light: $0 == recent.count - 1 && !live ? 1 : 0.6) }
        if live { pieces.append(Tategaki.Piece(text: prefs.translates ? (engine.partialTranslation.isEmpty ? "…" : engine.partialTranslation) : engine.partialSource, light: 0.95, mark: company.who?.captionLook.line ?? .accentColor)) }
        return Tategaki(pieces: pieces, size: prefs.fontSize, language: prefs.translates ? prefs.targetID : prefs.language.translationID, outlined: clear)
    }

    private var captions: some View {
        // A column has room for more history; anything taller than the window is clipped at the top.
        let count = prefs.vertical ? prefs.visibleLines + 5 : prefs.visibleLines
        let recent = Array(engine.lines.suffix(engine.partialSource.isEmpty ? count : max(count - 1, 1)))
        return VStack(alignment: .leading, spacing: prefs.fontSize * 0.45) {
            ForEach(Array(recent.enumerated()), id: \.element.id) { i, line in
                CaptionBlock(source: line.source, translation: prefs.translates ? (line.translation ?? "…") : nil,
                             prefs: prefs, emphasis: i == recent.count - 1 && engine.partialSource.isEmpty ? 1 : (prefs.vertical ? 0.6 : 0.5),
                             outlined: clear)
                    .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
            }
            if !engine.partialSource.isEmpty {
                CaptionBlock(source: engine.partialSource,
                             translation: prefs.translates ? (engine.partialTranslation.isEmpty ? "…" : engine.partialTranslation) : nil,
                             prefs: prefs, emphasis: 0.92, live: company.who?.captionLook.line ?? Color.accentColor, outlined: clear)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeOut(duration: 0.22), value: engine.lines.count)
    }
}

/// Popover behind the slider button: transparency, size, how many phrases, and quick placement.
@available(macOS 26.0, *)
private struct LookPanel: View {
    @ObservedObject var prefs: CaptionPrefs
    weak var window: CaptionOverlay?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            row(T("背景透明度"), "\(Int((1 - prefs.opacity / 0.95) * 100))%") {
                Slider(value: Binding(get: { 1 - prefs.opacity / 0.95 }, set: { prefs.opacity = (1 - $0) * 0.95 }), in: 0...1) {
                    EmptyView()
                } minimumValueLabel: { Image(systemName: "square.fill").font(.system(size: 9)) }
                  maximumValueLabel: { Image(systemName: "square.dashed").font(.system(size: 9)) }
            }
            row(T("字級"), "\(Int(prefs.fontSize))") {
                Slider(value: $prefs.fontSize, in: 14...48, step: 1) { EmptyView() }
                    minimumValueLabel: { Image(systemName: "textformat.size.smaller").font(.system(size: 9)) }
                    maximumValueLabel: { Image(systemName: "textformat.size.larger").font(.system(size: 11)) }
            }
            row(T("同時顯示"), nil) {
                Picker("", selection: $prefs.visibleLines) {
                    ForEach(1...4, id: \.self) { Text(T("\($0) 句")).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden()
            }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(T("位置")).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    Spacer()
                    Text(prefs.locked ? T("已鎖定，先解鎖才能移動") : T("也可以直接拖到螢幕邊緣"))
                        .font(.system(size: 10)).foregroundStyle(.tertiary)
                }
                HStack(spacing: 6) {
                    dockButton(T("上方"), "rectangle.tophalf.inset.filled", .top)
                    dockButton(T("下方"), "rectangle.bottomhalf.inset.filled", .bottom)
                    dockButton(T("左側直條"), "rectangle.lefthalf.inset.filled", .left)
                    dockButton(T("右側直條"), "rectangle.righthalf.inset.filled", .right)
                }
                .disabled(prefs.locked)
            }
        }
        .padding(16)
        .frame(width: 320)
        .preferredColorScheme(.dark)   // the popover's own chrome follows this, matching the dark bar
    }

    private func row<C: View>(_ title: String, _ value: String?, @ViewBuilder _ control: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                if let value { Text(value).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary) }
            }
            control()
        }
    }

    private func dockButton(_ title: String, _ symbol: String, _ edge: CaptionDock) -> some View {
        Button { window?.dock(edge) } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 16))
                Text(title).font(.system(size: 10))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.07)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

@available(macOS 26.0, *)
private struct CaptionBlock: View {
    let source: String
    let translation: String?
    @ObservedObject var prefs: CaptionPrefs
    let emphasis: Double
    /// The colour of the mark next to the sentence being spoken
    var live: Color?
    /// No background behind the text: give it a heavier shadow so it stays readable over video.
    var outlined = false

    var body: some View {
        let lines = prefs.vertical ? 8 : 3
        VStack(alignment: .leading, spacing: 3) {
            if prefs.showOriginal && !prefs.vertical || translation == nil {
                Text(source)
                    .font(.system(size: translation == nil ? prefs.fontSize : prefs.fontSize * 0.58, weight: translation == nil ? .semibold : .regular))
                    .foregroundStyle(.white.opacity((translation == nil ? 0.95 : (outlined ? 0.85 : 0.6)) * emphasis))
                    .lineLimit(translation == nil ? lines : lines - 1)
                    .truncationMode(.head)
            }
            if let translation {
                Text(translation)
                    .font(.system(size: prefs.fontSize, weight: .semibold))
                    .foregroundStyle(.white.opacity(emphasis))
                    .lineLimit(lines)
                    .truncationMode(.head)
            }
        }
        .shadow(color: .black.opacity(outlined ? 0.95 : 0.35), radius: outlined ? 1.5 : 2, y: 1)
        .shadow(color: .black.opacity(outlined ? 0.7 : 0), radius: 4)
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .leading) {
            if let live {
                Capsule().fill(live.opacity(0.9)).frame(width: 3).offset(x: -11)
            }
        }
    }
}

// MARK: small pieces

@available(macOS 26.0, *)
private struct StatusDot: View {
    let phase: LiveCaptionEngine.Phase
    /// Only while it can be seen: an endless animation keeps the whole bar drawing
    let pulsing: Bool
    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .overlay { if pulsing, moving { Ripple(color: color) } }
    }
    private var moving: Bool { switch phase { case .listening, .preparing: true; default: false } }
    private struct Ripple: View {
        let color: Color
        @State private var pulse = false
        var body: some View {
            Circle().stroke(color.opacity(0.5), lineWidth: 4).scaleEffect(pulse ? 1.9 : 1).opacity(pulse ? 0 : 0.8)
                .onAppear { withAnimation(.easeOut(duration: 1.3).repeatForever(autoreverses: false)) { pulse = true } }
        }
    }
    private var color: Color {
        switch phase {
        case .listening: return .red
        case .preparing: return .orange
        case .failed: return .yellow
        case .idle: return .gray
        }
    }
}

private struct LevelBars: View {
    let level: Float
    private let weights: [Float] = [0.55, 0.85, 1, 0.75, 0.5]
    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            ForEach(weights.indices, id: \.self) { i in
                Capsule()
                    .fill(.white.opacity(0.75))
                    .frame(width: 2.5, height: max(3, CGFloat(min(1, level * weights[i] * 1.4)) * 14))
            }
        }
        .animation(.easeOut(duration: 0.12), value: level)
    }
}

private struct Pill: View {
    let symbol: String
    let text: String
    var body: some View {
        // on the narrowest column the words stay and the signs go
        ViewThatFits(in: .horizontal) { label(sign: true, arrow: true); label(sign: true, arrow: false); label(sign: false, arrow: false) }
        .foregroundStyle(.white.opacity(0.85))
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(.white.opacity(0.12)))
        .contentShape(Capsule())
    }

    private func label(sign: Bool, arrow: Bool) -> some View {
        HStack(spacing: 5) {
            if sign { Image(systemName: symbol).font(.system(size: 10, weight: .semibold)) }
            Text(text).font(.system(size: 11, weight: .medium)).lineLimit(1)
            if arrow { Image(systemName: "chevron.down").font(.system(size: 7, weight: .bold)).opacity(0.6) }
        }
    }
}

private struct IconButtonLabel: View {
    let symbol: String
    var highlighted = false
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(highlighted ? Color.black.opacity(0.85) : Color.white.opacity(0.85))
            .frame(width: 24, height: 22)
            .background(RoundedRectangle(cornerRadius: 6).fill(highlighted ? Color.yellow.opacity(0.9) : Color.white.opacity(0.1)))
            .contentShape(Rectangle())
    }
}

private struct IconButton: View {
    let symbol: String
    let help: String
    var highlighted = false
    let action: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: action) { IconButtonLabel(symbol: symbol, highlighted: highlighted).brightness(over ? 0.15 : 0) }
            .buttonStyle(.plain)
            .onHover { over = $0 }
            .help(help)
    }
}

@available(macOS 26.0, *)
private struct ResizeGrip: View {
    weak var window: CaptionOverlay?
    /// Top-right corner (bar at the bottom of the screen, toolbar along its bottom edge): the bottom edge stays put.
    var top = false
    @State private var start: NSRect?
    var body: some View {
        Image(systemName: "arrow.down.right.and.arrow.up.left")
            .rotationEffect(.degrees(top ? 0 : 90))
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.white.opacity(0.45))
            .frame(width: 22, height: 22)
            .contentShape(Rectangle())
            .gesture(DragGesture(coordinateSpace: .global)
                .onChanged { g in
                    guard let w = window else { return }
                    let s = start ?? w.frame
                    if start == nil { start = s }
                    let width = max(w.minSize.width, s.width + g.translation.width)
                    let height = max(w.minSize.height, s.height + (top ? -g.translation.height : g.translation.height))
                    w.setFrame(NSRect(x: s.minX, y: top ? s.minY : s.maxY - height, width: width, height: height), display: true)
                }
                .onEnded { _ in start = nil; window?.rememberSize() })
            .padding(4)
    }
}

struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blending: NSVisualEffectView.BlendingMode = .behindWindow
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = blending
        v.state = .active
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) { v.material = material }
}

// MARK: transcript window

/// What the transcript shows — and therefore what 複製 and 存檔 take.
enum TranscriptMode: String, CaseIterable, Identifiable {
    case both, source, translation
    var id: String { rawValue }
    var title: String { switch self { case .both: return T("雙語"); case .source: return T("原文"); case .translation: return T("譯文") } }
    static var saved: TranscriptMode {
        get { TranscriptMode(rawValue: UserDefaults.standard.string(forKey: "transcript.mode") ?? "") ?? .both }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "transcript.mode") }
    }
}

@available(macOS 26.0, *)
final class TranscriptWindow: NSWindow {
    init(engine: LiveCaptionEngine) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 600, height: 660),
                   styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        title = T("逐字稿")
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        centerWindowButtons()
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        minSize = NSSize(width: 460, height: 340)
        contentView = NSHostingView(rootView: TranscriptView(engine: engine, prefs: engine.prefs, window: self)
            .panelSurface(.windowBackground)
            .caterpretStyle()
            .ignoresSafeArea())
        Theme.paint(self)
        if !setFrameUsingName("CaterpretTranscript") { center() }
        setFrameAutosaveName("CaterpretTranscript")
    }
}

@available(macOS 26.0, *)
private struct TranscriptView: View {
    @ObservedObject var engine: LiveCaptionEngine
    @ObservedObject var prefs: CaptionPrefs
    weak var window: NSWindow?
    @State private var mode = TranscriptMode.saved
    @State private var copied = false
    @State private var wide = true
    private var mascot = MascotChoice()

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(symbol: "waveform", title: T("逐字稿"), subtitle: subtitle, leadingInset: 82) {
                StatusChip(kind: engine.isActive ? .working : .idle, text: engine.isActive ? T("聆聽中") : T("已暫停"))
            }
            controls
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 10)
            Divider().opacity(0.5)
            Group {
                if engine.lines.isEmpty && engine.partialSource.isEmpty { empty } else { list }
            }
            .contentMargins(.trailing, who == nil ? 0 : 118, for: .scrollContent)
            .background(alignment: .bottomTrailing) { MascotArt(who: who, pose: .listen, height: 270, fade: (0.7, 1)) }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width > 540 } action: { wide = $0 }
        .onChange(of: mode) { _, m in TranscriptMode.saved = m }
    }

    /// She listens in the margin, the lines make room for her; in a narrow window they need it themselves
    private var who: Mascot? { wide ? mascot.who() : nil }

    private var subtitle: String {
        let pair = prefs.language.title + (prefs.translates ? " → \(prefs.target.title)" : "")
        return T("\(engine.lines.count) 句 · \(pair) · 結束 Caterpret 就清掉")
    }

    // MARK: controls

    private var controls: some View {
        HStack(spacing: 10) {
            Picker("", selection: $mode) { ForEach(TranscriptMode.allCases) { Text($0.title).tag($0) } }
                .pickerStyle(.segmented).labelsHidden().fixedSize()

            Spacer(minLength: 8)

            Button { copyAll() } label: {
                Label(copied ? T("已複製") : T("複製\(mode.title)"), systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(PillButtonStyle())
            Button { save() } label: { Label(T("存檔…"), systemImage: "square.and.arrow.down") }
                .buttonStyle(PillButtonStyle())
            Button(role: .destructive) { engine.clear() } label: { Image(systemName: "trash") }
                .buttonStyle(PillButtonStyle())
                .help(T("清除逐字稿"))
        }
        .disabled(engine.lines.isEmpty)
    }

    // MARK: list

    private var empty: some View {
        VStack(spacing: 10) {
            Image(systemName: "text.bubble").font(.system(size: 30, weight: .light)).foregroundStyle(.tertiary)
            Text(T("還沒有內容")).font(.system(size: 14, weight: .semibold))
            Text(T("按 ⌃⌘L 開始聽聲翻譯，每一句都會出現在這裡")).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(engine.lines.enumerated()), id: \.element.id) { i, l in
                        TranscriptRow(time: l.time, source: l.source, translation: l.translation, mode: mode,
                                      translates: prefs.translates, first: i == 0, last: false)
                            .id(l.id)
                    }
                    if !engine.partialSource.isEmpty {
                        TranscriptRow(time: Date(), source: engine.partialSource,
                                      translation: engine.partialTranslation.isEmpty ? nil : engine.partialTranslation,
                                      mode: mode, translates: prefs.translates, first: engine.lines.isEmpty, last: true, live: true)
                            .id("live")
                    }
                }
                .padding(.vertical, 12)
            }
            .onChange(of: engine.lines.count) { _, _ in
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(engine.partialSource.isEmpty ? engine.lines.last?.id as AnyHashable? : "live", anchor: .bottom) }
            }
        }
    }

    // MARK: export

    private func copyAll() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(engine.transcriptText(mode), forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
    }

    private func save() {
        let p = NSSavePanel()
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HHmm"
        p.nameFieldStringValue = T("逐字稿（\(mode.title)）\(f.string(from: Date())).txt")
        p.allowedContentTypes = [.plainText]
        guard let window else { return }
        let text = engine.transcriptText(mode)
        p.beginSheetModal(for: window) { r in
            if r == .OK, let url = p.url { try? text.write(to: url, atomically: true, encoding: .utf8) }
        }
    }
}

/// One phrase on a timeline: time on the left, a dot on the line, the text on the right; a copy button on hover.
@available(macOS 26.0, *)
private struct TranscriptRow: View {
    let time: Date
    let source: String
    let translation: String?
    let mode: TranscriptMode
    let translates: Bool
    let first: Bool
    let last: Bool
    var live = false
    @State private var over = false
    @State private var copied = false
    private static let fmt: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm:ss"; return f }()

    private var showSource: Bool { mode != .translation || !translates }
    private var showTranslation: Bool { translates && mode != .source }
    private var copyText: String {
        switch mode {
        case .source: return source
        case .translation: return translation ?? source
        case .both: return [source, translation].compactMap { $0 }.joined(separator: "\n")
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(live ? T("現在") : Self.fmt.string(from: time))
                .font(.system(size: 11, weight: live ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(live ? Theme.accent : Color.secondary.opacity(0.7))
                .frame(width: 58, alignment: .trailing)
                .padding(.top, 2)
            // timeline
            ZStack(alignment: .top) {
                Rectangle().fill(Color.primary.opacity(0.1)).frame(width: 1.5)
                    .padding(.top, first ? 7 : 0)
                    .padding(.bottom, last ? 0 : 0)
                Circle()
                    .fill(live ? Theme.accent : Color.primary.opacity(0.25))
                    .frame(width: live ? 9 : 7, height: live ? 9 : 7)
                    .overlay(Circle().stroke(Color(nsColor: .windowBackgroundColor), lineWidth: 2))
                    .padding(.top, 5)
            }
            .frame(width: 10)
            VStack(alignment: .leading, spacing: 4) {
                if showSource {
                    Text(source)
                        .font(.system(size: showTranslation ? 12.5 : 14.5, weight: showTranslation ? .regular : .medium))
                        .foregroundStyle(showTranslation ? Color.secondary : Color.primary)
                }
                if showTranslation {
                    Text(translation ?? T("翻譯中…"))
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(translation == nil ? Color.secondary : Color.primary)
                }
            }
            .textSelection(.enabled)
            .opacity(live ? 0.75 : 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 16)
            if !live {
                MiniButton(symbol: copied ? "checkmark" : "doc.on.doc", help: T("複製這一句")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(copyText, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                }
                .opacity(over || copied ? 1 : 0)
            }
        }
        .padding(.horizontal, 16)
        .background(RoundedRectangle(cornerRadius: Theme.radiusCard).fill(over && !live ? Color.primary.opacity(0.04) : .clear).padding(.horizontal, 8))
        .onHover { over = $0 }
    }
}
