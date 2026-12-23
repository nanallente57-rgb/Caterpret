import AppKit
import SwiftUI

/// 公式辨識 result window: the captured pixels (so a wrong region is obvious), the rendered formula, and the
/// editable LaTeX. Editing the LaTeX re-renders the preview; the buttons copy it as a Word equation or as LaTeX.
final class ResultPanel: GlassPanel {
    let model: FormulaModel
    var onCopy: ((String, OutputMode) -> Void)? { didSet { model.onCopy = onCopy } }
    var onRetry: (() -> Void)? { didSet { model.onRetry = onRetry } }
    /// 換辨識方式，再辨識同一張；nil＝打開設定
    var onPickEngine: ((Engine?) -> Void)? { didSet { model.onPickEngine = onPickEngine } }
    /// 把這一張當成手寫或印刷，再辨識一次
    var onPickHand: ((Bool) -> Void)? { didSet { model.onPickHand = onPickHand } }

    init(converter: MathConverter) {
        let m = FormulaModel(converter: converter)
        model = m
        super.init(size: NSSize(width: 580, height: 520), title: "Caterpret", autosave: "CaterpretFormulaPanel") {
            FormulaView(model: m)
        }
    }

    func showCapture(_ png: URL, hand: Bool = false) {
        model.start(capture: png, hand: hand)
        showNearMouse()
    }

    func showResult(_ r: Recognition, copiedAs mode: OutputMode?) {
        model.finish(r, copiedAs: mode)
    }

    func showError(_ e: Error) {
        model.state = .error(e.localizedDescription)
        orderFrontRegardless()
    }

    var latex: String { model.latex }
}

final class FormulaModel: ObservableObject {
    enum State: Equatable { case working, done(String), error(String) }

    @Published var image: NSImage?
    @Published var latex = "" { didSet { render() } }
    @Published private(set) var preview = ""
    @Published var state = State.working
    @Published var note = ""
    @Published var look = MascotLook()
    /// Was this screenshot read as handwriting? nil: there is nothing to choose, the second model is not there or another one reads
    @Published var hand: Bool?
    var onCopy: ((String, OutputMode) -> Void)?
    var onRetry: (() -> Void)?
    var onPickEngine: ((Engine?) -> Void)?
    var onPickHand: ((Bool) -> Void)?
    private let converter: MathConverter
    /// What the model read, and what became of it on screen (繁 or 简)
    private var read = "", shown = ""
    private var copied: OutputMode?

    init(converter: MathConverter) { self.converter = converter }

    func start(capture png: URL, hand asHand: Bool) {
        if let (img, _) = NSImage.capture(png) { image = img }
        latex = ""
        note = ""
        look.roll()
        hand = Settings.canReadHand ? asHand : nil
        state = .working
    }

    func finish(_ r: Recognition, copiedAs mode: OutputMode?) {
        (read, shown, copied) = (r.latex, Chinese.fit(r.latex), mode)
        latex = shown
        note = r.note
        state = .done(mode.map { $0 == .word ? T("已複製 Word 公式") : T("已複製 LaTeX") } ?? T("完成"))
    }

    /// The clipboard follows. From the reading again as long as nobody has edited it
    func write(_ c: Chinese) {
        Chinese.pick(c)
        let mine = c.write(latex == shown ? read : latex)
        if latex != shown { read = latex }
        (shown, latex) = (mine, mine)
        if let copied { copy(copied) }
    }

    func copy(_ mode: OutputMode) {
        copied = mode
        onCopy?(latex, mode)
        state = .done(mode == .word ? T("已複製 Word 公式") : T("已複製 LaTeX"))
    }

    static let broken = "<p class='err'>"
    private func render() {
        guard !latex.isEmpty else { preview = ""; return }
        do {
            preview = try converter.mathML(fromLaTeX: latex)
        } catch {
            preview = "\(Self.broken)\(error.localizedDescription.replacingOccurrences(of: "<", with: "&lt;"))</p>"
        }
    }
}

