import Foundation
import JavaScriptCore

/// LaTeX → MathML that Microsoft Word for Mac turns into a native equation on paste.
/// Temml (MIT, bundled) does the conversion inside JavaScriptCore; no network, no WebView.
final class MathConverter {
    private let context: JSContext
    private let convert: JSValue

    init(temmlURL: URL) throws {
        guard let ctx = JSContext() else { throw SnipError.converter("JavaScriptCore unavailable") }
        let source = try String(contentsOf: temmlURL, encoding: .utf8)
        ctx.evaluateScript(source)
        ctx.evaluateScript("""
        function fsConvert(tex) {
          try { return { mml: temml.renderToString(tex, { displayMode: true, throwOnError: true, annotate: false }) }; }
          catch (e) { return { err: String(e && e.message || e) }; }
        }
        """)
        guard let fn = ctx.objectForKeyedSubscript("fsConvert"), !fn.isUndefined else {
            throw SnipError.converter("Temml failed to load")
        }
        context = ctx
        convert = fn
    }

    /// Raw Temml output (used for the preview).
    func mathML(fromLaTeX tex: String) throws -> String {
        let r = convert.call(withArguments: [tex])?.toDictionary() ?? [:]
        if let mml = r["mml"] as? String { return mml }
        let msg = (r["err"] as? String ?? "unknown error").replacingOccurrences(of: "\u{332}", with: "")
        throw SnipError.converter(msg.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// MathML tuned for pasting into Word (see wordCompatible).
    func wordMathML(fromLaTeX tex: String) throws -> String {
        try MathConverter.wordCompatible(try mathML(fromLaTeX: tex))
    }

    /// Word 16.x quirks found by testing (2026-10, Word 16.114):
    /// - any character in the Halfwidth/Fullwidth Forms block (，：；（ Ａ …) makes Word reject the whole
    ///   MathML and paste it as plain (mis-decoded) text, so those are mapped to ASCII equivalents;
    /// - Temml wraps ∑/∫ in a one-child <mrow>, which leaves Word's n-ary operator with an empty body;
    /// - empty <mspace/> becomes a stray no-break space;
    /// - Temml puts \cos as <mrow>…<mi>cos</mi><mo>⁡</mo>…</mrow> with the argument outside the row, and
    ///   separator="true" commas: Word then reorders "f(r cos θ, r sin θ)" and turns the comma in
    ///   "(x | μ, σ²)" into another bar. Splicing those rows and dropping the attribute fixes both.
    static func wordCompatible(_ mml: String) throws -> String {
        let doc = try XMLDocument(xmlString: mml, options: [.nodePreserveWhitespace])
        guard let root = doc.rootElement() else { throw SnipError.converter("empty MathML") }
        clean(root)
        spliceFunctionRows(root)
        unwrapSingleChildRows(root)
        groupFenceContents(root)
        root.attributes = [XMLNode.attribute(withName: "display", stringValue: "block") as! XMLNode]
        root.namespaces = [XMLNode.namespace(withName: "", stringValue: "http://www.w3.org/1998/Math/MathML") as! XMLNode]
        return root.xmlString(options: [.nodeCompactEmptyElement])
    }

    /// Word splits a bracket's direct children at every comma or bar and re-joins them with one separator
    /// character, so "(x ∣ μ, σ²)" came out as "(x|μ|σ²)". One inner <mrow> keeps the contents intact.
    private static func groupFenceContents(_ el: XMLElement) {
        for child in el.children ?? [] { if let c = child as? XMLElement { groupFenceContents(c) } }
        guard el.name == "mrow" else { return }
        let kids = (el.children ?? []).compactMap { $0 as? XMLElement }
        func isFence(_ e: XMLElement?, _ form: String) -> Bool {
            e?.name == "mo" && e?.attribute(forName: "fence")?.stringValue == "true" && e?.attribute(forName: "form")?.stringValue == form
        }
        guard kids.count > 3, isFence(kids.first, "prefix"), isFence(kids.last, "postfix") else { return }
        let inner = XMLElement(name: "mrow")
        for k in kids[1..<(kids.count - 1)] { k.detach(); inner.addChild(k) }
        el.insertChild(inner, at: 1)
    }

    private static func spliceFunctionRows(_ el: XMLElement) {
        for child in el.children ?? [] {
            guard let c = child as? XMLElement else { continue }
            spliceFunctionRows(c)
            let kids = c.children ?? []
            // only the function-name row itself ("cos" + apply-function), never a fenced (…) row
            let last = kids.last { ($0 as? XMLElement)?.name != "mspace" } as? XMLElement
            guard c.name == "mrow", last?.name == "mo", last?.stringValue == "\u{2061}" else { continue }
            var at = c.index
            c.detach()
            for k in kids where (k as? XMLElement)?.name != "mspace" {
                k.detach()
                el.insertChild(k, at: at)
                at += 1
            }
        }
    }

    private static func clean(_ el: XMLElement) {
        for name in ["class", "style", "separator"] { el.removeAttribute(forName: name) }
        for child in el.children ?? [] {
            if let c = child as? XMLElement {
                // Spacing hints (\, \ ~ \;) become no-break spaces in Word, drawn as "°" when formatting marks are
                // shown. Word spaces operators itself, so drop thin spaces and space-only text runs.
                if c.name == "mspace", (Double((c.attribute(forName: "width")?.stringValue ?? "").replacingOccurrences(of: "em", with: "")) ?? 0) < 0.5 {
                    c.detach()
                    continue
                }
                if c.name == "mtext", (c.stringValue ?? "").allSatisfy({ $0.isWhitespace }) {
                    c.detach()
                    continue
                }
                // a row with nothing in it (OCR output like "\\ \\") becomes a blank line in Word
                if c.name == "mtr", (c.stringValue ?? "").allSatisfy({ $0.isWhitespace }) {
                    c.detach()
                    continue
                }
                // \mid comes out as an ASCII bar, which Word takes for a bracket; use U+2223 DIVIDES.
                if c.name == "mo", c.stringValue == "|", c.attribute(forName: "fence") == nil {
                    c.stringValue = "\u{2223}"
                }
                clean(c)
            } else if child.kind == .text, let s = child.stringValue {
                // spaces inside \text{…} stay, but as ordinary spaces rather than no-break ones
                child.stringValue = mapFullwidth(s).replacingOccurrences(of: "\u{00A0}", with: " ")
            }
        }
    }

    private static func unwrapSingleChildRows(_ el: XMLElement) {
        for child in el.children ?? [] {
            guard let c = child as? XMLElement else { continue }
            unwrapSingleChildRows(c)
            let kids = c.children ?? []
            if c.name == "mrow", kids.count == 1, let only = kids.first as? XMLElement {
                only.detach()
                el.replaceChild(at: c.index, with: only)
            }
        }
    }

    static func mapFullwidth(_ s: String) -> String {
        var out = ""
        for ch in s {
            guard let u = ch.unicodeScalars.first, ch.unicodeScalars.count == 1,
                  (0xFF01...0xFFEF).contains(u.value) else { out.append(ch); continue }
            switch u.value {
            case 0xFF0C: out += ", "          // ，
            case 0xFF1A: out += ": "          // ：
            case 0xFF1B: out += "; "          // ；
            case 0xFF01: out += "! "          // ！
            case 0xFF1F: out += "? "          // ？
            default: out += String(ch).precomposedStringWithCompatibilityMapping
            }
        }
        return out
    }
}

/// Normalises what an OCR engine returns into a single LaTeX formula.
enum LaTeXCleanup {
    static let cjk = "\\u3000-\\u303f\\u3400-\\u9fff\\uf900-\\ufaff\\uff00-\\uffef"

    static func normalize(_ raw: String) -> String {
        var s = raw.replacingOccurrences(of: "</?(formula|doctag|text|loc_\\d+)>", with: "", options: .regularExpression)
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        s = s.replacingOccurrences(of: "^```(?:latex|tex|math)?\\s*", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\s*```$", with: "", options: .regularExpression)
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        for (open, close) in [("$$", "$$"), ("\\[", "\\]"), ("\\(", "\\)")] {
            if s.hasPrefix(open), s.hasSuffix(close), s.count > open.count + close.count {
                s = String(s.dropFirst(open.count).dropLast(close.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        // Text with inline $…$ math: the prose parts become \text{…}.
        let dollars = s.filter { $0 == "$" }.count
        if dollars >= 2, dollars % 2 == 0 {
            let parts = s.components(separatedBy: "$")
            s = parts.enumerated().map { i, p in
                i % 2 == 1 || p.trimmingCharacters(in: .whitespaces).isEmpty ? p : "\\text{\(p)}"
            }.joined()
        } else if s.hasPrefix("$"), s.hasSuffix("$"), dollars == 2 {
            s = String(s.dropFirst().dropLast())
        }
        s = wrapBareCJK(s)
        // PaddleOCR-VL writes \mathrm{ 設 } (now \mathrm{ \text{設 }}); the outer \mathrm is noise.
        s = s.replacingOccurrences(of: "\\\\mathrm\\{\\s*(\\\\text\\{[^{}]*\\})\\s*\\}", with: "$1", options: .regularExpression)
        return s
    }

    /// CJK outside \text{…} would be typeset as italic math identifiers.
    static func wrapBareCJK(_ s: String) -> String {
        let pieces = splitKeepingText(s)
        let run = try! NSRegularExpression(pattern: "[\(cjk)](?:[\(cjk)\\s])*")
        return pieces.map { piece in
            if piece.hasPrefix("\\text{") { return piece }
            let ns = piece as NSString
            var out = ""
            var last = 0
            for m in run.matches(in: piece, range: NSRange(location: 0, length: ns.length)) {
                out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
                out += "\\text{\(ns.substring(with: m.range))}"
                last = m.range.location + m.range.length
            }
            return out + ns.substring(from: last)
        }.joined()
    }

    /// Splits into alternating [other, \text{…}, other, …] pieces (balanced braces).
    private static func splitKeepingText(_ s: String) -> [String] {
        var pieces: [String] = []
        var rest = Substring(s)
        while let r = rest.range(of: "\\text{") {
            pieces.append(String(rest[..<r.lowerBound]))
            var depth = 0
            var end = r.upperBound
            var i = r.upperBound
            depth = 1
            while i < rest.endIndex {
                if rest[i] == "{" { depth += 1 } else if rest[i] == "}" { depth -= 1; if depth == 0 { end = rest.index(after: i); break } }
                i = rest.index(after: i)
            }
            if depth != 0 { end = rest.endIndex }
            pieces.append(String(rest[r.lowerBound..<end]))
            rest = rest[end...]
        }
        pieces.append(String(rest))
        return pieces.filter { !$0.isEmpty }
    }
}

enum SnipError: LocalizedError {
    case converter(String)          // what exactly is wrong, for the log
    case capture(String)
    case engine(String)
    case config(String)

    var errorDescription: String? {
        switch self {
        case .converter: return T("這段 LaTeX 沒辦法排成公式，請檢查有沒有寫錯的地方。")
        case .capture(let m), .engine(let m), .config(let m): return m
        }
    }
}
