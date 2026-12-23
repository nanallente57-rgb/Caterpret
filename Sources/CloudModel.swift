import Foundation

// 雲端模型：Claude、OpenAI（Codex 也是它的）、Gemini，用自己的 API 金鑰。只上傳框選的那張圖。
// Swift 沒有這幾家的官方套件，所以直接送 HTTPS

enum CloudService: String, CaseIterable, Identifiable {
    case claude, openai, gemini
    private static let env = ProcessInfo.processInfo.environment
    var id: String { rawValue }
    var title: String { switch self { case .claude: "Claude"; case .openai: "OpenAI"; case .gemini: "Gemini" } }
    static var current: CloudService {
        get { CloudService(rawValue: env["CATERPRET_CLOUD_SERVICE"] ?? UserDefaults.standard.string(forKey: "cloud.service") ?? "") ?? .claude }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "cloud.service") }
    }
    /// 選好的模型；還沒選是空的
    var model: String {
        get {
            if let m = Self.env["CATERPRET_CLOUD_MODEL"] { return m }
            return self == .claude ? Settings.claudeModel.id : UserDefaults.standard.string(forKey: "cloud.model.\(rawValue)") ?? ""
        }
        nonmutating set {
            if self == .claude { Settings.claudeModel = ClaudeModel.byID(newValue) } else { UserDefaults.standard.set(newValue, forKey: "cloud.model.\(rawValue)") }
        }
    }
    var modelName: String { self == .claude ? ClaudeModel.byID(model).name : model }
    var key: String? { Keychain.key(account) }
    func setKey(_ k: String?) {
        Keychain.setKey(k, account)
        var s = Self.keyed
        if k?.isEmpty == false { s.insert(rawValue) } else { s.remove(rawValue) }
        UserDefaults.standard.set(s.sorted().joined(separator: ","), forKey: Self.keyedKey)
    }
    /// Which services have a key, noted down so that drawing a window does not have to open the keychain
    static let keyedKey = "cloud.keys"
    private static var keyed: Set<String> { Set((UserDefaults.standard.string(forKey: keyedKey) ?? "").split(separator: ",").map(String.init)) }
    var hasKey: Bool { Self.keyed.contains(rawValue) }
    private var account: String { switch self { case .claude: "anthropic-api-key"; case .openai: "openai-api-key"; case .gemini: "gemini-api-key" } }

    /// 測試時可以換成這台 Mac 上的假服務，別的位址一律不收，金鑰才不會送錯地方
    fileprivate var base: String {
        if let t = Self.env["CATERPRET_CLOUD_URL"], URL(string: t)?.host == "127.0.0.1" { return "\(t)/\(rawValue)" }
        switch self {
        case .claude: return "https://api.anthropic.com/v1"
        case .openai: return "https://api.openai.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta"
        }
    }
}

struct CloudRecognizer: Recognizer {
    let service: CloudService

    static let formula = """
    You convert a screenshot of mathematical content into LaTeX that will be converted to a Microsoft Word equation.
    Rules:
    - Output only the LaTeX source: no $ or \\[ \\] delimiters, no Markdown code fences, no explanation.
    - Transcribe exactly what is shown. Do not solve, simplify, reorder or correct anything.
    - Multi-line derivations: \\begin{aligned} … \\end{aligned} with & before the relation symbol and \\\\ between lines. Piecewise definitions: \\begin{cases}. Matrices: pmatrix, bmatrix or vmatrix as drawn.
    - Words that are not math go inside \\text{…} in their original language and script. Keep Traditional Chinese characters Traditional; never convert to Simplified.
    - Use only commands supported by KaTeX/Temml (standard LaTeX math, amsmath, amssymb).
    - If the image contains no math, output its text inside \\text{…}.
    """

    func recognize(png: URL) async throws -> Recognition {
        let t0 = Date()
        let r = try await ask(Self.formula, "Transcribe this into LaTeX.", png)
        return Recognition(latex: LaTeXCleanup.normalize(r.text), seconds: Date().timeIntervalSince(t0), note: r.note)
    }

    func recognizeText(png: URL) async throws -> String {
        try await ask(ServerRecognizer.text, "Transcribe the text.", png).text
    }

