import AppKit
import CryptoKit
import Foundation

/// The formula model (PaddleOCR-VL-1.6, 5-bit). What runs it is inside the app; its weights, one file of 800 MB, are
/// downloaded with one click. The download can be paused, goes on where it stopped (also after quitting), and is only
/// used when its SHA-256 is right. The folder is not named after an app: Pearlite can use the same copy.
@MainActor
final class ModelStore: ObservableObject {
    static let shared = ModelStore()

    nonisolated static let name = "PaddleOCR-VL-1.6-5bit", weights = "model.safetensors"
    nonisolated static let bytes: Int64 = 799_888_709
    nonisolated static let sha256 = "e19e04a560fca10ccdd47efcb7ff42732dc195f3889d21bd335fa1564e26e553"
    /// The same file in two places: Hugging Face, and ModelScope for where Hugging Face cannot be reached.
    nonisolated static let sources: [URL] = {
        if let u = ProcessInfo.processInfo.environment["CATERPRET_MODEL_URL"].flatMap(URL.init) { return [u] }
        let all = ["https://huggingface.co/mlx-community/\(name)/resolve/d3fd9cb05f2ae735f556aa94d677da2248e44673/\(weights)",
                   "https://www.modelscope.cn/models/mlx-community/\(name)/resolve/master/\(weights)"].compactMap(URL.init)
        return Locale.current.region?.identifier == "CN" ? all.reversed() : all
    }()

    enum State: Equatable { case missing, paused, downloading, checking, installed, failed(String) }
    @Published private(set) var state = State.missing
    @Published private(set) var received: Int64 = 0
    /// Bytes per second over the last seconds; 0 until known
    @Published private(set) var speed = 0.0
    /// Downloaded since the app was opened: say so once
    @Published private(set) var justInstalled = false
    var fraction: Double { min(1, Double(received) / Double(Self.bytes)) }

    nonisolated static var folder: URL { URL(fileURLWithPath: Settings.localModel) }
    nonisolated private static var staging: URL { folder.deletingLastPathComponent().appendingPathComponent(".\(name).download") }
    nonisolated private static var part: URL { staging.appendingPathComponent(weights + ".part") }
    nonisolated private static func size(_ u: URL) -> Int64 {
        ((try? FileManager.default.attributesOfItem(atPath: u.path))?[.size] as? NSNumber)?.int64Value ?? 0
    }
    /// Complete on disk (the content was checked when it was downloaded)
    nonisolated static var isInstalled: Bool {
        size(folder.appendingPathComponent(weights)) == bytes
            && ["config.json", "tokenizer.json"].allSatisfy { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).path) }
    }

    private var task: Task<Void, Never>?
    private init() { refresh() }

    /// Look at the disk again (not while downloading)
    func refresh() {
        guard task == nil else { return }
        let done = Self.isInstalled
        received = done ? Self.bytes : min(Self.size(Self.part), Self.bytes)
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
                try await Self.install()
                Diag.log("model installed")
                (state, justInstalled) = (.installed, true)
            } catch is CancellationError {
                received = Self.size(Self.part)
                state = received > 0 ? .paused : .missing
            } catch {
                Diag.log("model download failed: \(error.localizedDescription)")
                received = Self.size(Self.part)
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
        try? FileManager.default.removeItem(at: Self.staging)
        state = .missing
        refresh()
    }

    func remove() {
        guard task == nil else { return }
        PaddleRecognizer.shared.stop()
        try? FileManager.default.trashItem(at: Self.folder, resultingItemURL: nil)
        justInstalled = false
        refresh()
    }

    // MARK: download

    /// Until the file is complete. After an interruption: the other source, a short wait, and on from the same place.
    private func fetch() async throws {
        let fm = FileManager.default
        try fm.createDirectory(at: Self.staging, withIntermediateDirectories: true)
        if !fm.fileExists(atPath: Self.part.path) { fm.createFile(atPath: Self.part.path, contents: nil) }
        var failures = 0, source = 0
        while true {
            try Task.checkCancellation()
            let have = Self.size(Self.part)
            received = have
            if have == Self.bytes { return }
            if have > Self.bytes { try fm.removeItem(at: Self.part); fm.createFile(atPath: Self.part.path, contents: nil); continue }
            let need = Self.bytes - have + 200_000_000
            if let v = try? Self.staging.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]),
               max(v.volumeAvailableCapacityForImportantUsage ?? 0, Int64(v.volumeAvailableCapacity ?? .max)) < need {
                throw SnipError.config(T("空間不夠，請先空出 \(Self.megabytes(need))。"))
            }
            var marks: [(Date, Int64)] = []                 // from the first data on: connecting can take a while
            do {
                for try await n in Transfer.run(Self.sources[source % Self.sources.count], to: Self.part, from: have, total: Self.bytes) {
                    received = n
                    marks.append((Date(), n))
                    while marks.count > 2, marks[1].0.timeIntervalSinceNow < -8 { marks.removeFirst() }
                    let dt = marks.last!.0.timeIntervalSince(marks[0].0)
                    if dt > 2 { speed = Double(n - marks[0].1) / dt }
                }
                try Task.checkCancellation()
            } catch {
                if Task.isCancelled || error is CancellationError { throw CancellationError() }
                if (error as? CocoaError)?.code == .fileWriteOutOfSpace { throw SnipError.config(T("空間不夠，請先空出 \(Self.megabytes(Self.bytes - Self.size(Self.part)))。")) }
                Diag.log("model download interrupted at \(Self.size(Self.part)): \(error.localizedDescription)")
                speed = 0
                failures = Self.size(Self.part) - have > 1_000_000 ? 1 : failures + 1
                source += 1
                if failures > 4 { throw SnipError.config(T("連不到下載的伺服器。請檢查網路，再按「繼續」；已經下載的部分會留著。")) }
                try await Task.sleep(for: .seconds(failures))
            }
        }
    }

    /// Check the file, add the small files that come with the app, and put the folder in place in one move.
    nonisolated private static func install() async throws {
        try await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            guard try hash(part) == sha256 else {
                try? fm.removeItem(at: staging)
                throw SnipError.config(T("下載的檔案有損壞，已經刪掉了。請再下載一次。"))
            }
            guard let small = Bundle.main.url(forResource: "model", withExtension: nil) else { throw SnipError.config(T("App 裡少了必要的檔案，請重新下載安裝。")) }
            for f in try fm.contentsOfDirectory(at: small, includingPropertiesForKeys: nil) {
                let to = staging.appendingPathComponent(f.lastPathComponent)
                try? fm.removeItem(at: to)
                try fm.copyItem(at: f, to: to)
            }
            try fm.moveItem(at: part, to: staging.appendingPathComponent(weights))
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
        let done = T("\(Self.megabytes(received))，共 \(Self.megabytes(Self.bytes))")
        guard state == .downloading, speed > 1000 else { return done }
        let left = Double(Self.bytes - received) / speed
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
