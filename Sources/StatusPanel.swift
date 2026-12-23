import AppKit
import SwiftUI

// 點選單列圖示出現的面板（和 Pearlite 的同一個樣子，底是系統的玻璃）：三個工具的動作、常換的選項，右上角是主視窗、設定、結束。
// 語言不放這裡：平常自動判斷，錯了在結果視窗改；字幕的語言在主視窗和字幕條上。
// 選單列圖示要跟著背景換深淺、聽聲翻譯時淡入波形，所以圖示仍是 NSStatusItem，面板自己放在它下面

@MainActor
final class StatusPanel: NSPanel {
    /// 玻璃四周留給它自己的陰影，不然會被視窗的方角切到。上面只留和選單列的間隔，才不會蓋到圖示、擋住點擊
    static let width: CGFloat = 280, margin: CGFloat = 24, gap: CGFloat = 5
    private var monitors: [Any] = []
    private weak var button: NSStatusBarButton?
    private var closedAt = Date.distantPast

    init(model: AppModel) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: StatusPanel.width + 2 * StatusPanel.margin, height: 400), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        animationBehavior = .utilityWindow
        let host = NSHostingController(rootView: StatusView(model: model) { [weak self] in self?.dismiss() }.caterpretStyle())
        host.sizingOptions = [.preferredContentSize]
        contentViewController = host
    }

    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { dismiss() }

    func toggle(under b: NSStatusBarButton) {
        // 面板開著時點圖示：外面的點擊先把它收起來了，不要又打開
        guard !isVisible, Date().timeIntervalSince(closedAt) > 0.25 else { dismiss(); return }
        guard let w = b.window else { return }
        button = b
        contentViewController?.view.layoutSubtreeIfNeeded()
        if let s = contentViewController?.view.fittingSize, s.height > 0 { setContentSize(s) }
        let icon = w.convertToScreen(b.convert(b.bounds, to: nil))
        let v = (w.screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        setFrameTopLeftPoint(NSPoint(x: min(max(icon.midX - frame.width / 2, v.minX + 8 - Self.margin), v.maxX - frame.width - 8 + Self.margin), y: min(icon.minY, v.maxY)))
        makeKeyAndOrderFront(nil)
        b.highlight(true)
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { [weak self] _ in MainActor.assumeIsolated { self?.dismiss() } }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: clicks, handler: { [weak self] e in
            MainActor.assumeIsolated { if e.window is MainWindow || e.window is GlassPanel || e.window is SettingsWindow { self?.dismiss() } }
            return e
        }) { monitors.append(m) }
    }

    func dismiss() {
        guard isVisible else { return }
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        button?.highlight(false)
        closedAt = Date()
        orderOut(nil)
    }
}

struct StatusView: View {
    @ObservedObject var model: AppModel
    private var mascot = MascotChoice()
    private let look = LookNow()
    @ObservedObject private var formulas = ModelStore.shared
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            section(.formula) {
                if let text = modelRow { row(text, "arrow.down.circle", nil) { model.tool = .formula; model.actions.showMain() } }
                row(T("截取公式"), "viewfinder", "⌃⌘M", model.actions.snip)
                row(T("剪貼簿圖片"), "photo.on.rectangle", "⌃⌥⌘M", model.actions.snipClipboard)
                HStack {
                    Text(T("自動複製")).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                    Spacer()
                    Picker("", selection: $model.output) { ForEach(OutputMode.allCases, id: \.self) { Text($0.title).tag($0) } }
                        .pickerStyle(.segmented).labelsHidden().controlSize(.small).fixedSize()
                }
                .font(.callout).padding(.leading, 7).padding(.top, 2)
            }
            Divider()
            section(.translate) {
                row(T("截圖翻譯"), "viewfinder", "⌃⌘T", model.actions.snipTranslate)
                row(T("翻譯剪貼簿"), "doc.on.clipboard", "⌃⌥⌘T", model.actions.translateClipboard)
            }
            Divider()
            section(.live) {
                row(model.liveRunning ? T("停止字幕") : T("開始字幕"), model.liveRunning ? "stop.fill" : "play.fill", "⌃⌘L", model.actions.toggleLive)
                row(T("逐字稿"), "text.alignleft", nil, model.actions.showTranscript)
            }
            if !model.hotKeyProblems.isEmpty {
                Label(T("快捷鍵 \(model.hotKeyProblems.joined(separator: L10n.comma)) 已經被別的 App 用了"), systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(14)
        .padding(.bottom, mascot.who() == nil ? 0 : 38)
        .frame(width: StatusPanel.width)
        .fixedSize(horizontal: false, vertical: true)
        .background(alignment: .bottomTrailing) { MascotArt(who: mascot.who(), pose: .grin, height: 86, fade: (0.72, 1)).padding(.trailing, 6) }
        .panelGlass(radius: 16)
        .padding([.horizontal, .bottom], StatusPanel.margin).padding(.top, StatusPanel.gap)
    }

    /// While the formula model is missing or on its way: a row that leads to the download
    private var modelRow: String? {
        guard model.engine == .builtin else { return nil }
        switch formulas.state {
        case .installed: return nil
        case .missing: return T("下載模型")
        case .downloading: return T("正在下載模型 \(Int(formulas.fraction * 100))%")
        case .checking: return T("正在檢查檔案")
        case .paused: return T("下載已暫停")
        case .failed: return T("下載沒有完成")
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            CatIcon(coat: look.now.cat).frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text("Caterpret").font(Theme.titleFont(15))
                if model.liveRunning { Text(T("聽聲翻譯進行中")).font(.caption).foregroundStyle(.tint) }
            }
            Spacer()
            iconButton("macwindow", help: T("打開主視窗")) { model.actions.showMain() }
            iconButton("gearshape", help: T("設定")) { model.actions.showSettings(nil) }
            iconButton("power", help: T("結束 Caterpret")) { NSApp.terminate(nil) }.keyboardShortcut("q")
        }
    }

    private func section<C: View>(_ tool: Tool, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(tool.title).font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.bottom, 3)
            content()
        }
    }

    private func row(_ title: String, _ symbol: String, _ keys: String?, _ action: @escaping () -> Void) -> some View {
        StatusRow(title: title, symbol: symbol, keys: keys) { dismiss(); action() }
    }

    private func iconButton(_ name: String, help: String, action: @escaping () -> Void) -> some View {
        Button { dismiss(); action() } label: { Image(systemName: name).frame(width: 26, height: 26).contentShape(Rectangle()) }
            .buttonStyle(.plain).foregroundStyle(.secondary).help(help)
    }
}

/// 一列：圖示（強調色）＋名字＋快捷鍵，滑過時有底色
private struct StatusRow: View {
    let title: String, symbol: String, keys: String?
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol).foregroundStyle(.tint).frame(width: 20)
                Text(title).lineLimit(1)
                Spacer(minLength: 0)
                if let keys { Text(keys).font(.callout).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 7).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: Theme.radiusSmall).fill(hover ? Theme.hoverFill : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
