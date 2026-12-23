import AppKit
import CryptoKit
import Foundation

/// The files of a model, and where they come from. The folders are not named after an app: Pearlite can use the same copy.
struct ModelFiles: Sendable {
    struct Weights: Sendable { let name: String, bytes: Int64, sha256: String }
    let name: String
    /// The large ones, downloaded with one click
    let weights: [Weights]
    /// The folder in the app with the small files that belong to them
    let small: String
    let needs: [String]
    /// The same files in several places: Hugging Face, and ModelScope for where Hugging Face cannot be reached
    let places: [String]

    /// Formulas and text: PaddleOCR-VL-1.6, 5-bit
    static let main = ModelFiles(name: "PaddleOCR-VL-1.6-5bit",
        weights: [Weights(name: "model.safetensors", bytes: 799_888_709, sha256: "e19e04a560fca10ccdd47efcb7ff42732dc195f3889d21bd335fa1564e26e553")],
        small: "model", needs: ["config.json", "tokenizer.json"],
        places: ["https://huggingface.co/mlx-community/PaddleOCR-VL-1.6-5bit/resolve/d3fd9cb05f2ae735f556aa94d677da2248e44673",
                 "https://www.modelscope.cn/models/mlx-community/PaddleOCR-VL-1.6-5bit/resolve/master"])
    /// Handwritten formulas, only for those who want it: screen2tex-student-104m
    static let hand = ModelFiles(name: "screen2tex-student-104m",
        weights: [Weights(name: "encoder.int8.onnx", bytes: 117_564_211, sha256: "171d2c05206d54c70c47294932f1c15b8adfaa053d176f4f2701a43e1805dfe2"),
                  Weights(name: "decoder.int8.onnx", bytes: 52_338_947, sha256: "e78df474d9f632a7981112701a2eabd8ccc44a901f7dfd153bdfe049d5a55732")],
        small: "hand", needs: ["vocab.json"],
        places: ["https://huggingface.co/wei2hu0/screen2tex-student-104m/resolve/3319cbf24023f005d076999c6cc39e9e6ab71a3a"])

    var bytes: Int64 { weights.reduce(0) { $0 + $1.bytes } }
    var megabytes: String { ModelStore.megabytes(bytes) }
    private var isMain: Bool { small == "model" }
    func sources(_ w: Weights) -> [URL] {
        if let u = ProcessInfo.processInfo.environment[isMain ? "CATERPRET_MODEL_URL" : "CATERPRET_HAND_URL"] { return [URL(string: isMain ? u : u + "/" + w.name)].compactMap { $0 } }
        let all = places.compactMap { URL(string: "\($0)/\(w.name)") }
        return Locale.current.region?.identifier == "CN" ? all.reversed() : all
    }

    var folder: URL { isMain ? URL(fileURLWithPath: Settings.localModel) : URL(fileURLWithPath: Settings.handModel) }
    var staging: URL { folder.deletingLastPathComponent().appendingPathComponent(".\(name).download") }
    func part(_ w: Weights) -> URL { staging.appendingPathComponent(w.name + ".part") }
    static func size(_ u: URL) -> Int64 {
        ((try? FileManager.default.attributesOfItem(atPath: u.path))?[.size] as? NSNumber)?.int64Value ?? 0
    }
    var received: Int64 { weights.reduce(0) { $0 + min(Self.size(part($1)), $1.bytes) } }
    /// Complete on disk (the content was checked when it was downloaded)
    var isInstalled: Bool {
        weights.allSatisfy { Self.size(folder.appendingPathComponent($0.name)) == $0.bytes }
            && needs.allSatisfy { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).path) }
    }
}

/// Downloads a model. What runs it is inside the app; its weights are downloaded with one click. The download can be
/// paused, goes on where it stopped (also after quitting), and is only used when its SHA-256 is right.
@MainActor
final class ModelStore: ObservableObject {
    static let shared = ModelStore(.main), hand = ModelStore(.hand)
    nonisolated let files: ModelFiles
    /// Ticked at the first download: the one for handwriting comes right after it
    nonisolated static let handKey = "wantsHand"

    enum State: Equatable { case missing, paused, downloading, checking, installed, failed(String) }
    @Published private(set) var state = State.missing
    @Published private(set) var received: Int64 = 0
    /// Bytes per second over the last seconds; 0 until known
    @Published private(set) var speed = 0.0
    /// Downloaded since the app was opened: say so once
    @Published private(set) var justInstalled = false
    /// On its way, or stopped on the way
    var isBusy: Bool { state != .missing && state != .installed }
    var fraction: Double { min(1, Double(received) / Double(files.bytes)) }

    private var task: Task<Void, Never>?
    private init(_ f: ModelFiles) { files = f; refresh() }

