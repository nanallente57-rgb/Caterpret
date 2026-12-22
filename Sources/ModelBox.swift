import SwiftUI

/// Downloading the app's own model: one row with a button, the same in the main window and in the settings.
struct ModelBox: View {
    @ObservedObject private var formulas = ModelStore.shared
    /// The settings also say that it is installed, and can remove it
    var inSettings = false
    @State private var askRemove = false

    var body: some View {
        content
            .onAppear { formulas.refresh() }
            .alert(T("要移除模型嗎？"), isPresented: $askRemove) {
                Button(T("移到垃圾桶"), role: .destructive) { formulas.remove() }
                Button(T("取消"), role: .cancel) {}
            } message: {
                Text(T("之後要用內建 OCR，得再下載一次。Pearlite 也用這個模型的話，那邊也會跟著不能用。"))
            }
    }

    @ViewBuilder private var content: some View {
        switch formulas.state {
        case .missing:
            row(T("下載模型"), T("\(ModelStore.megabytes(ModelStore.bytes))，只要一次。之後都不用連網。"), "arrow.down.circle.fill", .tint) {
                Button(T("下載")) { formulas.download() }.buttonStyle(.borderedProminent)
            }
        case .downloading:
            VStack(alignment: .leading, spacing: 8) {
                row(T("正在下載模型"), formulas.progressText, "arrow.down.circle.fill", .tint) { Button(T("暫停")) { formulas.pause() } }
                ProgressView(value: formulas.fraction)
            }
        case .paused:
            VStack(alignment: .leading, spacing: 8) {
                row(T("下載已暫停"), formulas.progressText, "pause.circle.fill", .secondary) {
                    Button(T("放棄")) { formulas.discard() }
                    Button(T("繼續")) { formulas.download() }.buttonStyle(.borderedProminent)
                }
                ProgressView(value: formulas.fraction).tint(.secondary)
            }
        case .checking:
            row(T("正在檢查檔案"), T("快好了。"), "checkmark.circle", .tint) { ProgressView().controlSize(.small) }
        case .failed(let why):
            row(T("下載沒有完成"), why, "exclamationmark.triangle.fill", .orange) {
                Button(formulas.received > 0 ? T("繼續") : T("再試一次")) { formulas.download() }.buttonStyle(.borderedProminent)
            }
        case .installed:
            if inSettings {
                row(T("已安裝"), T("PaddleOCR-VL 1.6，\(ModelStore.megabytes(ModelStore.bytes))，不用連網。"), "checkmark.circle.fill", .green) {
                    Button(T("移除…")) { askRemove = true }
                }
            } else if formulas.justInstalled {
                row(T("模型裝好了"), T("按 ⌃⌘M 框一條公式試試看。"), "checkmark.circle.fill", .green) { EmptyView() }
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
