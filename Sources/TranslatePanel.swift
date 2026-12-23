import AppKit
import SwiftUI

/// 截圖翻譯 window: the languages (自動 or picked), the capture, the recognized text (editable — fix an OCR slip and
/// translate again), and the translation, which gets the most room and the main button.
final class TranslatePanel: GlassPanel {
    let model = TranslateModel()

    init() {
        let m = model
        super.init(size: NSSize(width: 560, height: 560), title: "Caterpret", autosave: "CaterpretTranslatePanel") {
            TranslateView(model: m)
        }
    }

    /// Screenshot (or clipboard image): read the text, then translate it.
    func translate(capture png: URL) {
        model.look.roll()
        model.image = NSImage.capture(png)?.image
        model.reset(T("讀取文字中"))
        model.capture = try? Data(contentsOf: png)
        showNearMouse()
        Task { @MainActor in await model.read() }
    }

    /// docs/tools only: a capture picture with known text, without running OCR.
    func debugShow(image: NSImage?, text: String) {
        translate(text: text)
        model.image = image
        if image != nil { model.ocrNote = "" }
    }

    /// Text that is already text (clipboard): translate directly.
    func translate(text: String) {
        model.look.roll()
        model.image = nil
        model.reset(T("翻譯中"))
        model.capture = nil
        model.original = text.trimmingCharacters(in: .whitespacesAndNewlines)
        model.ocrNote = T("剪貼簿文字")
        showNearMouse()
        Task { @MainActor in await model.run() }
    }
}

@MainActor
final class TranslateModel: ObservableObject {
    enum State: Equatable { case working(String), done(String), error(String) }

    @Published var image: NSImage?
    @Published var original = ""
    @Published var translation = ""
    @Published var state = State.working("")
    @Published var look = MascotLook()
    /// What 自動 came to for the text on show.
    @Published var pair: (from: String, to: String)?
    /// 每次都從平常的設定（自動）開始；在這裡換語言只管眼前這一段
    @Published var from = Translator.auto
    @Published var to = Translator.auto
    @Published var ocrNote = ""
    @Published var needsLanguagePack = false
    /// 這張截圖自己的內容：檔案只有「最後一張截圖」一個，換模型重讀前可能已經被別的截圖蓋掉
    var capture: Data?
    /// 換模型：不給就是打開設定
    var onPickEngine: (Engine?) -> Void = { _ in }
    @Published var reader = TextReader.current
    private var asRead = "", shown = ""         // what the model read, and what became of it on screen (繁 or 简)
    private var request = 0          // a slower, older translation must not overwrite a newer one

    func reset(_ s: String) {
        request += 1
        from = TranslatePrefs.shared.from
        to = TranslatePrefs.shared.to
        original = ""
        asRead = ""
        translation = ""
        pair = nil
        needsLanguagePack = false
        ocrNote = ""
        reader = .current
        state = .working(s)
    }

    /// 讀出截圖裡的文字，再翻譯。換了模型就用新的重讀一次，選好的語言留著
    func read() async {
        guard let capture else { return }
        request += 1
        let id = request
        (original, translation, pair, needsLanguagePack, state) = ("", "", nil, false, .working(T("讀取文字中")))
        do {
            let start = Date()
            try capture.write(to: Settings.lastCaptureURL)
            let (text, engine) = try await TextOCR.read(Settings.lastCaptureURL, language: from, with: reader)
            Diag.log(String(format: "text OCR %d chars via %@ in %.2fs", text.count, engine, Date().timeIntervalSince(start)))
            guard isCurrent(id) else { return }
            guard !text.isEmpty else { throw TranslateError.noText(T("截圖裡沒有找到文字。")) }
            (asRead, shown) = (text, Chinese.fit(text, from: from, to: to))
            original = shown
            await run()
        } catch {
            if isCurrent(id) { fail(error) }
        }
    }

    func isCurrent(_ id: Int) -> Bool { id == request }

    func run() async {
        request += 1
        let id = request
        state = .working(T("翻譯中"))
        needsLanguagePack = false
        do {
            let r = try await Translator.translate(original, from: from, to: to)
            guard isCurrent(id) else { return }
            translation = r.text
            pair = (r.from, r.to)
            state = .done(T("完成"))
        } catch {
            guard isCurrent(id) else { return }
            translation = ""
            pair = nil
            fail(error)
        }
    }

    /// 自動判斷錯了才用得到：換語言，馬上重新翻譯
    func pick(from: String? = nil, to: String? = nil) {
        if let from { self.from = from }
        if let to { self.to = to }
        if !asRead.isEmpty, original == shown { shown = Chinese.fit(asRead, from: self.from, to: self.to); original = shown }
        if !original.isEmpty { Task { await run() } }
    }

    func fail(_ error: Error) {
        Diag.log("screenshot translation failed: \(error.localizedDescription)")
        state = .error(error.localizedDescription)
        if case TranslateError.notInstalled = error { needsLanguagePack = true }
    }

    /// The meaning stays, so the translation does too
    func write(_ c: Chinese) {
        Chinese.pick(c)
        if original != shown || asRead.isEmpty { asRead = original }
        shown = c.write(asRead)
        original = shown
        if pair?.from.hasPrefix("zh") == true { pair?.from = c.rawValue }
    }

