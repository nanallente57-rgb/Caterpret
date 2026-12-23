import AppKit
import SwiftUI

// 設定（⌘,）：一般、外觀、辨識三頁，和 Pearlite 的設定視窗同一個樣子。各個工具自己的選項在主視窗那一頁

enum SettingsTab: Int, CaseIterable {
    case general, appearance, recognition
    var title: String { switch self { case .general: T("一般"); case .appearance: T("外觀"); case .recognition: T("辨識") } }
    var symbol: String { switch self { case .general: "gearshape"; case .appearance: "paintbrush"; case .recognition: "text.viewfinder" } }
}

private final class Tabs: NSTabViewController {
    override func tabView(_ tabView: NSTabView, didSelect item: NSTabViewItem?) {
        super.tabView(tabView, didSelect: item)
        if let item { view.window?.title = item.label }
    }
}

final class SettingsWindow: NSWindow {
    private let tabs = Tabs()

    init(model: AppModel) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 480, height: 400), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        tabs.tabStyle = .toolbar
        for t in SettingsTab.allCases {
            let c: NSViewController = switch t {
            case .general: host(GeneralSettings(model: model))
            case .appearance: host(AppearanceSettings())
            case .recognition: host(RecognitionSettings(model: model))
            }
            c.title = t.title
            let item = NSTabViewItem(viewController: c)
            item.label = t.title
            item.image = NSImage(systemSymbolName: t.symbol, accessibilityDescription: t.title)
            tabs.addTabViewItem(item)
        }
        isReleasedWhenClosed = false
        toolbarStyle = .preference
        contentViewController = tabs
        collectionBehavior.insert(.moveToActiveSpace)
        retitle()
        center()
    }

    private func host<V: View>(_ v: V) -> NSViewController {
        let c = NSHostingController(rootView: v.formStyle(.grouped).frame(width: 480).fixedSize(horizontal: false, vertical: true).caterpretStyle(redraw: false))
        c.sizingOptions = [.preferredContentSize]
        return c
    }

    var page: SettingsTab {
        get { SettingsTab(rawValue: tabs.selectedTabViewItemIndex) ?? .general }
        set { tabs.selectedTabViewItemIndex = newValue.rawValue }
    }

    /// 換語言：分頁名稱是 AppKit 的，要自己改
    func retitle() {
        for (t, item) in zip(SettingsTab.allCases, tabs.tabViewItems) { item.label = t.title; item.viewController?.title = t.title }
        title = page.title
    }
}

private struct GeneralSettings: View {
    @ObservedObject var model: AppModel
    @AppStorage("uiLanguage") private var language = "system"
    @State private var cacheBytes: Int64 = 0

    var body: some View {
        Form {
            Section {
                Toggle(T("打開 Caterpret 時顯示主視窗"), isOn: $model.showOnLaunch)
            } footer: {
                note(T("關掉主視窗後，Caterpret 仍然留在選單列。"))
            }
            Section {
                Picker(T("語言"), selection: Binding(get: { language }, set: { L10n.set($0) })) {
                    Text(verbatim: "繁體中文").tag("zh-Hant")
                    Text(verbatim: "简体中文").tag("zh-Hans")
                    Text(verbatim: "English").tag("en")
                    Divider()
                    Text(T("跟隨系統")).tag("system")
                }
            }
            Section(T("權限")) {
                permission(T("螢幕與系統錄音"), model.screenRecording ? T("已允許") : T("未允許"), "Privacy_ScreenCapture")
                permission(T("麥克風"), model.microphone == .authorized ? T("已允許") : model.microphone == .notDetermined ? T("用到時再詢問") : T("未允許"),
                           "Privacy_Microphone")
            }
            Section {
                LabeledContent(T("上一張截圖")) { Button(T("打開")) { model.actions.showLastCapture() } }
                LabeledContent(T("暫存檔")) {
                    HStack(spacing: 10) {
                        Text(cacheBytes == 0 ? T("沒有") : ByteCountFormatter.string(fromByteCount: cacheBytes, countStyle: .file))
                            .foregroundStyle(.secondary).monospacedDigit()
                        Button(T("清除")) { Cache.clear(); cacheBytes = Cache.size() }.disabled(cacheBytes == 0)
                    }
                }
            } footer: {
                note(T("包括上一張截圖。清除後不影響使用。"))
            }
        }
        .onAppear { model.refresh(); cacheBytes = Cache.size() }
    }

    private func permission(_ title: String, _ state: String, _ pane: String) -> some View {
        LabeledContent(title) {
            HStack(spacing: 10) {
                Text(state).foregroundStyle(.secondary)
                Button(T("打開系統設定")) { AppModel.open(pane) }
            }
        }
    }
}

