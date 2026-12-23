import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Recognition {
    let latex: String
    let seconds: Double
    let note: String   // the model and, in the cloud, what this call used
}

protocol Recognizer {
    func recognize(png: URL) async throws -> Recognition
    /// 只讀文字（截圖翻譯用）
    func recognizeText(png: URL) async throws -> String
}

/// Requests only go to this Mac or to the cloud service the user picked, so nothing is worth caching: no HTTP cache or
/// cookies on disk.
enum Net {
    static let session = URLSession(configuration: .ephemeral)
}

// MARK: - Local engine (PaddleOCR-VL via MLX, runs in a helper process only while in use)

final class PaddleRecognizer: Recognizer {
    static let shared = PaddleRecognizer()
    private var process: Process?
    private let token = UUID().uuidString
    private let lock = NSLock()

    func recognize(png: URL) async throws -> Recognition { try await recognize(png: png, hand: false) }

    func recognize(png: URL, hand: Bool) async throws -> Recognition {
        let t0 = Date()
        let raw = try await request(png: png, task: hand ? "hand" : "formula")
        let latex = LaTeXCleanup.normalize(raw)
        return Recognition(latex: latex, seconds: Date().timeIntervalSince(t0), note: Engine.builtin.title)
    }

    /// Plain-text OCR (PaddleOCR-VL's "OCR:" task) for screenshot translation; line breaks inside a paragraph are already joined.
    func recognizeText(png: URL) async throws -> String {
        try await request(png: png, task: "text").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func request(png: URL, task: String) async throws -> String {
        let port = try await ensureRunning()
        var req = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/ocr")!, timeoutInterval: 120)
        req.httpMethod = "POST"
        req.setValue(token, forHTTPHeaderField: "X-Token")
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["image": png.path, "task": task])
        let (data, resp) = try await Net.session.data(for: req)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (resp as? HTTPURLResponse)?.statusCode == 200, let raw = json["latex"] as? String else {
            Diag.log("engine: \(json["error"] as? String ?? "no answer")")
            throw SnipError.engine(T("模型沒有讀成功，請再試一次。"))
        }
        return raw
    }

    private var startTask: Task<Int, Error>?

    func stop() {
        lock.withLock {
            process?.terminate()
            process = nil
            startTask = nil
        }
    }

    /// Concurrent snips share one helper; a helper that exited after its idle timeout is restarted.
    private func ensureRunning() async throws -> Int {
        let task: Task<Int, Error> = lock.withLock {
            if let t = startTask, process?.isRunning ?? true { return t }
            let t = Task { try await self.launch() }
            startTask = t
            return t
        }
        do {
            return try await task.value
        } catch {
            lock.withLock { startTask = nil; process = nil }
            throw error
        }
    }

    private func launch() async throws -> Int {
        let python = Settings.localPython
        guard FileManager.default.isExecutableFile(atPath: python) else { throw SnipError.config(T("App 裡少了必要的檔案，請重新下載安裝。")) }
        guard let script = Bundle.main.url(forResource: "ocr_server", withExtension: "py") else { throw SnipError.config(T("App 裡少了必要的檔案，請重新下載安裝。")) }
        guard ModelFiles.main.isInstalled else { throw SnipError.config(T("還沒有下載模型。打開主視窗的「公式辨識」，按「下載」。")) }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: python)
        p.arguments = ["-I", "-B", script.path, "--model", Settings.localModel, "--hand", Settings.handModel, "--idle-minutes", String(Settings.localIdleMinutes)]
        var env = ProcessInfo.processInfo.environment
        env["CATERPRET_TOKEN"] = token
        env["CATERPRET_PARENT_PID"] = String(getpid())   // helper exits if this app dies
        env["HF_HUB_OFFLINE"] = "1"          // the helper never goes online
        env["TRANSFORMERS_OFFLINE"] = "1"
        // Caches go to ~/Library/Caches/app.caterpret.Caterpret, not ~/.cache.
        env["HF_HOME"] = Settings.cacheDir.appendingPathComponent("hf").path
        p.environment = env
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle(forWritingAtPath: "/dev/null")
        try p.run()
        lock.withLock { process = p }

        // The helper prints "READY <port>" once the model is loaded.
        let port: Int = try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global().async {
                var buffer = Data()
                let deadline = Date().addingTimeInterval(180)
                while Date() < deadline {
                    let chunk = out.fileHandleForReading.availableData
                    if chunk.isEmpty { break }
                    buffer.append(chunk)
                    if let s = String(data: buffer, encoding: .utf8), let line = s.split(separator: "\n").first(where: { $0.hasPrefix("READY ") }),
                       let port = Int(line.dropFirst(6).trimmingCharacters(in: .whitespaces)) {
                        cont.resume(returning: port); return
                    }
                }
                Diag.log("engine did not start: \(String(data: buffer, encoding: .utf8)?.suffix(300) ?? "")")
                cont.resume(throwing: SnipError.engine(T("模型沒有打開成功。請結束 Caterpret，重新打開再試一次。")))
            }
        }
        return port
    }
}

// MARK: - Image helpers (always work in pixels, never in points)

enum ImageUtil {
    static func pixelSize(_ url: URL) -> (Int, Int)? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return (w, h)
    }

    /// The original PNG bytes, or a high-quality downscale when the long side exceeds maxSide.
    static func forUpload(_ url: URL, maxSide: Int) throws -> (Data, String) {
        let data = try Data(contentsOf: url)
        guard let (w, h) = pixelSize(url), max(w, h) > maxSide else { return (data, "image/png") }
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              let thumb = CGImageSourceCreateThumbnailAtIndex(src, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: maxSide,
                kCGImageSourceCreateThumbnailWithTransform: true,
              ] as CFDictionary) else { return (data, "image/png") }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { return (data, "image/png") }
        CGImageDestinationAddImage(dest, thumb, nil)
        CGImageDestinationFinalize(dest)
        return (out as Data, "image/png")
    }
}
