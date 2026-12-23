import AppKit
import SwiftUI
import WebKit

// Shared pieces of Caterpret's windows, in the same style as Pearlite (Theme.swift): the system's translucent
// material, one accent colour, quiet cards, small rounded corners.

/// Floating, non-activating panel with a SwiftUI body. Esc closes it; it opens next to the pointer.
class GlassPanel: NSPanel {
    init<V: View>(size: NSSize, title: String, autosave: String? = nil, @ViewBuilder content: () -> V) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        self.title = title
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        centerWindowButtons()
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        isFloatingPanel = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovableByWindowBackground = true
        level = .floating
        minSize = NSSize(width: 420, height: 360)
        let host = NSHostingView(rootView: content()
            .panelSurface(.popover)
            .caterpretStyle()
            .ignoresSafeArea())
        host.sizingOptions = []
        contentView = host
        if let autosave { setFrameAutosaveName(autosave) }
        Theme.paint(self)
    }

    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { close() }

    func showNearMouse() {
        let m = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(m, $0.frame, false) } ?? NSScreen.main!
        var o = NSPoint(x: m.x + 16, y: m.y - frame.height - 16)
        let v = screen.visibleFrame
        o.x = min(max(o.x, v.minX + 8), v.maxX - frame.width - 8)
        o.y = min(max(o.y, v.minY + 8), v.maxY - frame.height - 8)
        if !isVisible { setFrameOrigin(o) }
        orderFrontRegardless()
    }
}

extension NSWindow {
    /// An empty compact toolbar moves the close button down to the middle of PanelHeader's row.
    func centerWindowButtons() {
        toolbar = NSToolbar()
        toolbar?.showsBaselineSeparator = false
        toolbarStyle = .unifiedCompact
        titlebarSeparatorStyle = .none
    }
}

// MARK: header

/// Title row under the transparent title bar: the close button of the window sits to its left.
struct PanelHeader<Trailing: View>: View {
    let symbol: String
    let title: String
    var subtitle: String? = nil
    /// Room for the window's own buttons: 76 for all three traffic lights, 44 for a lone close button.
    var leadingInset: CGFloat = 44
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 15, weight: .medium)).foregroundStyle(.tint).frame(minWidth: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Theme.titleFont(14))
                if let subtitle {
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.leading, leadingInset)
        .padding(.trailing, 16)
        .frame(height: 44)
    }
}

struct StatusChip: View {
    enum Kind { case working, done, error, idle }
    let kind: Kind
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            switch kind {
            case .working: ProgressView().controlSize(.mini).scaleEffect(0.8).frame(width: 10, height: 10)
            case .done: Image(systemName: "checkmark.circle.fill")
            case .error: Image(systemName: "exclamationmark.triangle.fill")
            case .idle: Circle().frame(width: 6, height: 6)
            }
            Text(text).lineLimit(1)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(color.opacity(0.12)))
        .animation(.easeOut(duration: 0.2), value: text)
    }

    private var color: Color {
        switch kind {
        case .working: return .secondary
        case .done: return .green
        case .error: return .orange
        case .idle: return .secondary
        }
    }
}

// MARK: cards

struct Card<Content: View, Accessory: View>: View {
    let title: String
    var detail: String? = nil
    /// The card that matters most in its window: the accent colour, lightly.
    var prominent = false
    var menus: AnyView? = nil
    @ViewBuilder var accessory: () -> Accessory
    @ViewBuilder var content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                if let menus { menus }
                if let detail { Text(detail).font(.caption).foregroundStyle(.tertiary).lineLimit(1) }
                Spacer(minLength: 4)
                accessory()
            }
            .padding(.horizontal, 2)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(shape.fill(prominent ? Theme.accent.opacity(0.08) : Color.primary.opacity(0.04)))
                .overlay(shape.strokeBorder(prominent ? Theme.accent.opacity(0.25) : Color.primary.opacity(0.07), lineWidth: 1))
                .clipShape(shape)
        }
    }
}

extension Card where Accessory == EmptyView {
    init(title: String, detail: String? = nil, prominent: Bool = false, menus: AnyView? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, detail: detail, prominent: prominent, menus: menus, accessory: { EmptyView() }, content: content)
    }
}

/// Small icon(+text) button used in card headers.
struct MiniButton: View {
    let symbol: String
    var title: String? = nil
    let help: String
    let action: () -> Void
    @State private var over = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 10, weight: .semibold))
                if let title { Text(title).font(.system(size: 11)).lineLimit(1).fixedSize() }
            }
            .foregroundStyle(over ? Color.primary : Color.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(over ? Theme.hoverFill : Color.primary.opacity(0.04)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { over = $0 }
        .help(help)
    }
}