private struct AppearanceSettings: View {
    @AppStorage(UITheme.key) private var theme = UITheme.auto.rawValue
    private let here = MascotChoice()
    var body: some View {
        let who = here.who(), picked = UITheme(rawValue: theme) ?? .auto
        Form {
            Section {
                // whoever is here brings a choice of her own
                Picker(T("介面風格"), selection: Binding(get: { who == nil && picked == .auto ? .native : picked }, set: { theme = $0.rawValue })) {
                    if let who { Text(who.name).tag(UITheme.auto) }
                    ForEach(UITheme.own) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                note(T("字幕的大小和透明度，在主視窗的「聽聲翻譯」裡調整。"))
            }
        }
    }
}

private struct RecognitionSettings: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section(content: {
                Picker(T("模型"), selection: $model.engine) { ForEach(Engine.allCases, id: \.self) { Text($0.title).tag($0) } }
                    .pickerStyle(.segmented)
            }, header: { Text(T("公式辨識和截圖翻譯")) }, footer: { note(model.engine.note) })
            // only what belongs to the picked one
            if model.engine == .cloud { CloudModelSection(model: model) } else { LocalModelSection(model: model) }
        }
    }
}

/// 模型設定最下面那一行：連線或測試的結果，和兩個按鈕
@MainActor
private final class ModelStatus: ObservableObject {
    @Published var text = ""
    @Published var failed = false
    @Published var busy = false

    func say(_ s: String, failed f: Bool = false) { text = s; failed = f }

    func run(_ work: () async throws -> Void) async {
        busy = true
        defer { busy = false }
        do { try await work() } catch is CancellationError {} catch { say(error.localizedDescription, failed: true) }
    }

    /// 請模型讀一張 E = mc² 的小圖
    func test(_ recognizer: Recognizer, _ waiting: String) async {
        guard let u = ServerRecognizer.sample() else { return }
        defer { try? FileManager.default.removeItem(at: u) }
        say(waiting)
        await run {
            let r = try await recognizer.recognize(png: u)
            let read = r.latex.filter { !" {}\\,".contains($0) }
            if read.lowercased().contains("e=mc^2") { say(T("測試成功，看得懂公式。")) }
            else { say(T("看得到圖，但是把測試用的公式讀錯了。建議換一個模型。"), failed: true) }
        }
    }

    func row(reload: (() async -> Void)?, test: @escaping () async -> Void, canReload: Bool = true, canTest: Bool) -> some View {
        LabeledContent {
            HStack(spacing: 8) {
                if busy { ProgressView().controlSize(.small) }
                if let reload { Button(T("重新整理")) { Task { await reload() } }.disabled(!canReload) }
                Button(T("測試")) { Task { await test() } }.disabled(!canTest)
            }
            .disabled(busy)
        } label: {
            Text(text).font(.callout).foregroundStyle(failed ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary)).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The heading of a card, with room above the card's right end for whoever sits there
private struct Perched<Who: View>: ViewModifier {
    @ViewBuilder let who: () -> Who
    func body(content: Content) -> some View {
        content.frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottomTrailing) { HStack(alignment: .bottom, spacing: 6, content: who).fixedSize().padding(.trailing, 10).offset(y: 10) }
    }
}

private struct ModelPicker: View {
    let options: [String]
    let picked: String
    let pick: (String) -> Void
    var body: some View {
        Picker(T("模型"), selection: Binding(get: { picked }, set: { pick($0) })) {
            if picked.isEmpty { Text(T("請選擇")).tag("") }
            ForEach(picked.isEmpty || options.contains(picked) ? options : [picked] + options, id: \.self) { id in
                Text(ClaudeModel.all.first { $0.id == id }?.title ?? id).tag(id)
            }
        }
    }
}

/// 在這台 Mac 上跑的：內建 OCR（下載、移除），或本地模型（選服務，列出它有的模型，選一個）。按「測試」看讀不讀得出公式
private struct LocalModelSection: View {
    @ObservedObject var model: AppModel
    @StateObject private var status = ModelStatus()
    @ObservedObject private var formulas = ModelStore.shared
    @State private var service = LocalService.current
    @State private var address = LocalService.other.address
    @State private var picked = LocalService.current.model
    @AppStorage(Mascot.localKey) private var company = ""
    @State private var paws = 0
    @State private var revealed = false
    @State private var leaving = false
    @State private var found: [String] = []
    private var builtin: Bool { model.engine == .builtin }

