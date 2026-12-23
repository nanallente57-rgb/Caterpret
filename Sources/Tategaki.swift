import CoreText
import SwiftUI

/// Captions set vertically: columns from right to left, each sentence begins a new one, the newest is at the left end.
/// When there is no room left the oldest columns go.
struct Tategaki: View {
    struct Piece: Equatable { let text: String, light: Double; var mark: Color? }
    let pieces: [Piece]
    let size: CGFloat, language: String
    /// No background behind the text: a heavier shadow
    var outlined = false

    private static let head: CGFloat = 9        // room for the mark above the sentence being spoken

    var body: some View {
        Canvas { c, area in
            let pitch = (size * 1.38).rounded(), gap = (size * 0.3).rounded(), font = font, tall = area.height - Self.head
            guard tall > size * 2, area.width >= pitch else { return }
            // from the newest back, as many columns as there is room for
            var blocks: [(lines: ArraySlice<CTLine>, piece: Piece)] = [], left = area.width, full = false
            for p in pieces.reversed() {
                let lines = Self.lines(p.text, font, tall, p.light), n = min(lines.count, max(0, Int((left / pitch).rounded(.down))))
                if n > 0 { blocks.append((lines.suffix(n), p)) }
                left -= CGFloat(n) * pitch + (n > 0 ? gap : 0)
                if n < lines.count { full = true; break }
            }
            var x = area.width - (full ? max(0, left + gap) / 2 : 0)       // from the right edge; what is left over when it is full goes to both sides
            for b in blocks.reversed() {
                let wide = CGFloat(b.lines.count) * pitch
                if let m = b.piece.mark { c.fill(Path(roundedRect: CGRect(x: x - wide + pitch * 0.14, y: 0, width: wide - pitch * 0.28, height: 3), cornerRadius: 1.5), with: .color(m.opacity(0.9))) }
                c.withCGContext { g in
                    for (k, l) in b.lines.enumerated() {
                        g.saveGState()
                        g.translateBy(x: x - (CGFloat(k) + 0.5) * pitch, y: Self.head)
                        g.scaleBy(x: 1, y: -1)
                        Self.draw(l, font, g)
                        g.restoreGState()
                    }
                }
                x -= wide + gap
            }
        }
        .shadow(color: .black.opacity(outlined ? 0.95 : 0.35), radius: outlined ? 1.5 : 2, y: 1)
        .shadow(color: .black.opacity(outlined ? 0.7 : 0), radius: 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement().accessibilityLabel(Text(verbatim: pieces.map(\.text).joined(separator: "\n")))
    }

    /// Latin words and long numbers lie on their side. A single digit stands upright, two of them share the place of one character.
    private static func lines(_ text: String, _ font: CTFont, _ tall: CGFloat, _ light: Double) -> [CTLine] {
        let white: [NSAttributedString.Key: Any] = [.init(kCTFontAttributeName as String): font, .init(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: light)]
        let s = NSMutableAttributedString(string: text, attributes: white)
        s.addAttribute(.init(kCTVerticalFormsAttributeName as String), value: true, range: NSRange(location: 0, length: s.length))
        if let r = try? NSRegularExpression(pattern: "(?<![0-9A-Za-z.,:/+-])[0-9]{1,2}(?![0-9A-Za-z.,:/%+-])") {
            for m in r.matches(in: text, range: NSRange(location: 0, length: s.length)).reversed() {
                if m.range.length == 1 { s.addAttribute(.init(kCTHorizontalInVerticalFormsAttributeName as String), value: 1, range: m.range); continue }
                var c = CTRunDelegateCallbacks(version: kCTRunDelegateVersion1, dealloc: { _ in }, getAscent: { $0.load(as: CGFloat.self) / 2 }, getDescent: { $0.load(as: CGFloat.self) / 2 }, getWidth: { $0.load(as: CGFloat.self) * 0.94 })
                c.dealloc = { $0.deallocate() }
                let p = UnsafeMutableRawPointer.allocate(byteCount: MemoryLayout<CGFloat>.size, alignment: MemoryLayout<CGFloat>.alignment)
                p.storeBytes(of: CTFontGetSize(font), as: CGFloat.self)
                guard let d = CTRunDelegateCreate(&c, p) else { p.deallocate(); continue }
                var a = white; a[.init(kCTRunDelegateAttributeName as String)] = d; a[pair] = (text as NSString).substring(with: m.range)
                s.replaceCharacters(in: m.range, with: NSAttributedString(string: "\u{FFFC}", attributes: a))
            }
        }
        let t = CTTypesetterCreateWithAttributedString(s)
        var out: [CTLine] = [], at = 0
        while at < s.length {
            let n = max(1, CTTypesetterSuggestLineBreak(t, at, Double(tall)))
            out.append(CTTypesetterCreateLine(t, CFRange(location: at, length: n)))
            at += n
        }
        return out
    }
    private static let pair = NSAttributedString.Key("caterpret.pair")

    /// The line runs down from (0, 0), its middle on x = 0
    private static func draw(_ l: CTLine, _ font: CTFont, _ g: CGContext) {
        g.saveGState(); g.rotate(by: -.pi / 2); g.textPosition = .zero; CTLineDraw(l, g); g.restoreGState()
        for r in CTLineGetGlyphRuns(l) as! [CTRun] {
            let a = CTRunGetAttributes(r) as NSDictionary
            guard let two = a[pair] as? String, let ink = a[kCTForegroundColorAttributeName] else { continue }
            let n = CTLineCreateWithAttributedString(NSAttributedString(string: two, attributes: [.init(kCTFontAttributeName as String): font, .init(kCTForegroundColorAttributeName as String): ink]))
            let y = CTLineGetOffsetForStringIndex(l, CTRunGetStringRange(r).location, nil) + CTFontGetSize(font) * 0.47
            g.textPosition = CGPoint(x: -CTLineGetTypographicBounds(n, nil, nil, nil) / 2, y: -y - CTFontGetCapHeight(font) / 2)
            CTLineDraw(n, g)
        }
    }

    private var font: CTFont { CTFontCreateWithName((language.hasPrefix("ja") ? "HiraginoSans-W6" : language.contains("Hans") ? "PingFangSC-Semibold" : "PingFangTC-Semibold") as CFString, size, nil) }
}