/// 繁 or 简 for the Chinese in a text. It is only there when it makes a difference.
struct ChineseSwitch: View {
    let text: String
    let pick: (Chinese) -> Void
    @Namespace private var space
    @State private var over = false

    var body: some View {
        if let now = Chinese.of(text) {
            Button { withAnimation(.spring(duration: 0.3, bounce: 0.25)) { pick(now.other) } } label: {
                HStack(spacing: 0) {
                    ForEach(Chinese.allCases, id: \.self) { c in
                        Text(verbatim: c.sign).font(.system(size: 11, weight: c == now ? .semibold : .regular))
                            .foregroundStyle(c == now ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary))
                            .frame(width: 22, height: 17)
                            .background { if c == now { Capsule().fill(Theme.accent.opacity(0.16)).matchedGeometryEffect(id: "now", in: space) } }
                    }
                }
                .padding(1)
                .background(Capsule().fill(over ? Theme.hoverFill : Color.primary.opacity(0.04)))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .onHover { over = $0 }
            .help(now == .hant ? T("換成簡體，以後也一樣") : T("換成繁體，以後也一樣"))
            .accessibilityValue(L10n.languageName(now.rawValue))
        }
    }
}

/// Is the formula in the screenshot printed or handwritten? Looks and works like 繁|简
struct HandSwitch: View {
    let on: Bool
    let pick: (Bool) -> Void
    @Environment(\.isEnabled) private var enabled
    @Namespace private var space
    @State private var over = false

    var body: some View {
        Button { withAnimation(.spring(duration: 0.3, bounce: 0.25)) { pick(!on) } } label: {
            HStack(spacing: 0) {
                ForEach([false, true], id: \.self) { hand in
                    Text(hand ? T("手寫") : T("印刷")).font(.system(size: 11, weight: hand == on ? .semibold : .regular)).fixedSize()
                        .foregroundStyle(hand == on ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary))
                        .padding(.horizontal, 7).frame(minWidth: 34).frame(height: 17)
                        .background { if hand == on { Capsule().fill(Theme.accent.opacity(0.16)).matchedGeometryEffect(id: "now", in: space) } }
                }
            }
            .padding(1)
            .background(Capsule().fill(over && enabled ? Theme.hoverFill : Color.primary.opacity(0.04)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { over = $0 }
        .help(on ? T("換回印刷，再讀一次") : T("讀錯了？用手寫再讀一次"))
        .accessibilityLabel(T("公式的樣子")).accessibilityValue(on ? T("手寫") : T("印刷"))
    }
}

/// Capsule buttons for the floating windows: filled for the main action, quiet for the rest. The system's own
/// glass buttons go grey in a window that is not key, and these windows often are not.
struct PillButtonStyle: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View { Pill(prominent: prominent, configuration: configuration) }

    private struct Pill: View {
        let prominent: Bool
        let configuration: Configuration
        @Environment(\.isEnabled) private var enabled
        @State private var over = false
        var body: some View {
            configuration.label
                .font(.system(size: 12.5, weight: prominent ? .semibold : .regular))
                .foregroundStyle(prominent ? Color.white : Color.primary)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(Capsule().fill(prominent ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.primary.opacity(over ? 0.11 : 0.07))))
                .brightness(configuration.isPressed ? -0.08 : (over && prominent ? 0.05 : 0))
                .opacity(enabled ? 1 : 0.45)
                .onHover { over = $0 }
                .contentShape(Capsule())
        }
    }
}

/// Key hint shown inside a button (⏎, ⌃⌘M …).
struct KeyHint: View {
    let keys: String
    var onTint = false
    var body: some View {
        Text(keys)
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 4).fill(onTint ? Color.white.opacity(0.22) : Color.primary.opacity(0.08)))
    }
}

/// 語言選單的內容：自動、已下載的語言、需要下載語言包的語言。Picker 和 Menu 都用這一份
struct LanguageOptions: View {
    var auto: String? = nil
    @ObservedObject private var languages = TranslationLanguages.shared
    var body: some View {
        if let auto {
            Text(auto).tag(Translator.auto)
            Divider()
        }
        ForEach(languages.installed, id: \.self) { Text(L10n.languageName($0)).tag($0) }
        if !languages.others.isEmpty {
            Section(T("需要下載語言包")) { ForEach(languages.others, id: \.self) { Text(L10n.languageName($0)).tag($0) } }
        }
    }
}

