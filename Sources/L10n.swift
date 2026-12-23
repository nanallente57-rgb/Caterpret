// 介面語言：繁體中文是原文（也是預設），另有 English、简体中文，切換後立刻生效。做法和 Pearlite 一樣：
// ・給人看的字都寫成 T("…")，插值照寫：T("找到 \(n) 個")；查對照表時插值變成 {0}、{1}…
// ・先存起來、之後才顯示的名稱寫成 UIText("…")，顯示時再 T(…)
// ・對照表在打包時產生（l10n/build.py）：English 是 l10n/en.json；简体是系統的繁→簡轉換＋大陸用語（zh-Hans-terms.json）
import Foundation

struct UIText: ExpressibleByStringInterpolation, Hashable {
    let key: String, args: [String]
    struct StringInterpolation: StringInterpolationProtocol {
        var key = "", args: [String] = []
        init(literalCapacity: Int, interpolationCount: Int) {}
        mutating func appendLiteral(_ s: String) { key += s }
        mutating func appendInterpolation<V>(_ v: V) { key += "{\(args.count)}"; args.append(String(describing: v)) }
    }
    init(_ t: UIText) { self = t }
    init(stringLiteral s: String) { key = s; args = [] }
    init(stringInterpolation i: StringInterpolation) { key = i.key; args = i.args }
}

/// 照目前的介面語言翻一段字
func T(_ s: UIText) -> String { s.args.isEmpty ? L10n.tr(s.key) : L10n.fill(L10n.tr(s.key), s.args) }

extension Notification.Name { static let languageChanged = Notification.Name("CaterpretLanguageChanged") }

enum L10n {
    /// 設定裡選的：system（預設）／zh-Hant／zh-Hans／en
    static var choice: String { UserDefaults.standard.string(forKey: "uiLanguage") ?? "system" }
    /// 目前用的語言：zh-Hant／zh-Hans／en
    private(set) static var lang = resolve(choice)

    static func set(_ c: String) {
        lang = resolve(c)
        UserDefaults.standard.set(c, forKey: "uiLanguage")
        applyToSystemPanels()
        NotificationCenter.default.post(name: .languageChanged, object: nil)
    }

    /// 系統自己的視窗（存檔、權限說明）看的是 AppleLanguages，下次開 App 才會跟著換
    static func applyToSystemPanels() {
        if choice == "system" { UserDefaults.standard.removeObject(forKey: "AppleLanguages") }
        else { UserDefaults.standard.set([lang], forKey: "AppleLanguages") }
    }

    private static func resolve(_ c: String) -> String {
        guard c == "system" else { return ["zh-Hans", "en"].contains(c) ? c : "zh-Hant" }
        let system = (UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleLanguages"] as? [String]) ?? []
        return Bundle.preferredLocalizations(from: ["en", "zh-Hant", "zh-Hans"], forPreferences: system).first ?? "en"
    }

    private static let en: [String: String] = load("en")
    private static let hans: [String: String] = load("zh-Hans")
    private static func load(_ name: String) -> [String: String] {
        guard let u = Bundle.main.url(forResource: name, withExtension: "json"), let d = try? Data(contentsOf: u) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: d)) ?? [:]
    }

    static func tr(_ s: String) -> String {
        switch lang {
        case "en": en[s] ?? s
        case "zh-Hans": hans[s] ?? s
        default: s
        }
    }

    /// 把 {0}、{1}… 換成內容；英文單複數寫成 {0|line|lines}（只印單字，照第 0 個數字選）
    static func fill(_ template: String, _ args: [String]) -> String {
        var out = "", rest = Substring(template)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            out += rest[..<open]
            let parts = rest[rest.index(after: open)..<close].split(separator: "|", omittingEmptySubsequences: false)
            if let i = parts.first.flatMap({ Int($0) }), args.indices.contains(i) {
                out += parts.count == 3 ? (args[i] == "1" ? String(parts[1]) : String(parts[2])) : args[i]
            } else { out += rest[open...close] }
            rest = rest[rest.index(after: close)...]
        }
        return out + rest
    }

    static var comma: String { lang == "en" ? ", " : "、" }

    /// 語言在畫面上的名字（英文、日文…），照介面語言
    static func languageName(_ id: String) -> String {
        switch id {
        case "zh-Hant": T("繁體中文")
        case "zh-Hans": T("簡體中文")
        default: Locale(identifier: lang).localizedString(forIdentifier: id) ?? id
        }
    }
}
