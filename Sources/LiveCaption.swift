import AppKit
import AVFoundation
import Combine
import CoreMedia
import ScreenCaptureKit
import Speech
import Translation

// 聽聲翻譯: system audio (ScreenCaptureKit, the Screen Recording permission Caterpret already has) or the microphone
// → Apple's on-device SpeechAnalyzer → Apple's on-device Translation. No model ships with Caterpret: the speech
// and translation assets belong to the system, so the app stays a few hundred KB.

// MARK: preferences (plain UserDefaults, usable on any macOS so the home window can show them)

enum AudioSourceKind: String, CaseIterable, Identifiable {
    case system, microphone
    var id: String { rawValue }
    var title: String { self == .system ? T("系統聲音") : T("麥克風") }
    var symbol: String { self == .system ? "speaker.wave.2.fill" : "mic.fill" }
}

struct SpeechLanguage: Identifiable, Hashable {
    let id: String            // speech locale (BCP 47)
    let translationID: String // what the Translation framework calls the transcript's language
    var name: UIText? = nil   // only where the plain language name is not enough

    var title: String { name.map { T($0) } ?? L10n.languageName(translationID) }

    static let all: [SpeechLanguage] = [
        SpeechLanguage(id: "en-US", translationID: "en"),
        SpeechLanguage(id: "ja-JP", translationID: "ja"),
        SpeechLanguage(id: "ko-KR", translationID: "ko"),
        SpeechLanguage(id: "zh-TW", translationID: "zh-Hant", name: UIText("中文（台灣）")),
        SpeechLanguage(id: "zh-CN", translationID: "zh-Hans", name: UIText("中文（中國大陸）")),
        SpeechLanguage(id: "yue-CN", translationID: "zh-Hant", name: UIText("粵語")),
        SpeechLanguage(id: "fr-FR", translationID: "fr"),
        SpeechLanguage(id: "de-DE", translationID: "de"),
        SpeechLanguage(id: "es-ES", translationID: "es"),
    ]
    static func byID(_ id: String) -> SpeechLanguage { all.first { $0.id == id } ?? all[0] }
}

struct TargetLanguage: Identifiable, Hashable {
    let id: String
    var title: String { L10n.languageName(id) }
}

final class CaptionPrefs: ObservableObject {
    static let shared = CaptionPrefs()
    private let d = UserDefaults.standard

    @Published var languageID: String { didSet { d.set(languageID, forKey: "live.language") } }
    @Published var targetID: String { didSet { d.set(targetID, forKey: "live.target") } }
    @Published var source: AudioSourceKind { didSet { d.set(source.rawValue, forKey: "live.source") } }
    @Published var fontSize: Double { didSet { d.set(fontSize, forKey: "live.fontSize") } }
    @Published var opacity: Double { didSet { d.set(opacity, forKey: "live.opacity") } }
    @Published var showOriginal: Bool { didSet { d.set(showOriginal, forKey: "live.showOriginal") } }
    @Published var visibleLines: Int { didSet { d.set(visibleLines, forKey: "live.lines") } }
    @Published var locked: Bool { didSet { d.set(locked, forKey: "live.locked") } }
    /// Docked at the left or right edge as a tall column.
    @Published var vertical: Bool { didSet { d.set(vertical, forKey: "live.vertical") } }
    /// The bar sits in the lower half of the screen: its toolbar goes along the bottom edge (not saved, follows the window).
    @Published var toolbarBelow = false
    var horizontalSize: NSSize {
        get { NSSizeFromString(d.string(forKey: "live.hSize") ?? "{820, 168}") }
        set { d.set(NSStringFromSize(newValue), forKey: "live.hSize") }
    }
    var verticalSize: NSSize {
        get { NSSizeFromString(d.string(forKey: "live.column") ?? "{126, 560}") }
        set { d.set(NSStringFromSize(newValue), forKey: "live.column") }
    }

