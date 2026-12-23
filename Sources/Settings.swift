import Foundation
import Security

/// 用哪個模型：App 自己的，在這台 Mac 上另外跑的（Ollama…），或雲端的。只選一次，公式和截圖翻譯都用它
enum Engine: String, CaseIterable {
    case builtin, local, cloud
    var title: String { switch self { case .builtin: T("內建 OCR"); case .local: T("本地模型"); case .cloud: T("雲端模型") } }
    var note: String {
        switch self {
        case .builtin: T("免費，不用連網，截圖不會離開這台 Mac。")
        case .local: T("用你自己裝好的模型，截圖一樣不會離開這台 Mac。")
        case .cloud: T("截圖會傳給 Claude、OpenAI 或 Gemini。要有自己的 API 金鑰，用多少付多少。")
        }
    }
    /// 可以用了：內建的下載過，其他的選好了模型；雲端還要有金鑰
    var ready: Bool {
        switch self {
        case .builtin: ModelFiles.main.isInstalled
        case .local: !LocalService.current.model.isEmpty
        case .cloud: CloudService.current.key != nil && !CloudService.current.model.isEmpty
        }
    }
    /// 用的模型叫什麼；還沒設定好就是「本地模型」「雲端模型」
    var modelName: String { self == .builtin || !ready ? title : self == .local ? LocalService.current.model : CloudService.current.modelName }
    var recognizer: Recognizer {
        switch self { case .builtin: PaddleRecognizer.shared; case .local: ServerRecognizer(service: .current); case .cloud: CloudRecognizer(service: .current) }
    }
}

enum OutputMode: String, CaseIterable {
    case word, latex
    var title: String { self == .word ? "Word" : "LaTeX" }
}

struct ClaudeModel {
    let id: String
    let name: String
    var remark: UIText? = nil
    let inputPerMTok: Double
    let outputPerMTok: Double
    /// Server-side refusal fallback (beta) exists for these; Haiku has none.
    let supportsFallbacks: Bool

    static let all = [
        ClaudeModel(id: "claude-opus-5-5", name: "Claude Opus 5.5", remark: UIText("最準"), inputPerMTok: 4, outputPerMTok: 20, supportsFallbacks: true),
        ClaudeModel(id: "claude-sonnet-5-5", name: "Claude Sonnet 5.5", inputPerMTok: 2, outputPerMTok: 10, supportsFallbacks: true),
        ClaudeModel(id: "claude-haiku-5-5", name: "Claude Haiku 5.5", remark: UIText("最便宜"), inputPerMTok: 0.1, outputPerMTok: 0.5, supportsFallbacks: false),
    ]
    var title: String { remark.map { T("\(name)（\(T($0))）") } ?? name }
    static func byID(_ id: String) -> ClaudeModel { all.first { $0.id == id } ?? all[0] }
}

/// Preferences live in the app's own defaults domain (app.caterpret.Caterpret).
/// Every value can be overridden with an environment variable for command-line tests.
enum Settings {
    private static let d = UserDefaults.standard
    private static let env = ProcessInfo.processInfo.environment
    /// Log and last capture
    static let supportDir: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let u = base.appendingPathComponent("Caterpret")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()
    /// PaddleOCR-VL's model. Not in the app's own folder: Pearlite can use the same copy, and neither app has to know
    /// what the other is called.
    static let paddleDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("PaddleOCR-VL")
    /// Regenerable caches (the engine's Hugging Face module cache) live in macOS's cache folder under the
    /// bundle ID: not backed up by Time Machine, safe to delete anytime, and found by App Cleaner.
    static let cacheDir: URL = {
        let u = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("app.caterpret.Caterpret")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()
    static var showControlOnLaunch: Bool {
        get { d.object(forKey: "showControlOnLaunch") as? Bool ?? true }
        set { d.set(newValue, forKey: "showControlOnLaunch") }
    }

    static var engine: Engine {
        get { Engine(rawValue: env["CATERPRET_ENGINE"] ?? d.string(forKey: "engine") ?? "") ?? .builtin }
        set { d.set(newValue.rawValue, forKey: "engine") }
    }
    static var outputMode: OutputMode {
        get { OutputMode(rawValue: d.string(forKey: "outputMode") ?? "") ?? .word }
        set { d.set(newValue.rawValue, forKey: "outputMode") }
    }
    static var claudeModel: ClaudeModel {
        get { ClaudeModel.byID(env["CATERPRET_CLAUDE_MODEL"] ?? d.string(forKey: "claudeModel") ?? "") }
        set { d.set(newValue.id, forKey: "claudeModel") }
    }
    /// The small Python inside the app that runs the model (made by runtime.sh)
    static var localPython: String {
        env["CATERPRET_PYTHON"] ?? Bundle.main.resourceURL!.appendingPathComponent("python/bin/CaterpretEngine").path
    }
    static var localModel: String {
        env["CATERPRET_MODEL_DIR"] ?? paddleDir.appendingPathComponent("models/\(ModelFiles.main.name)").path
    }
    static var handModel: String {
        env["CATERPRET_HAND_DIR"] ?? paddleDir.appendingPathComponent("models/\(ModelFiles.hand.name)").path
    }
    /// For those who mostly read handwriting: every formula goes to that model first (Settings › Recognition). Normally it
    /// only reads a screenshot again when 手寫 is clicked in the formula window, and the next one starts as print
    static let handFirstKey = "handFirst"
    static var handFirst: Bool { (env["CATERPRET_HAND"].map { $0 == "1" } ?? d.bool(forKey: handFirstKey)) && canReadHand }
    static var canReadHand: Bool { engine == .builtin && ModelFiles.hand.isInstalled }
    /// Minutes the local model stays loaded after the last snip (frees ~1.5 GB RAM afterwards).
    static var localIdleMinutes: Int { d.object(forKey: "localIdleMinutes") as? Int ?? 10 }
    static var lastCaptureURL: URL { supportDir.appendingPathComponent("last-capture.png") }
}

/// Plain-text event log (no images, no API key) for diagnosing captures: ~/Library/Application Support/Caterpret/log.txt
enum Diag {
    static let url = Settings.supportDir.appendingPathComponent("log.txt")
    private static let queue = DispatchQueue(label: "caterpret.log")

    private static var trimmed = false

    static func log(_ msg: String) {
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(msg)\n"
        queue.async {
            if !trimmed {   // once per run: keep the log from growing without bound (last ~256 KB of 1 MB)
                trimmed = true
                if let data = try? Data(contentsOf: url), data.count > 1_000_000 {
                    try? data.suffix(256_000).write(to: url)
                }
            }
            if let h = try? FileHandle(forWritingTo: url) {
                h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close()
            } else {
                try? line.write(to: url, atomically: true, encoding: .utf8)
            }
        }
    }
}

/// API keys are kept in the login keychain, never in defaults or on disk in plain text.
enum Keychain {
    private static let service = "Caterpret"

    private static func item(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    static func key(_ account: String) -> String? {
        if let k = ProcessInfo.processInfo.environment["CATERPRET_API_KEY"], !k.isEmpty { return k }
        var q = item(account), out: AnyObject?
        q[kSecReturnData as String] = true
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func setKey(_ key: String?, _ account: String) {
        SecItemDelete(item(account) as CFDictionary)
        guard let key, !key.isEmpty else { return }
        var add = item(account)
        add[kSecValueData as String] = Data(key.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlocked
        SecItemAdd(add as CFDictionary, nil)
    }
}