    /// Look at the disk again (not while downloading)
    func refresh() {
        guard task == nil else { return }
        let done = files.isInstalled
        received = done ? files.bytes : files.received
        let now: State = done ? .installed : received > 0 ? .paused : .missing
        if case .failed = state, now != .installed { return }
        if state != now { state = now }
    }

    // MARK: what the buttons do

    func download() {
        guard task == nil, state != .installed else { return }
        state = .downloading
        speed = 0
        let awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated], reason: "Downloading the formula model")
        task = Task {
            do {
                try await fetch()
                state = .checking
                try await Self.install(files)
                Diag.log("\(files.name) installed")
                (state, justInstalled) = (.installed, true)
                if self === Self.shared, UserDefaults.standard.bool(forKey: Self.handKey) { Self.hand.refresh(); Self.hand.download() }
            } catch is CancellationError {
                received = files.received
                state = received > 0 ? .paused : .missing
            } catch {
                Diag.log("model download failed: \(error.localizedDescription)")
                received = files.received
                state = .failed(error.localizedDescription)
            }
            ProcessInfo.processInfo.endActivity(awake)
            task = nil
        }
    }

    func pause() { task?.cancel() }

    /// Throw away what has been downloaded so far
    func discard() {
        guard task == nil else { return }
        try? FileManager.default.removeItem(at: files.staging)
        state = .missing
        refresh()
    }

    func remove() {
        guard task == nil else { return }
        PaddleRecognizer.shared.stop()
        try? FileManager.default.trashItem(at: files.folder, resultingItemURL: nil)
        justInstalled = false
        refresh()
    }

    // MARK: download

    /// Until the files are complete. After an interruption: the other source, a short wait, and on from the same place.
    private func fetch() async throws {
        try FileManager.default.createDirectory(at: files.staging, withIntermediateDirectories: true)
        for w in files.weights { try await fetch(w) }
    }

    private func fetch(_ w: ModelFiles.Weights) async throws {
        let fm = FileManager.default, part = files.part(w), sources = files.sources(w), before = files.received - min(ModelFiles.size(part), w.bytes)
        if !fm.fileExists(atPath: part.path) { fm.createFile(atPath: part.path, contents: nil) }
        var failures = 0, source = 0
        while true {
            try Task.checkCancellation()
            let have = ModelFiles.size(part)
            received = before + have
            if have == w.bytes { return }
            if have > w.bytes { try fm.removeItem(at: part); fm.createFile(atPath: part.path, contents: nil); continue }
            let need = files.bytes - received + 200_000_000
            if let v = try? files.staging.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]),
               max(v.volumeAvailableCapacityForImportantUsage ?? 0, Int64(v.volumeAvailableCapacity ?? .max)) < need {
                throw SnipError.config(T("空間不夠，請先空出 \(Self.megabytes(need))。"))
            }
            var marks: [(Date, Int64)] = []                 // from the first data on: connecting can take a while
            do {
                for try await n in Transfer.run(sources[source % sources.count], to: part, from: have, total: w.bytes) {
                    received = before + n
                    marks.append((Date(), n))
                    while marks.count > 2, marks[1].0.timeIntervalSinceNow < -8 { marks.removeFirst() }
                    let dt = marks.last!.0.timeIntervalSince(marks[0].0)
                    if dt > 2 { speed = Double(n - marks[0].1) / dt }
                }
                try Task.checkCancellation()
            } catch {
                if Task.isCancelled || error is CancellationError { throw CancellationError() }
                if (error as? CocoaError)?.code == .fileWriteOutOfSpace { throw SnipError.config(T("空間不夠，請先空出 \(Self.megabytes(files.bytes - files.received))。")) }
                Diag.log("\(files.name) download interrupted at \(ModelFiles.size(part)): \(error.localizedDescription)")
                speed = 0
                failures = ModelFiles.size(part) - have > 1_000_000 ? 1 : failures + 1
                source += 1
                if failures > 4 { throw SnipError.config(T("連不到下載的伺服器。請檢查網路，再按「繼續」；已經下載的部分會留著。")) }
                try await Task.sleep(for: .seconds(failures))
            }
        }
    }

    /// Check the files, add the small files that come with the app, and put the folder in place in one move.
    nonisolated private static func install(_ files: ModelFiles) async throws {
        try await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default, staging = files.staging, folder = files.folder
            for w in files.weights where try hash(files.part(w)) != w.sha256 {
                try? fm.removeItem(at: staging)
                throw SnipError.config(T("下載的檔案有損壞，已經刪掉了。請再下載一次。"))
            }
            guard let small = Bundle.main.url(forResource: files.small, withExtension: nil) else { throw SnipError.config(T("App 裡少了必要的檔案，請重新下載安裝。")) }
            for f in try fm.contentsOfDirectory(at: small, includingPropertiesForKeys: nil) {
                let to = staging.appendingPathComponent(f.lastPathComponent)
                try? fm.removeItem(at: to)
                try fm.copyItem(at: f, to: to)
            }
            for w in files.weights { try fm.moveItem(at: files.part(w), to: staging.appendingPathComponent(w.name)) }
            if fm.fileExists(atPath: folder.path) { try fm.trashItem(at: folder, resultingItemURL: nil) }      // an incomplete one
            try fm.moveItem(at: staging, to: folder)
        }.value
    }

    nonisolated private static func hash(_ u: URL) throws -> String {
        let h = try FileHandle(forReadingFrom: u)
        defer { try? h.close() }
        var sha = SHA256()
        while let d = try autoreleasepool(invoking: { try h.read(upToCount: 8 << 20) }), !d.isEmpty { sha.update(data: d) }
        return sha.finalize().map { String(format: "%02x", $0) }.joined()
    }

    // MARK: words

    nonisolated static func megabytes(_ n: Int64) -> String { "\(Int((Double(n) / 1e6).rounded())) MB" }
    /// 「312 MB，共 800 MB · 約 2 分鐘」
    var progressText: String {
        let done = T("\(Self.megabytes(received))，共 \(files.megabytes)")
        guard state == .downloading, speed > 1000 else { return done }
        let left = Double(files.bytes - received) / speed
        return done + " · " + (left < 60 ? T("不到 1 分鐘") : T("約 \(Int((left / 60).rounded(.up))) 分鐘"))
    }
}

