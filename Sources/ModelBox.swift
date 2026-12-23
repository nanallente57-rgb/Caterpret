import SwiftUI

/// Downloading the app's own models, the same in the main window and in the settings: the one everything needs, and one
/// for handwritten formulas for those who want it. The second one is only a tick at the first download and a row in the settings.
struct ModelBox: View {
    @ObservedObject private var main = ModelStore.shared
    @ObservedObject private var hand = ModelStore.hand
    @AppStorage(ModelStore.handKey) private var wantsHand = false
    @AppStorage(Settings.handFirstKey) private var handFirst = false
    /// The settings also say what is installed, and can remove it
    var inSettings = false

    /// Is there anything to show in the main window?
    @MainActor static func hasNews(_ main: ModelStore, _ hand: ModelStore) -> Bool { main.state != .installed || main.justInstalled || hand.isBusy || hand.justInstalled }

    var body: some View {
        if inSettings || main.state != .installed || main.justInstalled {
            ModelRow(store: main, inSettings: inSettings, words: .main) {
                if main.state == .missing, hand.state != .installed {
                    tick($wantsHand, T("也要讀手寫公式"), T("多 \(hand.files.megabytes)，之後也能再加"))
                }
            }
        }
        if inSettings ? main.state == .installed : hand.isBusy || hand.justInstalled {
            ModelRow(store: hand, inSettings: inSettings, words: .hand) {
                if hand.state == .installed { tick($handFirst, T("平常大多讀手寫"), T("勾了就不用每次按")) }
            }
        }
    }

    /// A small choice that belongs to the line above it
    private func tick(_ on: Binding<Bool>, _ title: String, _ detail: String) -> some View {
        Toggle(isOn: on) {
            HStack(spacing: 6) {
                Text(title)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.checkbox).padding(.leading, 36)
    }
}

/// One model: a line with a button
private struct ModelRow<More: View>: View {
    struct Words {
        let symbol: String
        let get, loading, installed, ready, use, remove, removed: () -> String
        let about, have: (String) -> String

        static var main: Words {
            Words(symbol: "arrow.down.circle.fill", get: { T("下載模型") }, loading: { T("正在下載模型") }, installed: { T("已安裝") }, ready: { T("模型裝好了") }, use: { T("按 ⌃⌘M 框一條公式試試看。") },
                  remove: { T("要移除模型嗎？") }, removed: { T("之後要用內建 OCR，得再下載一次。Pearlite 也用這個模型的話，那邊也會跟著不能用。") },
                  about: { T("\($0)，只要一次。之後都不用連網。") }, have: { T("PaddleOCR-VL 1.6，\($0)，不用連網。") })
        }
        static var hand: Words {
            Words(symbol: "pencil.line", get: { T("手寫公式") }, loading: { T("正在下載手寫公式的模型") }, installed: { T("手寫公式") }, ready: { T("可以讀手寫公式了") }, use: { T("哪一條讀錯了，按一下截圖上面的「手寫」。") },
                  remove: { T("要移除手寫公式的模型嗎？") }, removed: { T("之後要用，得再下載一次。") },
                  about: { T("\($0)，手寫的讀得更準。限非商業使用。") }, have: { T("screen2tex，\($0)，限非商業使用。") })
        }
    }

    @ObservedObject var store: ModelStore
    let inSettings: Bool
    let words: Words
    @ViewBuilder let more: () -> More
    @State private var askRemove = false

    var body: some View {
        content
            .onAppear { store.refresh() }
            .alert(words.remove(), isPresented: $askRemove) {
                Button(T("移到垃圾桶"), role: .destructive) { store.remove() }
                Button(T("取消"), role: .cancel) {}
            } message: { Text(words.removed()) }
    }

    @ViewBuilder private var content: some View {
        switch store.state {
        case .missing:
            VStack(alignment: .leading, spacing: 9) {
                row(words.get(), words.about(store.files.megabytes), words.symbol, .tint) {
                    let b = Button(T("下載")) { store.download() }
                    if store === ModelStore.shared { b.buttonStyle(.borderedProminent) } else { b }
                }
                more()
            }
        case .downloading:
            VStack(alignment: .leading, spacing: 8) {
                row(words.loading(), store.progressText, "arrow.down.circle.fill", .tint) { Button(T("暫停")) { store.pause() } }
                ProgressView(value: store.fraction)
            }
        case .paused:
            VStack(alignment: .leading, spacing: 8) {
                row(T("下載已暫停"), store.progressText, "pause.circle.fill", .secondary) {
                    Button(T("放棄")) { store.discard() }
                    Button(T("繼續")) { store.download() }.buttonStyle(.borderedProminent)
                }
                ProgressView(value: store.fraction).tint(.secondary)
            }
        case .checking:
            row(T("正在檢查檔案"), T("快好了。"), "checkmark.circle", .tint) { ProgressView().controlSize(.small) }
        case .failed(let why):
            row(T("下載沒有完成"), why, "exclamationmark.triangle.fill", .orange) {
                Button(store.received > 0 ? T("繼續") : T("再試一次")) { store.download() }.buttonStyle(.borderedProminent)
            }
        case .installed:
            if inSettings {
                VStack(alignment: .leading, spacing: 9) {
                    row(words.installed(), words.have(store.files.megabytes), "checkmark.circle.fill", .green) { Button(T("移除…")) { askRemove = true } }
                    more()
                }
            } else if store.justInstalled {
                row(words.ready(), words.use(), "checkmark.circle.fill", .green) { EmptyView() }
            }
        }
    }

    private func row<S: ShapeStyle, B: View>(_ title: String, _ detail: String, _ symbol: String, _ color: S, @ViewBuilder _ buttons: () -> B) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.title2).foregroundStyle(color).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.callout).foregroundStyle(.secondary).monospacedDigit().fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            buttons()
        }
    }
}