    /// 這把金鑰能用、而且看得懂圖片的模型，新的在前面。每家一直在換，所以現查，不寫死；Claude 的附價格，用自己的清單
    func models() async throws -> [String] {
        let j = try await send(request(service == .gemini ? "/models?pageSize=1000" : "/models", timeout: 15))
        switch service {
        case .claude:
            return ClaudeModel.all.map(\.id)
        case .openai:
            let not = ["audio", "realtime", "live", "tts", "transcribe", "image", "search", "instruct", "embedding", "cyber", "gpt-3", "gpt-4-", "oss"]
            var all: [(id: String, created: Int)] = []
            for m in j["data"] as? [[String: Any]] ?? [] {
                guard let id = m["id"] as? String, id.hasPrefix("gpt-"), id != "gpt-4", m["shutdown_date"] as? String == nil else { continue }
                let dated = id.range(of: #"\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil      // 同一個模型的舊日期版本
                if !dated, !not.contains(where: { id.contains($0) }) { all.append((id, m["created"] as? Int ?? 0)) }
            }
            all.sort { a, b in a.created == b.created ? a.id.compare(b.id, options: .numeric) == .orderedDescending : a.created > b.created }
            return all.map(\.id)
        case .gemini:
            let not = ["image", "tts", "audio", "live", "embedding", "robotics", "computer-use", "translate"]
            return (j["models"] as? [[String: Any]] ?? [])
                .filter { ($0["supportedGenerationMethods"] as? [String] ?? []).contains("generateContent") }
                .compactMap { ($0["name"] as? String)?.replacingOccurrences(of: "models/", with: "") }
                .filter { id in id.hasPrefix("gemini-") && !not.contains { id.contains($0) } }
                .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
        }
    }

    // MARK: 問一次

    private func ask(_ system: String, _ user: String, _ png: URL) async throws -> (text: String, note: String) {
        guard service.key != nil else { throw SnipError.config(T("還沒有 \(service.title) 的 API 金鑰。到「設定 → 辨識」輸入，或改用內建 OCR。")) }
        guard !service.model.isEmpty else { throw SnipError.config(T("還沒有選模型。到「設定 → 辨識」選一個。")) }
        let (data, type) = try ImageUtil.forUpload(png, maxSide: 1568)
        let image = data.base64EncodedString()
        switch service {
        case .claude: return try await claude(system, user, image, type)
        case .openai: return try await openAI(system, user, image, type)
        case .gemini: return try await gemini(system, user, image, type)
        }
    }

    private func claude(_ system: String, _ user: String, _ image: String, _ type: String) async throws -> (String, String) {
        var model = ClaudeModel.byID(service.model)
        var body: [String: Any] = [
            "model": model.id, "max_tokens": 4096, "output_config": ["effort": "low"], "system": system,
            "messages": [["role": "user", "content": [
                ["type": "image", "source": ["type": "base64", "media_type": type, "data": image]],
                ["type": "text", "text": user],
            ]]],
        ]
        var r = try request("/messages", timeout: 90)
        if model.supportsFallbacks {
            // If a safety classifier declines, the server retries on a fallback model instead of failing.
            r.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
            body["fallbacks"] = "default"
        }
        let j = try await send(r, body)
        let stop = j["stop_reason"] as? String
        let text = (j["content"] as? [[String: Any]] ?? []).filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        let said = try checked(text, cut: stop == "max_tokens", refused: stop == "refusal")
        let u = j["usage"] as? [String: Any] ?? [:]
        let i = (u["input_tokens"] as? Int ?? 0) + (u["cache_read_input_tokens"] as? Int ?? 0), o = u["output_tokens"] as? Int ?? 0
        if let id = j["model"] as? String, let other = ClaudeModel.all.first(where: { id.hasPrefix($0.id) }) { model = other }      // the one that really answered
        let cost = (Double(i) * model.inputPerMTok + Double(o) * model.outputPerMTok) / 1_000_000
        return (said, T("\(model.name) · 約 US$\(String(format: "%.4f", cost))"))
    }

    private func openAI(_ system: String, _ user: String, _ image: String, _ type: String) async throws -> (String, String) {
        let j = try await send(request("/responses", timeout: 120), [
            "model": service.model, "instructions": system, "max_output_tokens": 8192, "store": false,
            "input": [["role": "user", "content": [
                ["type": "input_text", "text": user],
                ["type": "input_image", "image_url": "data:\(type);base64,\(image)"],
            ]]],
        ], thinking: ["reasoning": ["effort": "low"]])
        let parts = (j["output"] as? [[String: Any]] ?? []).filter { $0["type"] as? String == "message" }.flatMap { $0["content"] as? [[String: Any]] ?? [] }
        let text = parts.filter { $0["type"] as? String == "output_text" }.compactMap { $0["text"] as? String }.joined()
        let why = (j["incomplete_details"] as? [String: Any])?["reason"] as? String
        let said = try checked(text, cut: why == "max_output_tokens", refused: why == "content_filter" || (text.isEmpty && parts.contains { $0["type"] as? String == "refusal" }))
        return (said, service.model)
    }

    private func gemini(_ system: String, _ user: String, _ image: String, _ type: String) async throws -> (String, String) {
        let j = try await send(request("/models/\(service.model):generateContent", timeout: 120), [
            "systemInstruction": ["parts": [["text": system]]],
            "contents": [["role": "user", "parts": [["inlineData": ["mimeType": type, "data": image]], ["text": user]]]],
            "generationConfig": ["maxOutputTokens": 8192],
        ], thinking: ["generationConfig": ["maxOutputTokens": 8192, "thinkingConfig": ["thinkingLevel": "LOW"]]])
        let c = (j["candidates"] as? [[String: Any]])?.first, why = c?["finishReason"] as? String ?? ""
        let text = ((c?["content"] as? [String: Any])?["parts"] as? [[String: Any]] ?? []).filter { $0["thought"] as? Bool != true }.compactMap { $0["text"] as? String }.joined()
        let blocked = (j["promptFeedback"] as? [String: Any])?["blockReason"] != nil || ["SAFETY", "RECITATION", "BLOCKLIST", "PROHIBITED_CONTENT", "SPII"].contains(why)
        let said = try checked(text, cut: why == "MAX_TOKENS", refused: blocked)
        return (said, service.model)
    }

    private func checked(_ text: String, cut: Bool, refused: Bool) throws -> String {
        if refused { throw SnipError.engine(T("\(service.title) 不肯讀這張圖。換一張，或換個模型試試。")) }
        if cut { throw SnipError.engine(T("內容太多，模型沒有讀完。框小一點再試一次。")) }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw SnipError.engine(T("\(service.title) 沒有讀出東西，請再試一次。")) }
        return t
    }

