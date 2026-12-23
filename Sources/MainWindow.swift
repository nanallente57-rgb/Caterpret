import AppKit
import SwiftUI

// The main window: the three tools in the sidebar; on the right, what the tool does, its buttons, and the options
// that belong to it. App-wide settings are in the settings window.

final class MainWindow: NSWindow {
    init(model: AppModel) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 760, height: 560),
                   styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        title = "Caterpret"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true       // nothing scrolls under it: no band of its own
        titlebarSeparatorStyle = .none
        toolbarStyle = .unified
        isReleasedWhenClosed = false
        minSize = NSSize(width: 680, height: 440)
        let host = NSHostingController(rootView: MainView(model: model).caterpretStyle())
        host.sizingOptions = []
        host.sceneBridgingOptions = [.toolbars]
        contentViewController = host
        setContentSize(NSSize(width: 760, height: 560))
        Theme.paint(self)
        if !setFrameUsingName("CaterpretMain") { center() }
        setFrameAutosaveName("CaterpretMain")
    }
}

private struct MainView: View {
    @ObservedObject var model: AppModel
    private var mascot = MascotChoice()

    var body: some View {
        NavigationSplitView {
            List {
                ForEach(Tool.allCases) { t in
                    SidebarRow(tool: t, selected: t == model.tool ?? .formula, running: t == .live && model.liveRunning) { model.tool = t }
                }
            }
            .listStyle(.sidebar)
            .focusable().focusEffectDisabled()
            .onMoveCommand { d in
                let all = Tool.allCases, i = (all.firstIndex(of: model.tool ?? .formula) ?? 0) + (d == .down ? 1 : d == .up ? -1 : 0)
                if all.indices.contains(i) { model.tool = all[i] }
            }
            .sidebarSurface()
            .overlay(alignment: .bottom) { SidebarMascot(who: mascot.who()) }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
        } detail: {
            ToolPage(model: model, tool: model.tool ?? .formula)
                .toolbar {
                    ToolbarSpacer(.flexible)
                    ToolbarItem {
                        Button { model.actions.showSettings(nil) } label: { Label(T("設定"), systemImage: "gearshape") }.help(T("設定（⌘,）"))
                    }
                }
        }
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.refresh() }
    }
}

/// The system draws a selected row in its own accent colour whatever the window wears, so the rows draw it themselves.
private struct SidebarRow: View {
    let tool: Tool
    let selected, running: Bool
    let pick: () -> Void
    @State private var over = false
    @Environment(\.controlActiveState) private var window

    var body: some View {
        let lit = selected && window != .inactive
        Button(action: pick) {
            HStack(spacing: 6) {
                Image(systemName: tool.symbol).foregroundStyle(lit ? .white : Theme.accent).frame(width: 20)
                Text(tool.title).foregroundStyle(lit ? .white : .primary)
                Spacer(minLength: 4)
                if running { Circle().fill(.red).frame(width: 7, height: 7).overlay(Circle().stroke(.white.opacity(0.85), lineWidth: 1)) }
            }
            .padding(.horizontal, 6).frame(height: 30)
            .background(RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous)
                .fill(lit ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.primary.opacity(selected ? 0.1 : over ? 0.05 : 0))))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { over = $0 }
        .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ToolPage: View {
    @ObservedObject var model: AppModel
    let tool: Tool
    @ObservedObject private var live = CaptionPrefs.shared
    @ObservedObject private var languages = TranslatePrefs.shared
    @ObservedObject private var formulas = ModelStore.shared
    @ObservedObject private var hand = ModelStore.hand

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                Text(tool.title).font(Theme.titleFont(24))
                Text(detail).foregroundStyle(.secondary).lineLimit(2)      // not fixedSize: it would stretch the whole window
                HStack(spacing: 10) { buttons }.controlSize(.large).padding(.top, 13)
            }
            .padding(.horizontal, 28).padding(.top, 4).padding(.bottom, 6)
            Form {
                notices
                switch tool {
                case .formula: formula
                case .translate: translate
                case .live: captions
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 8)
        }
        .frame(minWidth: 420, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
    }

    private var detail: String {
        switch tool {
        case .formula: T("框住螢幕上的公式，就能貼進 Word。")
        case .translate: T("框住螢幕上的文字，馬上看到譯文。")
        case .live: T("看影片、開會、聽演講時，即時顯示雙語字幕。")
        }
    }

    // MARK: buttons

    @ViewBuilder private var buttons: some View {
        switch tool {
        case .formula:
            main(T("截取公式"), "⌃⌘M", model.actions.snip)
            other(T("剪貼簿圖片"), "⌃⌥⌘M", model.actions.snipClipboard)
        case .translate:
            main(T("截圖翻譯"), "⌃⌘T", model.actions.snipTranslate)
            other(T("翻譯剪貼簿"), "⌃⌥⌘T", model.actions.translateClipboard)
        case .live:
            main(model.liveRunning ? T("停止字幕") : T("開始字幕"), "⌃⌘L", model.actions.toggleLive)
            other(T("逐字稿"), nil, model.actions.showTranscript)
        }
    }