    private init() {
        languageID = d.string(forKey: "live.language") ?? "en-US"
        targetID = d.string(forKey: "live.target") ?? Self.home
        source = AudioSourceKind(rawValue: d.string(forKey: "live.source") ?? "") ?? .system
        fontSize = d.object(forKey: "live.fontSize") as? Double ?? 24
        opacity = d.object(forKey: "live.opacity") as? Double ?? 0.62
        showOriginal = d.object(forKey: "live.showOriginal") as? Bool ?? true
        visibleLines = d.object(forKey: "live.lines") as? Int ?? 2
        locked = d.object(forKey: "live.locked") as? Bool ?? false
        vertical = d.object(forKey: "live.vertical") as? Bool ?? false
    }

    var language: SpeechLanguage { SpeechLanguage.byID(languageID) }
    var target: TargetLanguage { TargetLanguage(id: targetID) }
    private static var home: String { L10n.lang == "zh-Hans" ? "zh-Hans" : "zh-Hant" }
    /// Chinese speech defaults to English subtitles, everything else to the Chinese of the interface.
    func pickLanguage(_ id: String) {
        let old = language
        languageID = id
        if language.translationID.hasPrefix("zh"), targetID.hasPrefix("zh") { targetID = "en" }
        else if old.translationID.hasPrefix("zh"), !language.translationID.hasPrefix("zh"), targetID == "en" { targetID = Self.home }
    }
    var translates: Bool { language.translationID != targetID }
    /// What the captions are in can be set vertically, so a column may be narrow
    var tategaki: Bool { let l = translates ? targetID : language.translationID; return l.hasPrefix("zh") || l.hasPrefix("ja") }
}

// MARK: engine

enum LiveError: LocalizedError {
    case speechUnsupported(String), translationMissing(String, String), translationUnsupported(String, String)
    case noDisplay, micDenied, noFormat

    var errorDescription: String? {
        switch self {
        case .speechUnsupported(let l): return T("macOS 還聽不懂\(l)。")
        case .translationMissing(let a, let b): return T("還沒下載「\(a)」和「\(b)」的翻譯語言包。到「系統設定 → 一般 → 語言與地區 → 翻譯語言」下載後再試。")
        case .translationUnsupported(let a, let b): return T("macOS 還不能把\(a)翻成\(b)。")
        case .noDisplay: return T("收不到這台 Mac 的聲音，請再試一次。")
        case .micDenied: return T("Caterpret 沒有麥克風權限。到「系統設定 → 隱私權與安全性 → 麥克風」打開 Caterpret。")
        case .noFormat: return T("語音辨識沒有打開成功，請再試一次。")
        }
    }
    var settingsURL: URL? {
        switch self {
        case .translationMissing: return Translator.languageSettingsURL
        case .micDenied: return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
        default: return nil
        }
    }
}

struct CaptionLine: Identifiable, Equatable {
    let id = UUID()
    let time: Date
    var source: String
    var translation: String?
}

@available(macOS 26.0, *)
@MainActor
final class LiveCaptionEngine: ObservableObject {
    static let shared = LiveCaptionEngine()

    enum Phase: Equatable {
        case idle, preparing(String), listening, failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var lines: [CaptionLine] = []
    @Published private(set) var partialSource = ""
    @Published private(set) var partialTranslation = ""
    @Published private(set) var level: Float = 0
    /// docs/tools only: keep the toolbar visible without a pointer.
    @Published var debugChrome = false
    @Published var debugLook = false
    private(set) var lastError: LiveError?

    let prefs = CaptionPrefs.shared
    var isActive: Bool { if case .idle = phase { return false }; if case .failed = phase { return false }; return true }

    private var session = 0
    private var analyzer: SpeechAnalyzer?
    private var input: AsyncStream<AnalyzerInput>.Continuation?
    private var resultsTask: Task<Void, Never>?
    private var partialTask: Task<Void, Never>?
    private var capture: AudioCapture?
    private var translator: CaptionTranslator?

    func toggle() { isActive ? stop() : start() }

    func start() {
        guard !isActive else { return }
        session += 1
        let id = session
        lastError = nil
        phase = .preparing(T("準備中…"))
        Task { await run(id) }
    }