/// 很淡的文字選單：平常就是一行說明，點了才是選單
struct QuietMenu<Content: View>: View {
    var symbol: String? = nil
    let text: String
    let help: String
    @ViewBuilder let content: () -> Content
    @State private var over = false

    var body: some View {
        Menu(content: content) {
            HStack(spacing: 3) {
                if let symbol { Image(systemName: symbol).font(.system(size: 10)) }
                Text(text).font(.caption).lineLimit(1).truncationMode(.middle)
                Image(systemName: "chevron.down").font(.system(size: 7, weight: .semibold))
            }
            .foregroundStyle(over ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .contentShape(Rectangle())
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .onHover { over = $0 }
        .help(help)
    }
}

/// 原文、譯文旁的語言名稱：平常是自動判斷的結果，判斷錯了再自己選
struct LanguageMenu: View {
    let auto: String
    let detected: String?
    @Binding var selection: String

    var body: some View {
        QuietMenu(text: selection == Translator.auto ? detected.map(L10n.languageName) ?? auto : L10n.languageName(selection),
                  help: T("語言不對的話，在這裡改")) {
            Picker("", selection: $selection) { LanguageOptions(auto: auto) }.pickerStyle(.inline).labelsHidden()
        }
        .fixedSize()
    }
}

/// The capture as it looked on screen, on a soft backdrop so white snippets still have an edge.
struct CaptureThumb: View {
    let image: NSImage?
    let height: CGFloat
    var body: some View {
        ZStack {
            Color.primary.opacity(0.03)
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: image.size.width, maxHeight: min(image.size.height, height - 16))
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                    .padding(8)
            } else {
                Image(systemName: "photo").font(.system(size: 20)).foregroundStyle(.tertiary)
            }
        }
        .frame(height: height)
    }
}

// MARK: AppKit bridges

/// Plain-text editor without smart quotes/dashes (they would break LaTeX), transparent so the card shows through.
struct PlainTextEditor: NSViewRepresentable {
    @Binding var text: String
    var font: NSFont = .systemFont(ofSize: 13)
    var editable = true

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        let tv = scroll.documentView as! NSTextView
        tv.isRichText = false
        tv.drawsBackground = false
        tv.font = font
        tv.textContainerInset = NSSize(width: 6, height: 8)
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.allowsUndo = true
        tv.delegate = context.coordinator
        tv.string = text
        tv.isEditable = editable
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        let tv = scroll.documentView as! NSTextView
        if tv.string != text { tv.string = text }
        if tv.font != font { tv.font = font }
        tv.isEditable = editable
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PlainTextEditor
        init(_ p: PlainTextEditor) { parent = p }
        func textDidChange(_ n: Notification) {
            guard let tv = n.object as? NSTextView else { return }
            parent.text = tv.string
        }
    }
}

/// Renders MathML (from Temml) with the system's math font; keeps no website data.
struct MathPreview: NSViewRepresentable {
    let html: String

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: .zero, configuration: config)
        web.setValue(false, forKey: "drawsBackground")
        return web
    }

    func updateNSView(_ web: WKWebView, context: Context) {
        guard context.coordinator.last != html else { return }
        context.coordinator.last = html
        web.loadHTMLString("""
        <!doctype html><meta charset="utf-8"><style>
        :root{color-scheme:light dark}
        html,body{height:100%;margin:0}
        body{display:flex;align-items:center;justify-content:center;font-size:22px;color:CanvasText;overflow:auto;
             font-family:-apple-system}
        .err{font:12px -apple-system;color:#d9534f;padding:12px}
        math{font-family:'STIX Two Math',serif}
        /* WebKit sets accents (x̄ ŷ q̇) too high. Temml marks them; its own style sheet lowers them a little too much for this font */
        .wbk-acc{transform:translate(0,.36em)} .wbk-sml-acc{transform:translate(.07em,.36em)}
        .wbk-med-acc{transform:translate(.14em,.36em)} .wbk-lrg-acc{transform:translate(.21em,.36em)}</style><body>\(html)</body>
        """, baseURL: nil)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var last: String? }
}

extension NSImage {
    /// The capture at its on-screen size in points (pixels ÷ the display scale), so it looks like the screen.
    static func capture(_ url: URL) -> (image: NSImage, pixels: (Int, Int))? {
        guard let rep = NSBitmapImageRep(data: (try? Data(contentsOf: url)) ?? Data()) else { return nil }
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        rep.size = NSSize(width: CGFloat(rep.pixelsWide) / scale, height: CGFloat(rep.pixelsHigh) / scale)
        let img = NSImage(size: rep.size)
        img.addRepresentation(rep)
        return (img, (rep.pixelsWide, rep.pixelsHigh))
    }
}