    private func main(_ title: String, _ keys: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { HStack(spacing: 8) { Text(title); Text(keys).font(.callout).opacity(0.75) } }.buttonStyle(.glassProminent)
    }
    private func other(_ title: String, _ keys: String?, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) { Text(title); if let keys { Text(keys).font(.callout).foregroundStyle(.secondary) } }
        }
        .buttonStyle(.glass).tint(Color?.none)      // a tint would fill it like the main button
    }

    // MARK: things that stop the tool from working — only shown when there are any

    @ViewBuilder private var notices: some View {
        let taken = model.hotKeyProblems.filter { ["formula": "M", "translate": "T", "live": "L"][tool.rawValue].map($0.hasSuffix) == true }
        let needsMic = tool == .live && live.source == .microphone
        if needsMic ? model.microphone == .denied : !model.screenRecording {
            Section {
                LabeledContent {
                    Button(T("打開系統設定")) { AppModel.open(needsMic ? "Privacy_Microphone" : "Privacy_ScreenCapture") }
                } label: {
                    warning(needsMic ? T("需要麥克風權限") : T("需要「螢幕與系統錄音」權限"))
                }
            }
        }
        if !taken.isEmpty {
            Section { warning(T("快捷鍵 \(taken.joined(separator: L10n.comma)) 已經被別的 App 用了，請按上面的按鈕。")) }
        }
    }

    private func warning(_ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
    }

    // MARK: options

    @ViewBuilder private var formula: some View {
        if model.engine == .builtin, ModelBox.hasNews(formulas, hand) { Section { ModelBox() } }
        Section {
            Picker(T("自動複製"), selection: $model.output) { ForEach(OutputMode.allCases, id: \.self) { Text($0.title).tag($0) } }
                .pickerStyle(.segmented)
            LabeledContent(T("模型")) {
                HStack(spacing: 10) {
                    Text(model.engine.modelName).foregroundStyle(.secondary)
                    Button(T("更改…")) { model.actions.showSettings(.recognition) }
                }
            }
        }
    }

    @ViewBuilder private var translate: some View {
        Section {
            Picker(T("原文語言"), selection: $languages.from) { LanguageOptions(auto: T("自動判斷")) }
            Picker(T("翻成"), selection: $languages.to) { LanguageOptions(auto: T("自動")) }
        } footer: {
            if languages.to == Translator.auto {
                note(L10n.lang == "en" ? T("自動：英文翻成繁體中文，其他語言翻成英文。")
                     : T("自動：中文翻成英文，其他語言翻成\(L10n.languageName(L10n.lang))。"))
            }
        }
        Section {
            LabeledContent(T("模型")) {
                HStack(spacing: 10) {
                    Text(TextReader.current.modelName).foregroundStyle(.secondary)
                    Button(T("更改…")) { model.actions.showSettings(.recognition) }
                }
            }
            languagePacks
        }
    }

    @ViewBuilder private var captions: some View {
        Section {
            Picker(T("說話的語言"), selection: Binding(get: { live.languageID }, set: { live.pickLanguage($0); restart() })) {
                ForEach(SpeechLanguage.all) { Text($0.title).tag($0.id) }
            }
            Picker(T("翻成"), selection: Binding(get: { live.targetID }, set: { live.targetID = $0; restart() })) { LanguageOptions() }
            Picker(T("聲音來源"), selection: Binding(get: { live.source }, set: { live.source = $0; restart() })) {
                ForEach(AudioSourceKind.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
        }
        Section(T("字幕")) {
            slider(T("字級"), "\(Int(live.fontSize))", $live.fontSize, 14...48)
            slider(T("背景透明度"), "\(Int(((1 - live.opacity / 0.95) * 100).rounded()))%",
                   Binding(get: { (1 - live.opacity / 0.95) * 100 }, set: { live.opacity = (1 - $0 / 100) * 0.95 }), 0...100)
            Picker(T("同時顯示"), selection: $live.visibleLines) { ForEach(1...4, id: \.self) { Text(T("\($0) 句")).tag($0) } }
                .pickerStyle(.segmented)
            Toggle(T("顯示原文"), isOn: $live.showOriginal)
            Toggle(T("鎖定位置和大小"), isOn: $live.locked)
        }
        Section { languagePacks }
    }

    private var languagePacks: some View {
        LabeledContent(T("翻譯語言包")) { Button(T("管理…")) { NSWorkspace.shared.open(Translator.languageSettingsURL) } }
    }

    private func slider(_ title: String, _ value: String, _ v: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        LabeledContent(title) {
            HStack {
                Slider(value: v, in: range).frame(width: 170)
                Text(value).monospacedDigit().foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
            }
        }
    }

    private func note(_ s: String) -> some View { Text(s).font(.caption).foregroundStyle(.secondary) }
    private func restart() { LiveCaptionEngine.shared.restartIfActive() }
}