    var body: some View {
        Section(content: {
            if builtin { ModelBox(inSettings: true) } else {
            Picker(T("來源"), selection: $service) { ForEach(LocalService.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
            if !found.isEmpty || !picked.isEmpty { ModelPicker(options: found, picked: picked, pick: pick) }
            if service == .other {
                TextField(T("網址"), text: $address, prompt: Text(verbatim: "http://127.0.0.1:8080/v1"))
                    .onSubmit { UserDefaults.standard.set(address.trimmingCharacters(in: .whitespaces), forKey: "local.url"); Task { await load() } }
            }
            }
            if !builtin || formulas.state == .installed {
                status.row(reload: builtin ? nil : load, test: { await status.test(model.engine.recognizer, T("測試中，第一次會久一點…")) },
                           canReload: !service.address.isEmpty, canTest: builtin || !picked.isEmpty)
            }
        }, header: {
            HStack(spacing: 6) {
                Text(model.engine.title)
                ForEach(0..<paws, id: \.self) { i in
                    Image(systemName: "pawprint.fill").font(.caption).foregroundStyle(.tint).rotationEffect(.degrees(i % 2 == 0 ? 70 : 110)).offset(y: i % 2 == 0 ? -2 : 2)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .contentShape(Rectangle()).onTapGesture(perform: knock).accessibilityElement(children: .ignore).accessibilityLabel(model.engine.title)
            .onAppear(perform: settle).onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { if $0.object is SettingsWindow { settle() } }
            .modifier(Perched { if revealed { ForEach(Mascot.allCases) { m in MascotPerch(who: m, up: company == m.rawValue, leaving: leaving) { company = company == m.rawValue ? "" : m.rawValue } } } })
        }, footer: {
            if !builtin { note(service == .other ? T("自己架的模型也能用，只要支援 OpenAI 格式。") : T("請選看得懂圖片的模型，名稱裡通常有 VL 或 Vision。")) }
        })
        .onChange(of: formulas.state) { model.modelsChanged() }
        .task(id: builtin ? "" : service.rawValue) {
            if builtin { return status.say("") }
            LocalService.current = service
            found = []
            picked = service.model
            model.modelsChanged()
            await load()
        }
    }

    /// Whoever was not asked to stay is gone when the settings are opened the next time
    private func settle() { (paws, leaving, revealed) = (0, false, Mascot(rawValue: company) != nil) }

    /// The easter egg of the local models: every knock leaves a paw print, the fifth one brings them out. Five more send them home.
    private func knock() {
        guard !leaving, Mascot.claude.image(.smile) != nil else { return }
        withAnimation(.spring(duration: 0.3)) { paws += 1 }
        if paws == 5 {
            guard revealed else { return withAnimation(.spring(duration: 0.5).delay(0.25)) { revealed = true; paws = 0 } }
            (leaving, company) = (true, "")
            Task { try? await Task.sleep(for: .seconds(0.7)); (revealed, leaving) = (false, false); withAnimation { paws = 0 } }
            return
        }
        let n = paws
        Task { try? await Task.sleep(for: .seconds(2)); if paws == n { withAnimation { paws = 0 } } }
    }

    private func pick(_ m: String) {
        picked = m
        service.model = m
        model.modelsChanged()
    }

    private func load() async {
        if service.address.isEmpty {
            found = []
            return status.say(T("輸入網址，再按 Return。"))
        }
        await status.run {
            found = try await ServerRecognizer(service: service).models()
            status.say(found.isEmpty ? T("裡面還沒有模型，請先下載一個。") : T("找到 \(found.count) 個模型。"))
        }
    }
}

/// 雲端模型：選哪一家，貼上自己的金鑰，再從這把金鑰能用的模型裡選
private struct CloudModelSection: View {
    @ObservedObject var model: AppModel
    @StateObject private var status = ModelStatus()
    @State private var service = CloudService.current
    @State private var picked = CloudService.current.model
    @State private var found: [String] = []
    @State private var key = ""
    @State private var hasKey = false
    @AppStorage(Mascot.cloudKey) private var company = true

    var body: some View {
        Section(content: {
            Picker(T("用哪一家"), selection: $service) { ForEach(CloudService.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
            HStack {
                SecureField(T("API 金鑰"), text: $key, prompt: Text(hasKey ? T("已儲存，輸入新的可以更換") : T("貼上金鑰"))).onSubmit { save() }
                if !key.isEmpty { Button(T("儲存")) { save() } }
                else if hasKey { Button(T("移除")) { service.setKey(nil); Task { await show() } } }
            }
            if hasKey {
                if !found.isEmpty || !picked.isEmpty { ModelPicker(options: found, picked: picked, pick: pick) }
                status.row(reload: load, test: { await status.test(CloudRecognizer(service: service), T("測試中…")) }, canReload: true, canTest: !picked.isEmpty)
            }
        }, header: {
            Text(T("雲端模型")).modifier(Perched { if hasKey { MascotPerch(who: Mascot(service), up: company) { company.toggle() }.id(service) } })
        }, footer: {
            note(service == .openai ? T("金鑰只存在這台 Mac。API 要另外付費，不包含在 ChatGPT 訂閱裡。")
                 : T("金鑰只存在這台 Mac。API 要另外付費，不包含在訂閱裡。"))
        })
        .task(id: service) {
            CloudService.current = service
            key = ""
            await show()
        }
    }

    private func show() async {
        found = []
        status.say("")
        picked = service.model
        hasKey = service.key != nil
        model.modelsChanged()
        if hasKey { await load() }
    }

    private func save() {
        let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !k.isEmpty else { return }
        service.setKey(k)
        key = ""
        Task { await show() }
    }

    private func pick(_ m: String) {
        picked = m
        service.model = m
        model.modelsChanged()
    }

    private func load() async {
        await status.run {
            found = try await CloudRecognizer(service: service).models()
            status.say(picked.isEmpty ? T("金鑰可以用，選一個模型。") : T("金鑰可以用。"))
        }
    }
}

private func note(_ s: String) -> some View {
    Text(s).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
}