    /// 換個模型再讀一次：以後也用它（設定 → 辨識 裡是同一項），還沒設定好就先去設定。macOS 內建的看不懂公式，所以只管這一張
    func pick(_ r: TextReader) {
        if case .model(let e) = r {
            onPickEngine(e)
            if !e.ready { return onPickEngine(nil) }
        }
        reader = r
        Task { await read() }
    }

    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        state = .done(T("已複製"))
    }
}

private struct TranslateView: View {
    @ObservedObject var model: TranslateModel
    private var mascot = MascotChoice()

    var body: some View {
        let who = mascot.who()
        VStack(spacing: 0) {
            PanelHeader(symbol: "text.viewfinder", title: T("截圖翻譯")) {
                StatusChip(kind: chipKind, text: chipText).fixedSize().padding(.trailing, who == nil || model.image == nil ? 0 : 122)
            }
            VStack(spacing: 12) {
                if model.image != nil {
                    Card(title: T("截圖")) { CaptureThumb(image: model.image, height: 74) }.padding(.trailing, who == nil ? 0 : 122)      // room for her
                }
                Card(title: T("原文"), detail: model.ocrNote.isEmpty ? nil : model.ocrNote,
                     menus: AnyView(HStack(spacing: 10) {
                         LanguageMenu(auto: T("自動判斷"), detected: model.pair?.from, selection: Binding(get: { model.from }, set: { model.pick(from: $0) }))
                         if model.image != nil {
                             QuietMenu(text: model.reader.modelName, help: T("換個模型再讀一次")) {
                                 Picker("", selection: Binding(get: { model.reader }, set: { model.pick($0) })) {
                                     ForEach(TextReader.all, id: \.self) { Text($0.modelName).tag($0) }
                                 }
                                 .pickerStyle(.inline).labelsHidden()
                                 Divider()
                                 Button(T("模型設定…")) { model.onPickEngine(nil) }
                             }
                         }
                     })) {
                    HStack(spacing: 4) {
                        if model.from == Translator.auto, !model.to.hasPrefix("zh") { ChineseSwitch(text: model.original) { model.write($0) } }
                        MiniButton(symbol: "arrow.triangle.2.circlepath", title: T("重新翻譯"), help: T("修改原文後重新翻譯（⌘R）")) {
                            Task { await model.run() }
                        }
                        .keyboardShortcut("r", modifiers: .command)
                        MiniButton(symbol: "doc.on.doc", help: T("複製原文")) { model.copy(model.original) }
                    }
                } content: {
                    PlainTextEditor(text: $model.original, font: .systemFont(ofSize: 13))
                        .frame(minHeight: 70, maxHeight: 130)
                }
                .padding(.trailing, who != nil && model.image == nil ? 122 : 0)
                .background(alignment: .bottomTrailing) {       // no capture: she looks over the edge of the translation
                    if model.image == nil { MascotArt(who: who, pose: pose, height: 142, fade: (1, 1)).offset(x: 10, y: 32) }
                }
                Card(title: T("譯文"), prominent: true,
                     menus: AnyView(LanguageMenu(auto: T("自動"), detected: model.pair?.to, selection: Binding(get: { model.to }, set: { model.pick(to: $0) })))) {
                    ZStack(alignment: .topLeading) {
                        PlainTextEditor(text: $model.translation, font: .systemFont(ofSize: 15, weight: .medium))
                        if case .working(let s) = model.state, model.translation.isEmpty {
                            HStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text("\(s)…").font(.system(size: 13)).foregroundStyle(.secondary)
                            }
                            .padding(12)
                        }
                        if case .error(let msg) = model.state {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                                Text(msg).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                        }
                    }
                    .frame(minHeight: 100, maxHeight: .infinity)
                }
                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .background(alignment: .topTrailing) { if model.image != nil { MascotArt(who: who, pose: pose, height: 136, fade: (0.66, 1)).padding(.top, 6).padding(.trailing, -12) } }
        .task { await TranslationLanguages.shared.refresh() }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if model.needsLanguagePack {
                Button { NSWorkspace.shared.open(Translator.languageSettingsURL) } label: {
                    Label(T("下載翻譯語言包"), systemImage: "arrow.down.circle")
                }
                .buttonStyle(PillButtonStyle())
            }
            Spacer(minLength: 8)
            Button { model.copy(model.translation) } label: {
                HStack(spacing: 6) { Text(T("複製譯文")); KeyHint(keys: "⏎", onTint: true) }
            }
            .buttonStyle(PillButtonStyle(prominent: true))
            .keyboardShortcut(.defaultAction)
            .disabled(model.translation.isEmpty)
        }
    }

    /// She reads along: busy, content, or sorry
    private var pose: MascotPose {
        switch model.state { case .working: model.look.reading; case .done: model.look.pleased; case .error: model.look.sorry }
    }
    private var chipKind: StatusChip.Kind {
        switch model.state { case .working: return .working; case .done: return .done; case .error: return .error }
    }
    private var chipText: String {
        switch model.state { case .working(let s): return s; case .done(let s): return s; case .error: return T("失敗") }
    }
}
