// Traditional or Simplified: what is shown for what a model read. Run:
//   cat tests/chinese.swift > /tmp/x/main.swift; swiftc /tmp/x/main.swift Sources/Chinese.swift -o /tmp/x/t && /tmp/x/t
import Foundation

enum Translator {
    static let auto = "auto"
    static func hasKana(_ s: String) -> Bool { s.unicodeScalars.contains { (0x3041...0x30FA).contains($0.value) } }
}
enum L10n { nonisolated(unsafe) static var lang = "zh-Hant" }

let d = UserDefaults.standard
var wrong = 0
func check(_ what: String, _ a: String?, _ b: String?) { if a != b { wrong += 1; print("✗ \(what): \(a ?? "nil"), expected \(b ?? "nil")") } }
func user(_ lang: String, to: String? = nil, picked: Chinese? = nil) { L10n.lang = lang; d.set(to, forKey: "translate.to"); d.set(picked?.rawValue, forKey: Chinese.key) }

let hans = "设概率密度函数的后验分布为正态，系数只有这里复杂", hant = "設概率密度函數的後驗分布為正態，係數只有這裡複雜"
user("zh-Hant")
check("Simplified becomes Traditional", Chinese.fit(hans), hant)
check("Traditional stays", Chinese.fit("皇后在公里外的台灣，里長說只有一隻"), "皇后在公里外的台灣，里長說只有一隻")
check("one wrong character", Chinese.fit("皇后在公里外的台灣，里长說只有一隻"), "皇后在公里外的台灣，里長說只有一隻")
check("short words without a sure sign", Chinese.fit("特征"), "特徵")
check("a formula", Chinese.fit("\\text{设 } x_i \\in \\mathbb{R}，\\quad \\text{余弦 “a”}"), "\\text{設 } x_i \\in \\mathbb{R}，\\quad \\text{餘弦 “a”}")
check("Japanese stays", Chinese.fit("この国の数学"), "この国の数学")
check("English stays", Chinese.fit("The errors are small."), "The errors are small.")
check("picked by hand: Simplified", Chinese.fit(hans, from: "zh-Hans"), hans)
check("picked by hand: Japanese", Chinese.fit("国際", from: "ja"), "国際")
check("into Traditional: the translation converts", Chinese.fit(hans, to: "zh-Hant"), hans)
check("into English", Chinese.fit(hans, to: "en"), hant)
user("zh-Hans"); check("a Simplified user", Chinese.fit(hant), hans); check("a Simplified text", Chinese.fit(hans), hans)
user("en"); check("an English user", Chinese.fit(hans), hans); check("an English user", Chinese.fit(hant), hant)
check("a slip of the model, Traditional text", Chinese.fit("其餘情况，係數為零"), "其餘情況，係數為零"); check("a slip, Simplified text", Chinese.fit("其余情況，系数为零，这里发散"), "其余情况，系数为零，这里发散")
check("both on purpose", Chinese.fit("廣廣广广"), "廣廣广广")
user("en", to: "zh-Hant"); check("English interface, translates into Traditional", Chinese.fit(hans), hant)
user("zh-Hant", picked: .hans); check("the switch wins", Chinese.fit(hant), hans)
user("zh-Hant"); Chinese.pick(.hans); check("remembered", d.string(forKey: Chinese.key), "zh-Hans"); Chinese.pick(.hant); check("back to following", d.string(forKey: Chinese.key), nil)
check("which one", Chinese.of(hans)?.rawValue, "zh-Hans"); check("which one", Chinese.of(hant)?.rawValue, "zh-Hant")
check("which one: 公里外的台灣", Chinese.of("公里外的台灣")?.rawValue, "zh-Hant")
check("the same in both", Chinese.of("其中 x 是方向")?.rawValue, nil); check("no Chinese", Chinese.of("E = mc^2")?.rawValue, nil); check("Japanese", Chinese.of("この国")?.rawValue, nil)
for k in ["translate.to", Chinese.key] { d.removeObject(forKey: k) }
print(wrong == 0 ? "all right" : "\(wrong) wrong"); exit(wrong == 0 ? 0 : 1)