    private func request(_ path: String, timeout: Double) throws -> URLRequest {
        guard let key = service.key, let url = URL(string: service.base + path) else { throw SnipError.config(T("還沒有 \(service.title) 的 API 金鑰。到「設定 → 辨識」輸入，或改用內建 OCR。")) }
        var r = URLRequest(url: url, timeoutInterval: timeout)
        switch service {
        case .claude: r.setValue(key, forHTTPHeaderField: "x-api-key"); r.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        case .openai: r.setValue("Bearer \(key)", forHTTPHeaderField: "authorization")
        case .gemini: r.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        }
        return r
    }

    /// `thinking`：請它少想一點，比較快也比較便宜。不收這個設定的模型，拿掉再送一次
    private func send(_ r: URLRequest, _ body: [String: Any]? = nil, thinking: [String: Any] = [:]) async throws -> [String: Any] {
        var r = r
        if let body {
            r.httpMethod = "POST"
            r.setValue("application/json", forHTTPHeaderField: "content-type")
            r.httpBody = try JSONSerialization.data(withJSONObject: body.merging(thinking) { $1 })
        }
        let data: Data, resp: URLResponse
        do { (data, resp) = try await Net.session.data(for: r) } catch {
            if (error as? URLError)?.code == .cancelled { throw CancellationError() }
            Diag.log("\(service.rawValue): \(error)")
            throw SnipError.engine(T("連不到 \(service.title)。請檢查網路，再試一次。"))
        }
        let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if code == 200 { return j }
        let said = String(((j["error"] as? [String: Any])?["message"] as? String ?? String(decoding: data, as: UTF8.self)).prefix(300))
        let low = said.lowercased()
        Diag.log("\(service.rawValue) \(code): \(said)")
        if code == 400, !thinking.isEmpty, ["reasoning", "effort", "thinking"].contains(where: low.contains) { return try await send(r, body) }
        if [401, 403].contains(code) || low.contains("api key not valid") { throw SnipError.config(T("\(service.title) 不接受這把金鑰，請檢查有沒有貼完整。（\(said)）")) }
        if code == 429 { throw SnipError.config(T("\(service.title) 的額度用完了，或是用得太頻繁。（\(said)）")) }
        throw SnipError.engine(T("\(service.title) 出了問題，請稍後再試。（\(said)）"))
    }
}