    /// Stops listening; what was said stays in the transcript. The analyzer finalizes the last phrase first.
    func stop() {
        session += 1
        let (a, i, r, c) = (analyzer, input, resultsTask, capture)
        analyzer = nil; input = nil; resultsTask = nil; capture = nil
        partialTask?.cancel()
        c?.stop()
        i?.finish()
        level = 0
        if !partialSource.isEmpty { commit(partialSource) }
        partialSource = ""; partialTranslation = ""
        phase = .idle
        Task {
            await a?.cancelAndFinishNow()
            r?.cancel()
        }
        Diag.log("live captions stopped, \(lines.count) lines")
    }

    /// Settings changed while running: start over with the new language/source.
    func restartIfActive() {
        guard isActive else { return }
        stop()
        start()
    }

    /// docs/tools only: sample content so the subtitle bar can be photographed.
    func debugFill() {
        let now = Date()
        lines = [
            CaptionLine(time: now.addingTimeInterval(-9), source: "Good morning everyone, thanks for joining the call.", translation: "大家早安，謝謝各位參加這次會議。"),
            CaptionLine(time: now.addingTimeInterval(-4), source: "Today we will talk about the heat treatment of aluminum alloys.", translation: "今天我們要討論鋁合金的熱處理。"),
        ]
        partialSource = "Aging at a high temperature makes the material stronger"
        partialTranslation = "在高溫下時效處理會讓材料更堅固"
        level = 0.55
        phase = .listening
    }

    func clear() { lines.removeAll(); partialSource = ""; partialTranslation = "" }

    private func fail(_ e: Error, _ id: Int) {
        guard id == session else { return }
        Diag.log("live captions failed: \(e.localizedDescription)")
        lastError = e as? LiveError
        stop()
        phase = .failed(e.localizedDescription)
    }

