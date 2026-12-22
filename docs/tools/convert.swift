// convert <temml.min.js>: reads JSON lines {"raw": …}, writes {"latex", "word", "mathml"} through the app's own cleanup and converter
import Foundation
@main struct Main { static func main() throws {
    let c = try MathConverter(temmlURL: URL(fileURLWithPath: CommandLine.arguments[1]))
    while let l = readLine() {
        let raw = (try JSONSerialization.jsonObject(with: Data(l.utf8)) as! [String: String])["raw"]!
        let tex = LaTeXCleanup.normalize(raw)
        let o = ["latex": tex, "word": (try? c.wordMathML(fromLaTeX: tex)) ?? "", "mathml": (try? c.mathML(fromLaTeX: tex)) ?? ""]
        print(String(data: try JSONSerialization.data(withJSONObject: o), encoding: .utf8)!)
    }
} }
