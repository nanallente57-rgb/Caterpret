import AppKit
import AVFoundation
import SwiftUI

/// The three tools; also the pages of the main window.
enum Tool: String, CaseIterable, Identifiable {
    case formula, translate, live
    var id: String { rawValue }
    var title: String {
        switch self {
        case .formula: T("公式辨識")
        case .translate: T("截圖翻譯")
        case .live: T("聽聲翻譯")
        }
    }
    var symbol: String {
        switch self {
        case .formula: "function"
        case .translate: "text.viewfinder"
        case .live: "waveform"
        }
    }
}

struct Actions {
    var snip: () -> Void = {}
    var snipClipboard: () -> Void = {}
    var snipTranslate: () -> Void = {}
    var translateClipboard: () -> Void = {}
    var toggleLive: () -> Void = {}
    var showTranscript: () -> Void = {}
    var showMain: () -> Void = {}
    var showSettings: (SettingsTab?) -> Void = { _ in }
    var showLastCapture: () -> Void = {}
}

/// What the main window, the settings window and the menu bar panel show and change.
@MainActor
final class AppModel: ObservableObject {
    @Published var tool: Tool? = .formula
    @Published var engine = Settings.engine { didSet { Settings.engine = engine } }
    @Published var output = Settings.outputMode { didSet { Settings.outputMode = output } }
    @Published var showOnLaunch = Settings.showControlOnLaunch { didSet { Settings.showControlOnLaunch = showOnLaunch } }
    @Published var liveRunning = false
    @Published var screenRecording = false
    @Published var microphone = AVAuthorizationStatus.notDetermined
    @Published var hotKeyProblems: [String] = []
    var actions = Actions()

    init() { refresh() }

    func refresh() {
        screenRecording = CGPreflightScreenCaptureAccess()
        microphone = AVCaptureDevice.authorizationStatus(for: .audio)
        Task { await TranslationLanguages.shared.refresh() }
    }

    /// 換了模型或金鑰：顯示模型名稱的地方跟著換
    func modelsChanged() { objectWillChange.send() }

    static func open(_ privacyPane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(privacyPane)")!)
    }
}

/// 可以清除的檔案：快取、暫存截圖、記錄檔、最後一張截圖。引擎、模型和設定都不動
enum Cache {
    private static func targets() -> [URL] {
        let fm = FileManager.default
        let temp = (try? fm.contentsOfDirectory(at: fm.temporaryDirectory, includingPropertiesForKeys: nil)) ?? []
        return ((try? fm.contentsOfDirectory(at: Settings.cacheDir, includingPropertiesForKeys: nil)) ?? [])
            + temp.filter { url in url.lastPathComponent.hasPrefix("Caterpret-") }
            + [Settings.lastCaptureURL, Diag.url]
    }
    static func size() -> Int64 { targets().reduce(0) { $0 + diskSize($1) } }
    static func clear() {
        targets().forEach { try? FileManager.default.removeItem(at: $0) }
    }
    private static func diskSize(_ url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isDirectoryKey]
        guard let v = try? url.resourceValues(forKeys: keys) else { return 0 }
        guard v.isDirectory == true else { return Int64(v.totalFileAllocatedSize ?? 0) }
        let items = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys))
        return (items?.allObjects as? [URL] ?? []).reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: keys))?.totalFileAllocatedSize ?? 0) }
    }
}