private struct FormulaView: View {
    @ObservedObject var model: FormulaModel
    private var mascot = MascotChoice()

    var body: some View {
        let who = mascot.who()
        VStack(spacing: 0) {
            PanelHeader(symbol: "function", title: T("公式辨識"), subtitle: subtitle) {
                StatusChip(kind: chipKind, text: chipText).fixedSize().padding(.trailing, who == nil ? 0 : 122)
            }
            VStack(spacing: 12) {
                Card(title: T("截圖")) {
                    if let hand = model.hand { HandSwitch(on: hand) { model.onPickHand?($0) }.disabled(model.state == .working) }
                } content: {
                    CaptureThumb(image: model.image, height: 96)
                }
                .padding(.trailing, who == nil ? 0 : 122)      // room for her
                Card(title: T("預覽"), prominent: true) {
                    HStack(spacing: 0) { Color.clear.frame(width: 1, height: 19); ChineseSwitch(text: model.latex) { model.write($0) } }      // its room is kept: nothing jumps
                } content: {
                    ZStack {
                        if !model.preview.isEmpty { MathPreview(html: model.preview) }
                        switch model.state {
                        case .working where model.latex.isEmpty:
                            VStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text(T("辨識中…")).font(.system(size: 12)).foregroundStyle(.secondary)
                            }
                        case .error(let msg) where !model.preview.contains(FormulaModel.broken):      // else the preview says it
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                                Text(msg).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(nsColor: .windowBackgroundColor).opacity(model.preview.isEmpty ? 0 : 0.9))
                        default: EmptyView()
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 110, maxHeight: .infinity)
                }
                Card(title: "LaTeX", detail: T("可以直接修改")) {
                    MiniButton(symbol: "doc.on.doc", help: T("複製 LaTeX")) { model.copy(.latex) }
                } content: {
                    PlainTextEditor(text: $model.latex, font: .monospacedSystemFont(ofSize: 12.5, weight: .regular))
                        .frame(height: 78)
                }
                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .background(alignment: .topTrailing) { FormulaMascot(who: who, look: model.look, failed: failed) }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            QuietMenu(symbol: "cpu", text: model.note.isEmpty ? Settings.engine.modelName : model.note, help: T("換個模型再讀一次")) {
                Picker("", selection: Binding(get: { Settings.engine }, set: { model.onPickEngine?($0) })) {
                    ForEach(Engine.allCases, id: \.self) { Text($0.modelName).tag($0) }
                }
                .pickerStyle(.inline).labelsHidden()
                Divider()
                Button(T("模型設定…")) { model.onPickEngine?(nil) }
            }
            .disabled(model.state == .working)
            Spacer(minLength: 8)
            Button { model.onRetry?() } label: { Image(systemName: "arrow.clockwise") }
                .buttonStyle(PillButtonStyle()).help(T("再讀一次")).disabled(model.state == .working)
            Button(T("複製 LaTeX")) { model.copy(.latex) }
                .buttonStyle(PillButtonStyle()).disabled(model.latex.isEmpty)
            Button { model.copy(.word) } label: {
                HStack(spacing: 6) { Text(T("複製 Word 公式")); KeyHint(keys: "⏎", onTint: true) }
            }
            .buttonStyle(PillButtonStyle(prominent: true))
            .keyboardShortcut(.defaultAction)
            .disabled(model.latex.isEmpty)
        }
    }

    private var subtitle: String? {
        switch model.state {
        case .working: return nil
        case .done(let s): return s == T("已複製 Word 公式") ? T("到 Word 按 ⌘V 貼上") : nil
        case .error: return nil
        }
    }
    private var failed: Bool { if case .error = model.state { true } else { false } }
    private var chipKind: StatusChip.Kind {
        switch model.state { case .working: return .working; case .done: return .done; case .error: return .error }
    }
    private var chipText: String {
        switch model.state { case .working: return T("辨識中"); case .done(let s): return s; case .error: return T("失敗") }
    }
}
