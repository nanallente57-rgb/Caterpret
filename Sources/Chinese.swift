import Foundation

/// 繁體 or 简体 for the Chinese a model reads out of a picture. Models mix the two up, so it follows the user: the Chinese
/// picked for translations, else the one of the interface. The small 繁／简 next to a text overrules that from then on.
enum Chinese: String, CaseIterable {
    case hant = "zh-Hant", hans = "zh-Hans"
    static let key = "chinese"
    var sign: String { self == .hant ? "繁" : "简" }
    var other: Chinese { self == .hant ? .hans : .hant }

    /// Without the switch; nil (nobody here uses Chinese): as it was read
    private static var usual: Chinese? {
        Chinese(rawValue: UserDefaults.standard.string(forKey: "translate.to") ?? "") ?? Chinese(rawValue: L10n.lang)
    }
    static func pick(_ c: Chinese) { UserDefaults.standard.set(c == usual ? nil : c.rawValue, forKey: key) }

    /// How to show what was read. A language picked by hand says it all, and a translation into Chinese does its own converting.
    static func fit(_ read: String, from: String = Translator.auto, to: String = Translator.auto) -> String {
        guard from == Translator.auto else { return Chinese(rawValue: from)?.write(read) ?? read }
        if Chinese(rawValue: to) == nil, let c = Chinese(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? usual { return c.write(read) }
        let n = count(read)                                         // as it was read, without the model's slips
        return min(n.hant, n.hans) * 4 <= max(n.hant, n.hans) ? of(read)?.write(read) ?? read : read
    }

    /// Which of the two a text is in; nil: no Chinese in it, or the same in both
    static func of(_ s: String) -> Chinese? {
        let n = count(s)
        return n.hant + n.hans == 0 ? nil : n.hans > n.hant ? .hans : .hant
    }
    /// How many characters belong to only one of them
    private static func count(_ s: String) -> (hant: Int, hans: Int) {
        Translator.hasKana(s) ? (0, 0) : (different(s, convert(s, "Hant-Hans")), different(s, hant.write(s)))
    }

    func write(_ s: String) -> String {
        guard !Translator.hasKana(s) else { return s }
        if self == .hans { return Self.convert(s, "Hant-Hans") }
        let t = Self.math.reduce(Self.convert(s, "Hans-Hant")) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
        let a = Array(s), b = Array(t)
        // Traditional already, but for a character or two: change only those, or 公里外 would become 公裡外
        guard Self.convert(s, "Hant-Hans") != s, a.count == b.count else { return t }
        return String(zip(a, b).map { String($0).canBeConverted(to: Self.big5) ? $0 : $1 })
    }

    private static func convert(_ s: String, _ how: String) -> String { s.applyingTransform(StringTransform(how), reverse: false) ?? s }
    private static func different(_ a: String, _ b: String) -> Int { zip(a, b).reduce(0) { $0 + ($1.0 == $1.1 ? 0 : 1) } }
    /// Words of formulas that macOS gets wrong
    private static let math = [("系數", "係數"), ("余數", "餘數"), ("余弦", "餘弦")]
    /// Holds the characters of Traditional Chinese only
    private static let big5 = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.big5.rawValue)))
}
