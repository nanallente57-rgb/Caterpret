// shoot <page.html> <out folder> [read-access folder]: saves every element with data-shot="name" as name.png (2x)
import AppKit
import WebKit
let a = CommandLine.arguments, page = URL(fileURLWithPath: a[1]), out = URL(fileURLWithPath: a[2])
let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
final class Shooter: NSObject, WKNavigationDelegate {
    let web = WKWebView(frame: NSRect(x: 0, y: 0, width: 1400, height: 1000))
    let win = NSWindow(contentRect: NSRect(x: -4000, y: -4000, width: 1400, height: 1000), styleMask: .borderless, backing: .buffered, defer: false)
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        Task { @MainActor in
            _ = try? await w.callAsyncJavaScript("await document.fonts.ready; return 1", contentWorld: .page)
            try? await Task.sleep(nanoseconds: 300_000_000)
            let js = "JSON.stringify([...document.querySelectorAll('[data-shot]')].map(e=>{const r=e.getBoundingClientRect();return [e.dataset.shot,r.x,r.y,r.width,r.height]}))"
            guard let s = try? await w.evaluateJavaScript(js) as? String, let l = try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [[Any]] else { print("no page"); exit(1) }
            let h = l.map { ($0[2] as! Double) + ($0[4] as! Double) }.max() ?? 1000, wd = l.map { ($0[1] as! Double) + ($0[3] as! Double) }.max() ?? 1400
            w.setFrameSize(NSSize(width: max(1400, wd), height: ceil(h) + 20)); try? await Task.sleep(nanoseconds: 300_000_000)
            for e in l {
                let c = WKSnapshotConfiguration(); let r = NSRect(x: e[1] as! Double, y: e[2] as! Double, width: e[3] as! Double, height: e[4] as! Double)
                c.rect = r; c.snapshotWidth = NSNumber(value: Double(r.width))
                guard let img = try? await w.takeSnapshot(configuration: c) else { print("failed", e[0]); continue }
                let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int((r.width * 2).rounded()), pixelsHigh: Int((r.height * 2).rounded()), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
                rep.size = r.size
                NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
                img.draw(in: NSRect(origin: .zero, size: r.size)); NSGraphicsContext.restoreGraphicsState()
                try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("\(e[0]).png"))
            }
            try? JSONSerialization.data(withJSONObject: Dictionary(l.map { ($0[0] as! String, Array($0[1...])) }, uniquingKeysWith: { a, _ in a })).write(to: out.appendingPathComponent("rects.json"))
            print("saved \(l.count)"); exit(0)
        }
    }
}
let s = Shooter(); s.web.navigationDelegate = s; s.win.contentView = s.web; s.win.orderBack(nil)
s.web.setValue(false, forKey: "drawsBackground")
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
s.web.loadFileURL(page, allowingReadAccessTo: URL(fileURLWithPath: a.count > 3 ? a[3] : "/"))
DispatchQueue.main.asyncAfter(deadline: .now() + 45) { print("timeout"); exit(2) }
app.run()