/// One request that appends to a file from a given place; reports the size of the file a few times a second.
private final class Transfer: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let file: FileHandle, from: Int64, total: Int64
    private let out: AsyncThrowingStream<Int64, Error>.Continuation
    private var size: Int64, told = Date.distantPast, stopped = false
    private let lock = NSRecursiveLock()

    /// After this nothing more is written, so the next request can go on with the file at once
    private func stop() { lock.withLock { stopped = true; try? file.close() } }

    static func run(_ url: URL, to part: URL, from: Int64, total: Int64) -> AsyncThrowingStream<Int64, Error> {
        AsyncThrowingStream(bufferingPolicy: .bufferingNewest(1)) { c in
            do {
                let h = try FileHandle(forWritingTo: part)
                try h.seekToEnd()
                let t = Transfer(h, from, total, c), config = URLSessionConfiguration.ephemeral
                config.timeoutIntervalForRequest = 20                   // without any data
                config.timeoutIntervalForResource = 7 * 24 * 3600
                config.urlCache = nil
                let queue = OperationQueue()
                queue.maxConcurrentOperationCount = 1
                let session = URLSession(configuration: config, delegate: t, delegateQueue: queue)
                var r = URLRequest(url: url)
                r.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
                r.setValue("Caterpret", forHTTPHeaderField: "User-Agent")
                if from > 0 { r.setValue("bytes=\(from)-", forHTTPHeaderField: "Range") }
                session.dataTask(with: r).resume()
                session.finishTasksAndInvalidate()
                c.onTermination = { _ in t.stop(); session.invalidateAndCancel() }
            } catch { c.finish(throwing: error) }
        }
    }

    private init(_ h: FileHandle, _ from: Int64, _ total: Int64, _ c: AsyncThrowingStream<Int64, Error>.Continuation) {
        (file, self.from, self.total, out, size) = (h, from, total, c, from)
    }

    func urlSession(_ s: URLSession, dataTask: URLSessionDataTask, didReceive r: URLResponse, completionHandler done: @escaping (URLSession.ResponseDisposition) -> Void) {
        let http = r as? HTTPURLResponse, code = http?.statusCode ?? 0
        lock.lock()
        defer { lock.unlock() }
        guard !stopped else { return done(.cancel) }
        do {
            switch code {
            case 206:       // "bytes 1000-1999/2000": the place and the size must be the ones asked for
                let range = (http?.value(forHTTPHeaderField: "Content-Range") ?? "").split(whereSeparator: { " -/".contains($0) })
                guard range.count == 4, Int64(range[1]) == from, Int64(range[3]) == total else { throw URLError(.badServerResponse) }
            case 200:       // the server starts from the beginning
                guard r.expectedContentLength == total else { throw URLError(.badServerResponse) }
                try file.truncate(atOffset: 0)
                size = 0
            default: throw URLError(.badServerResponse, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code)"])
            }
            done(.allow)
        } catch { out.finish(throwing: error); done(.cancel) }
    }

    func urlSession(_ s: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.lock()
        defer { lock.unlock() }
        guard !stopped else { return }
        do { try file.write(contentsOf: data) } catch { out.finish(throwing: error); return }
        size += Int64(data.count)
        if told.timeIntervalSinceNow < -0.25 { told = Date(); out.yield(size) }
    }

    func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if error == nil { out.yield(size) }
        out.finish(throwing: error)
    }
}