    private func run(_ id: Int) async {
        let lang = prefs.language, target = prefs.target, src = prefs.source
        Diag.log("live captions start \(lang.id)→\(prefs.translates ? target.id : "-") via \(src.rawValue)")
        do {
            // 1. Speech model for this language (the system downloads it once, then it is shared by every app).
            guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: lang.id)) else {
                throw LiveError.speechUnsupported(lang.title)
            }
            let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [],
                                                reportingOptions: [.volatileResults, .fastResults], attributeOptions: [])
            if let req = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                phase = .preparing(T("正在下載\(lang.title)的語音包…"))
                let watch = Task { @MainActor in
                    while !Task.isCancelled, id == session {
                        let f = req.progress.fractionCompleted
                        phase = .preparing(T("正在下載\(lang.title)的語音包 \(String(format: "%.0f", f * 100))%"))
                        try? await Task.sleep(nanoseconds: 300_000_000)
                    }
                }
                defer { watch.cancel() }
                try await req.downloadAndInstall()
                Diag.log("speech assets installed for \(lang.id)")
            }
            guard id == session else { return }

            // 2. Translation pair (installed language packs only; downloading them is up to System Settings).
            if prefs.translates {
                let from = Locale.Language(identifier: lang.translationID), to = Locale.Language(identifier: target.id)
                switch await LanguageAvailability().status(from: from, to: to) {
                case .installed: translator = CaptionTranslator(from: from, to: to)
                case .supported: throw LiveError.translationMissing(lang.title, target.title)
                default: throw LiveError.translationUnsupported(lang.title, target.title)
                }
            } else {
                translator = nil
            }

            // 3. Analyzer fed by an async stream of converted buffers.
            guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else { throw LiveError.noFormat }
            let analyzer = SpeechAnalyzer(modules: [transcriber], options: .init(priority: .userInitiated, modelRetention: .lingering))
            let (stream, cont) = AsyncStream<AnalyzerInput>.makeStream(bufferingPolicy: .bufferingNewest(400))
            try await analyzer.prepareToAnalyze(in: format)
            try await analyzer.start(inputSequence: stream)
            guard id == session else { cont.finish(); await analyzer.cancelAndFinishNow(); return }
            self.analyzer = analyzer
            self.input = cont

            resultsTask = Task { @MainActor [weak self] in
                do {
                    for try await r in transcriber.results {
                        guard let self, id == self.session else { break }
                        self.handle(String(r.text.characters), final: r.isFinal)
                    }
                } catch {
                    self?.fail(error, id)
                }
            }

            // 4. Audio.
            let converter = BufferConverter(to: format)
            let onBuffer: @Sendable (AVAudioPCMBuffer) -> Void = { [weak self] buf in
                let rms = buf.rms
                if let out = converter.convert(buf) { cont.yield(AnalyzerInput(buffer: out)) }
                Task { @MainActor in
                    guard let self, id == self.session else { return }
                    self.level = self.level * 0.6 + min(1, rms * 6) * 0.4
                }
            }
            let cap: AudioCapture = src == .system ? SystemAudioCapture() : MicrophoneCapture()
            cap.onError = { [weak self] e in Task { @MainActor in self?.fail(e, id) } }
            try await cap.start(onBuffer)
            guard id == session else { cap.stop(); return }
            capture = cap
            phase = .listening
        } catch {
            fail(error, id)
        }
    }

    private func handle(_ raw: String, final: Bool) {
        // The recognizer puts a space before full-width punctuation (「大家好 ，」).
        let text = raw.replacingOccurrences(of: #"\s+([，。！？、；：」』）])"#, with: "$1", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if final {
            partialTask?.cancel()
            partialSource = ""
            partialTranslation = ""
            if !text.isEmpty { commit(text) }
        } else {
            partialSource = text
            schedulePartialTranslation(text)
        }
    }

    private func commit(_ text: String) {
        let line = CaptionLine(time: Date(), source: text, translation: nil)
        lines.append(line)
        if lines.count > 3000 { lines.removeFirst(lines.count - 3000) }
        guard let translator else { return }
        let lineID = line.id
        Task { @MainActor in
            let t = await translator.translate(text)
            if let i = lines.firstIndex(where: { $0.id == lineID }) { lines[i].translation = t ?? T("（翻譯失敗）") }
        }
    }

    /// The phrase still being spoken is translated too, at most every ~0.35 s, so subtitles keep up.
    private func schedulePartialTranslation(_ text: String) {
        guard let translator, !text.isEmpty else { return }
        partialTask?.cancel()
        partialTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            let t = await translator.translate(text)
            guard !Task.isCancelled, let t, !partialSource.isEmpty else { return }
            partialTranslation = t
        }
    }

    // MARK: transcript export

    /// Plain text of the transcript in the chosen view: both languages (time, original, indented translation),
    /// or only one of them, one phrase per line.
    func transcriptText(_ mode: TranscriptMode = .both) -> String {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
        switch mode {
        case .source:
            return lines.map(\.source).joined(separator: "\n")
        case .translation:
            return lines.map { $0.translation ?? $0.source }.joined(separator: "\n")
        default:
            return lines.map { l in
                [f.string(from: l.time) + "  " + l.source, l.translation.map { "          " + $0 }].compactMap { $0 }.joined(separator: "\n")
            }.joined(separator: "\n\n")
        }
    }
}

/// One TranslationSession per language pair, used for one request at a time.
@available(macOS 26.0, *)
@MainActor
final class CaptionTranslator {
    private let session: TranslationSession
    private var tail: Task<String?, Never>?

    init(from: Locale.Language, to: Locale.Language) {
        session = TranslationSession(installedSource: from, target: to)
    }

    func translate(_ text: String) async -> String? {
        let previous = tail
        let session = self.session
        let t = Task<String?, Never> { @MainActor in
            _ = await previous?.value
            return try? await session.translate(text).targetText
        }
        tail = t
        return await t.value
    }
}

// MARK: audio capture

protocol AudioCapture: AnyObject {
    var onError: ((Error) -> Void)? { get set }
    func start(_ onBuffer: @escaping @Sendable (AVAudioPCMBuffer) -> Void) async throws
    func stop()
}

