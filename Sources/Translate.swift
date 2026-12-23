import AppKit
import NaturalLanguage
import Translation
import Vision

/// Screenshot translation: read the text in a capture, then translate it with Apple's on-device Translation
/// framework. Languages are picked by the text itself (自動) or by hand. Nothing leaves the Mac; the language packs
/// belong to the system (System Settings → General → Language & Region → Translation Languages).
struct TranslationOutput {
    let source: String
    let text: String
    let from: String
    let to: String
    let seconds: Double
}

enum TranslateError: LocalizedError {
    case noText(String)
    case sameLanguage(String)
    case notInstalled(String, String)
    case unsupported(String, String)

    var errorDescription: String? {
        switch self {
        case .noText(let m): return m
        case .sameLanguage(let a): return T("原文已經是\(L10n.languageName(a))，換一個要翻成的語言。")
        case .notInstalled(let a, let b):
            return T("還沒下載「\(L10n.languageName(a))」和「\(L10n.languageName(b))」的翻譯語言包。到「系統設定 → 一般 → 語言與地區 → 翻譯語言」下載後再試。")
        case .unsupported(let a, let b): return T("macOS 還不能把\(L10n.languageName(a))翻成\(L10n.languageName(b))。")
        }
    }
}

/// 截圖翻譯平常用的語言：自動，或自己選（主視窗的截圖翻譯頁）。翻譯視窗裡換的語言只管那一次，不記在這裡
final class TranslatePrefs: ObservableObject {
    static let shared = TranslatePrefs()
    @Published var from: String { didSet { UserDefaults.standard.set(from, forKey: "translate.from") } }
    @Published var to: String { didSet { UserDefaults.standard.set(to, forKey: "translate.to") } }
    private init() {
        from = UserDefaults.standard.string(forKey: "translate.from") ?? Translator.auto
        to = UserDefaults.standard.string(forKey: "translate.to") ?? Translator.auto
    }
}

/// 系統翻譯支援的語言，分成語言包已經下載的和還沒下載的
@MainActor
final class TranslationLanguages: ObservableObject {
    static let shared = TranslationLanguages()
    @Published private(set) var installed = ["zh-Hant", "zh-Hans", "en"]
    @Published private(set) var others = ["ja", "ko", "fr", "de", "es"]
    private static let first = ["zh-Hant", "zh-Hans", "en", "ja", "ko", "fr", "de", "es"]     // 常用的排前面

    func refresh() async {
        let a = LanguageAvailability()
        var ids: [String] = []
        for l in await a.supportedLanguages {
            guard let code = l.languageCode?.identifier else { continue }
            let id = code == "zh" ? (l.maximalIdentifier.contains("Hant") ? "zh-Hant" : "zh-Hans") : code      // en-GB、ar-AE 併成一個
            if !ids.contains(id) { ids.append(id) }
        }
        guard !ids.isEmpty else { return }
        ids.sort { x, y in
            let (i, j) = (Self.first.firstIndex(of: x) ?? 99, Self.first.firstIndex(of: y) ?? 99)
            return i == j ? L10n.languageName(x) < L10n.languageName(y) : i < j
        }
        var have: [String] = []
        for id in ids where id != "en" {
            if await a.status(from: .init(identifier: "en"), to: .init(identifier: id)) == .installed { have.append(id) }
        }
        if !have.isEmpty, ids.contains("en") { have.insert("en", at: min(have.filter { $0.hasPrefix("zh") }.count, have.count)) }
        if installed != have { installed = have }
        let rest = ids.filter { !have.contains($0) }
        if others != rest { others = rest }
    }
}

/// 截圖翻譯用什麼讀文字：就是選好的那個模型。它還沒準備好的話，先用 macOS 內建的，不用等下載；翻譯本身一律在這台 Mac 上做
enum TextReader: Hashable {
    case model(Engine), vision
    static var all: [TextReader] { Engine.allCases.map(Self.model) + [.vision] }
    static var current: TextReader { ProcessInfo.processInfo.environment["CATERPRET_READER"] == "vision" || !Settings.engine.ready ? .vision : .model(Settings.engine) }
    var modelName: String { if case .model(let e) = self { e.modelName } else { T("macOS 內建辨識") } }
    func read(_ png: URL, language: String) async throws -> String {
        guard case .model(let engine) = self else { return try TextOCR.vision(png, language: language) }
        return try await engine.recognizer.recognizeText(png: png)
    }
}

