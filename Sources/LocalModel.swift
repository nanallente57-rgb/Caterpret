import AppKit
import Foundation

// 本地模型：自己在這台 Mac 上裝好的，截圖不會離開電腦。Ollama、LM Studio，
// 或「其他」：任何相容 OpenAI 格式的本機服務（llama.cpp…）。Ollama 轉送到雲端的模型不列出來

enum LocalService: String, CaseIterable, Identifiable {
    case ollama, lmstudio, other
    private static let env = ProcessInfo.processInfo.environment
    var id: String { rawValue }
    var title: String { switch self { case .ollama: "Ollama"; case .lmstudio: "LM Studio"; case .other: T("其他") } }
    var address: String {
        switch self {
        case .ollama: "http://127.0.0.1:11434/v1"
        case .lmstudio: "http://127.0.0.1:1234/v1"
        case .other: Self.env["CATERPRET_LOCAL_URL"] ?? UserDefaults.standard.string(forKey: "local.url") ?? ""
        }
    }
    static var current: LocalService {
        get { LocalService(rawValue: env["CATERPRET_LOCAL_SERVICE"] ?? UserDefaults.standard.string(forKey: "local.service") ?? "") ?? .ollama }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "local.service") }
    }
    /// 選好的模型；還沒選是空的
    var model: String {
        get { Self.env["CATERPRET_LOCAL_MODEL"] ?? UserDefaults.standard.string(forKey: "local.model.\(rawValue)") ?? "" }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: "local.model.\(rawValue)") }
    }
}

struct ServerRecognizer: Recognizer {
    let service: LocalService

    private static let formula = CloudRecognizer.formula
    static let text = """
    Transcribe all the text in this image exactly as written, in its original language and script. Do not translate, correct or explain anything. \
    Join the lines of one paragraph into one line. Output only the text.
    """

    func recognize(png: URL) async throws -> Recognition {
        let t0 = Date()
        let raw = try await ask(Self.formula, png)
        return Recognition(latex: LaTeXCleanup.normalize(raw),
                           seconds: Date().timeIntervalSince(t0), note: service.model)
    }

    func recognizeText(png: URL) async throws -> String {
        try await ask(Self.text, png)
    }

    /// 可以選的模型。算向量的和轉送到雲端的不列
    func models() async throws -> [String] {
        let j = try await send(request("/models", timeout: 5))
        return (j["data"] as? [[String: Any]] ?? []).compactMap { $0["id"] as? String }
            .filter { !$0.lowercased().contains("embed") && !$0.lowercased().hasSuffix("cloud") }.sorted()
    }

    private func ask(_ prompt: String, _ png: URL) async throws -> String {
        guard !service.model.isEmpty else { throw SnipError.config(T("還沒有選模型。到「設定 → 辨識」選一個。")) }
        let (data, type) = try ImageUtil.forUpload(png, maxSide: 1568)
        var r = try request("/chat/completions", timeout: 180)      // 第一次要先載入模型，會比較久
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        r.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": service.model, "temperature": 0, "max_tokens": 4096, "stream": false,
            "messages": [["role": "user", "content": [
                ["type": "text", "text": prompt],
                ["type": "image_url", "image_url": ["url": "data:\(type);base64," + data.base64EncodedString()]],
            ]]],
        ] as [String: Any])
        let choice = (try await send(r)["choices"] as? [[String: Any]])?.first
        if choice?["finish_reason"] as? String == "length" { throw SnipError.engine(T("內容太多，模型沒有讀完。框小一點再試一次。")) }
        let said = ((choice?["message"] as? [String: Any])?["content"] as? String ?? "")
            .replacingOccurrences(of: "(?s)<think>.*?</think>", with: "", options: .regularExpression)      // 會先思考的模型
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !said.isEmpty else { throw SnipError.engine(T("這個模型沒有讀出東西，可能看不懂圖片。換一個看得懂圖片的模型試試。")) }
        return said
    }

    private func request(_ path: String, timeout: Double) throws -> URLRequest {
        let base = service.address.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        guard let url = URL(string: base + path), let host = url.host, ["http", "https"].contains(url.scheme) else { throw SnipError.config(T("網址不對，請檢查有沒有打錯。")) }
        guard ["localhost", "127.0.0.1", "::1", "[::1]"].contains(host) else { throw SnipError.config(T("只能用這台 Mac 上的模型，網址要以 http://localhost 或 http://127.0.0.1 開頭。")) }
        return URLRequest(url: url, timeoutInterval: timeout)
    }

    private func send(_ r: URLRequest) async throws -> [String: Any] {
        let data: Data, resp: URLResponse
        do { (data, resp) = try await Net.session.data(for: r) } catch {
            if (error as? URLError)?.code == .cancelled { throw CancellationError() }
            if (error as? URLError)?.code == .timedOut { throw SnipError.engine(T("模型太久沒有回應，請再試一次。")) }
            throw SnipError.engine(service == .other ? T("這個網址沒有回應。請確認模型已經打開。")
                                   : service == .lmstudio ? T("連不到 LM Studio。請先打開它，再到它的 Developer 頁啟動伺服器。")
                                   : T("連不到 \(service.title)。請先打開它。"))
        }
        let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            let said = (j["error"] as? [String: Any])?["message"] as? String ?? j["error"] as? String ?? ""
            Diag.log("\(service.rawValue) \(code): \(said)")
            throw SnipError.engine(said.isEmpty ? T("模型沒有讀成功，請再試一次。") : T("模型出了問題：\(String(said.prefix(200)))"))
        }
        return j
    }

    /// 設定裡「測試」用的小公式
    @MainActor static func sample() -> URL? {
        let img = NSImage(size: NSSize(width: 220, height: 80), flipped: false) { r in
            NSColor.white.setFill(); r.fill()
            let font = NSFont(name: "Times New Roman Italic", size: 34) ?? .systemFont(ofSize: 34)
            let s = NSMutableAttributedString(string: "E = mc", attributes: [.font: font, .foregroundColor: NSColor.black])
            s.append(NSAttributedString(string: "2", attributes: [.font: NSFont(name: "Times New Roman", size: 21) ?? font, .foregroundColor: NSColor.black, .baselineOffset: 14]))
            s.draw(at: NSPoint(x: 40, y: 20))
            return true
        }
        guard let t = img.tiffRepresentation, let png = NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:]) else { return nil }
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("Caterpret-model-test.png")
        return (try? png.write(to: u)) != nil ? u : nil
    }
}