/// What the Mac is playing (video calls, YouTube, …), without the app's own sounds. Uses ScreenCaptureKit, so it
/// runs on the Screen Recording permission; the 2×2 px, 1 fps video stream is ignored.
final class SystemAudioCapture: NSObject, AudioCapture, SCStreamOutput, SCStreamDelegate {
    var onError: ((Error) -> Void)?
    private var stream: SCStream?
    private var onBuffer: (@Sendable (AVAudioPCMBuffer) -> Void)?
    private let queue = DispatchQueue(label: "caterpret.system-audio")

    func start(_ onBuffer: @escaping @Sendable (AVAudioPCMBuffer) -> Void) async throws {
        self.onBuffer = onBuffer
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first else { throw LiveError.noDisplay }
        let cfg = SCStreamConfiguration()
        cfg.capturesAudio = true
        cfg.excludesCurrentProcessAudio = true
        cfg.sampleRate = 48_000
        cfg.channelCount = 1
        cfg.width = 2
        cfg.height = 2
        cfg.minimumFrameInterval = CMTime(value: 1, timescale: 1)
        cfg.showsCursor = false
        let s = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: cfg, delegate: self)
        try s.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
        try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)   // otherwise SCK logs every dropped frame
        try await s.startCapture()
        stream = s
    }

    func stop() {
        let s = stream
        stream = nil
        onBuffer = nil
        s?.stopCapture { _ in }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sb: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, sb.isValid, let pcm = sb.pcmBuffer() else { return }
        onBuffer?(pcm)
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        guard self.stream != nil else { return }
        onError?(error)
    }
}

final class MicrophoneCapture: AudioCapture {
    var onError: ((Error) -> Void)?
    private let engine = AVAudioEngine()
    private var running = false

    func start(_ onBuffer: @escaping @Sendable (AVAudioPCMBuffer) -> Void) async throws {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .audio) else { throw LiveError.micDenied }
        default: throw LiveError.micDenied
        }
        let node = engine.inputNode
        let fmt = node.outputFormat(forBus: 0)
        node.installTap(onBus: 0, bufferSize: 4096, format: fmt) { buf, _ in onBuffer(buf) }
        engine.prepare()
        try engine.start()
        running = true
    }

    func stop() {
        guard running else { return }
        running = false
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }
}

/// Resamples whatever the source delivers to the analyzer's format.
final class BufferConverter: @unchecked Sendable {
    private let target: AVAudioFormat
    private var converter: AVAudioConverter?
    private let lock = NSLock()

    init(to target: AVAudioFormat) { self.target = target }

    func convert(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        lock.lock(); defer { lock.unlock() }
        if buffer.format == target { return buffer }
        if converter == nil || converter!.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: target)
            converter?.primeMethod = .none
        }
        guard let converter else { return nil }
        let cap = AVAudioFrameCount(Double(buffer.frameLength) * target.sampleRate / buffer.format.sampleRate) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: cap) else { return nil }
        var fed = false
        var err: NSError?
        let status = converter.convert(to: out, error: &err) { _, s in
            if fed { s.pointee = .noDataNow; return nil }
            fed = true
            s.pointee = .haveData
            return buffer
        }
        return status == .error || out.frameLength == 0 ? nil : out
    }
}

extension AVAudioPCMBuffer {
    var rms: Float {
        guard let ch = floatChannelData, frameLength > 0 else { return 0 }
        let n = Int(frameLength)
        var sum: Float = 0
        for i in 0..<n { sum += ch[0][i] * ch[0][i] }
        return (sum / Float(n)).squareRoot()
    }
}

extension CMSampleBuffer {
    func pcmBuffer() -> AVAudioPCMBuffer? {
        guard let fd = formatDescription, let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(fd) else { return nil }
        var desc = asbd.pointee
        guard let fmt = AVAudioFormat(streamDescription: &desc) else { return nil }
        let frames = AVAudioFrameCount(numSamples)
        guard frames > 0, let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: frames) else { return nil }
        buf.frameLength = frames
        let st = CMSampleBufferCopyPCMDataIntoAudioBufferList(self, at: 0, frameCount: Int32(frames), into: buf.mutableAudioBufferList)
        return st == noErr ? buf : nil
    }
}