enum TextOCR {
    static func read(_ png: URL, language: String = Translator.auto, with reader: TextReader = .current) async throws -> (text: String, engine: String) {
        return (try await reader.read(png, language: language), reader.modelName)
    }

    static func vision(_ png: URL, language: String = Translator.auto) throws -> String {
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = .accurate
        req.recognitionLanguages = ["zh-Hant", "zh-Hans", "en-US"]
        if language != Translator.auto {
            let known = (try? req.supportedRecognitionLanguages()) ?? []
            if let l = known.first(where: { $0.hasPrefix(language) }) { req.recognitionLanguages = l.hasPrefix("en") ? [l] : [l, "en-US"] }
        }
        try VNImageRequestHandler(url: png).perform([req])
        // Vision returns visual lines; rejoin them into one paragraph so the translation is not chopped up.
        let lines = (req.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        let cjk = lines.joined().unicodeScalars.filter { (0x3040...0x30FF).contains($0.value) || (0x3400...0x9FFF).contains($0.value) }.count
        return lines.joined(separator: cjk > lines.joined().count / 3 ? "" : " ")
    }
}

enum Translator {
    static let auto = "auto"
    static let languageSettingsURL = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension")!

    static func hasKana(_ s: String) -> Bool { s.unicodeScalars.contains { (0x3041...0x30FA).contains($0.value) } }

    /// The language of a text. Chinese, Japanese, Korean and other scripts are told apart by their characters.
    /// Latin letters count as English unless the recognizer is sure about a longer text: left alone it calls short
    /// English snippets Romanian or Dutch.
    static func detect(_ text: String) -> String {
        let scalars = text.unicodeScalars
        let letters = scalars.filter { CharacterSet.letters.contains($0) }
        guard !letters.isEmpty else { return "en" }
        func share(_ r: ClosedRange<UInt32>) -> Double { Double(letters.filter { r.contains($0.value) }.count) / Double(letters.count) }
        if share(0x3041...0x30FF) > 0.1 { return "ja" }
        if share(0xAC00...0xD7A3) > 0.3 { return "ko" }
        let r = NLLanguageRecognizer()
        if share(0x3400...0x9FFF) > 0.3 {
            r.languageConstraints = [.simplifiedChinese, .traditionalChinese]
            r.processString(text)
            return r.dominantLanguage == .simplifiedChinese ? "zh-Hans" : "zh-Hant"
        }
        r.processString(text)
        guard let (best, p) = r.languageHypotheses(withMaximum: 1).first else { return "en" }
        let latin = share(0x41...0x24F) > 0.5
        if latin && (letters.count < 25 || p < 0.95) { return "en" }
        return best.rawValue
    }

    /// What 自動 translates into: Chinese → English, everything else → the Chinese of the interface. With the
    /// interface in English: anything foreign → English, English → 繁體中文.
    static func autoTarget(from: String) -> String {
        if L10n.lang == "en" { return from == "en" ? "zh-Hant" : "en" }
        return from.hasPrefix("zh") ? "en" : L10n.lang
    }

    static func translate(_ raw: String, from: String = auto, to: String = auto) async throws -> TranslationOutput {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranslateError.noText(T("沒有可以翻譯的文字。")) }
        let src = from == auto ? detect(text) : from
        let dst = to == auto ? autoTarget(from: src) : to
        guard src != dst else { throw TranslateError.sameLanguage(src) }
        let start = Date()
        let result: String
        if src.hasPrefix("zh"), dst.hasPrefix("zh") {
            // 繁簡互轉：系統翻譯不做，用轉字
            result = text.applyingTransform(StringTransform(dst == "zh-Hans" ? "Hant-Hans" : "Hans-Hant"), reverse: false) ?? text
        } else {
            let a = Locale.Language(identifier: src), b = Locale.Language(identifier: dst)
            switch await LanguageAvailability().status(from: a, to: b) {
            case .installed: break
            case .supported: throw TranslateError.notInstalled(src, dst)
            default: throw TranslateError.unsupported(src, dst)
            }
            result = try await TranslationSession(installedSource: a, target: b).translate(text).targetText
        }
        let out = TranslationOutput(source: text, text: result, from: src, to: dst, seconds: Date().timeIntervalSince(start))
        Diag.log(String(format: "translated %d chars %@→%@ in %.2fs", text.count, src, dst, out.seconds))
        return out
    }
}
