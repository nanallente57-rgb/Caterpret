import AppKit
import SwiftUI
import ScreenCaptureKit

/// README pictures: fills the app's own windows with real results (SNAP_JSON) and photographs them.
@MainActor
final class UISnapshot: NSObject, NSApplicationDelegate {
    let dir: URL
    private var keep: [NSWindow] = []
    init(dir: URL) { self.dir = dir }
    static let data = (try? JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: ProcessInfo.processInfo.environment["SNAP_JSON"] ?? "")))) as? [String: Any] ?? [:]

    func applicationDidFinishLaunching(_ n: Notification) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let j = Self.data, model = AppModel(), engine = LiveCaptionEngine.shared, p = engine.prefs
        let saved = (p.opacity, p.vertical, p.locked, p.horizontalSize, p.fontSize, p.visibleLines, p.showOriginal)
        let status = StatusPanel(model: model)
        let formula = ResultPanel(converter: try! MathConverter(temmlURL: Bundle.main.url(forResource: "temml.min", withExtension: "js")!))
        let translate = TranslatePanel(), bar = CaptionOverlay(engine: engine, onTranscript: {})
        let script = TranscriptWindow(engine: engine); script.level = .floating
        let main = MainWindow(model: model); main.level = .floating; main.setFrameAutosaveName("")
        keep = [status, formula, translate, bar, script, main]
        let keep = keep, only = (ProcessInfo.processInfo.environment["ONLY"] ?? "working,formula,translate,captions,status").split(separator: ",").map(String.init)
        let shot = URL(fileURLWithPath: j["formulaImage"] as! String), text = URL(fileURLWithPath: j["textImage"] as! String)
        // Glass takes on what is behind it: a plain light sheet, so the pictures do not depend on the desktop.
        let sheet = NSWindow(contentRect: NSScreen.main!.frame, styleMask: .borderless, backing: .buffered, defer: false)
        sheet.isReleasedWhenClosed = false; sheet.backgroundColor = NSColor(srgbRed: 0.98, green: 0.975, blue: 0.96, alpha: 1)
        sheet.level = .floating; sheet.orderFront(nil); self.keep.append(sheet)
        let steps: [(String, NSWindow, Double, () -> Void)] = [
            ("working", formula, 0.7, { formula.showCapture(shot); formula.model.look = MascotLook(egg: nil); formula.makeKeyAndOrderFront(nil) }),
            ("formula", formula, 0.9, { formula.showResult(Recognition(latex: j["latex"] as! String, seconds: j["seconds"] as! Double, note: Engine.builtin.title), copiedAs: .word); formula.makeKeyAndOrderFront(nil) }),
            ("translate", translate, 3.0, { formula.orderOut(nil); var f = translate.frame; f.size = NSSize(width: 600, height: 500); translate.setFrame(f, display: true); translate.model.look = MascotLook(egg: nil); translate.debugShow(image: NSImage.capture(text)!.image, text: j["text"] as! String); translate.makeKeyAndOrderFront(nil) }),
            ("captions", bar, 3.6, { translate.orderOut(nil); engine.debugFill(); p.locked = false; p.showOriginal = true; p.visibleLines = 2; p.fontSize = 24; p.opacity = Double(ProcessInfo.processInfo.environment["OPACITY"] ?? "") ?? 0.72; let place = ProcessInfo.processInfo.environment["BAR"], side = place ?? "bottom", wide: CGFloat = place == nil ? 860 : 770; p.vertical = side == "side"; if p.vertical { p.fontSize = 27 }; p.horizontalSize = NSSize(width: wide, height: 150); bar.dock(side == "side" ? .right : .bottom, animate: false)
                let slide = NSImageView(image: NSImage(contentsOf: URL(fileURLWithPath: j["slide"] as! String))!); slide.imageScaling = .scaleAxesIndependently
                let m = NSScreen.main!.visibleFrame; sheet.setFrame(NSRect(x: m.midX - 600, y: side == "top" ? m.maxY - 675 : m.midY - 337, width: 1200, height: 675), display: true); sheet.contentView = slide
                let s = sheet.frame; bar.setFrame(side == "side" ? NSRect(x: s.maxX - 210, y: s.minY + 50, width: 144, height: 500) : side == "top" ? NSRect(x: s.minX + 20, y: s.maxY - 186, width: wide, height: 150) : NSRect(x: s.midX - wide / 2, y: s.minY + 26, width: wide, height: 150), display: true)
                let who = Mascot(rawValue: UserDefaults.standard.string(forKey: "mascot") ?? ""), name = ProcessInfo.processInfo.environment["POSE"]
                bar.company.force = who?.captionPoses.first { $0.name == name && ($0.way == .swing) == (side == "top") }; bar.orderFrontRegardless(); bar.company.redo() }),
            ("status", status, 0.8, { bar.orderOut(nil); sheet.contentView = NSView(); sheet.setFrame(NSScreen.main!.frame, display: true); status.setFrameTopLeftPoint(NSPoint(x: 300, y: 800)); status.makeKeyAndOrderFront(nil) }),
            ("script", script, 0.9, { engine.debugFill(); script.setFrame(NSRect(x: 300, y: 200, width: 600, height: 502), display: true); script.makeKeyAndOrderFront(nil) }),
            ("download", main, 3.2, { main.setContentSize(NSSize(width: 760, height: 560)); main.center(); main.makeKeyAndOrderFront(nil); ModelStore.shared.download() })]      // with download.py
        // formulas with one of Claude's surprises next to them, see surprises.py
        let eggs: [(String, NSWindow, Double, () -> Void)] = (j["surprises"] as? [[String: Any]] ?? []).map { s in
            let egg = s["egg"] as! String
            return ("egg-" + egg, formula, 0.6, {
                keep.forEach { if $0 !== sheet, $0 !== formula { $0.orderOut(nil) } }
                formula.showCapture(URL(fileURLWithPath: s["image"] as! String)); formula.model.look = MascotLook(egg: egg)
                formula.showResult(Recognition(latex: s["latex"] as! String, seconds: s["seconds"] as! Double, note: Engine.builtin.title), copiedAs: .word); formula.makeKeyAndOrderFront(nil)
            })
        }
        NSApp.activate(ignoringOtherApps: true)
        Task { @MainActor in
            for (name, w, wait, prepare) in steps + eggs where only.contains(name) || only.contains("surprises") && name.hasPrefix("egg-") {
                prepare(); sheet.order(.below, relativeTo: w.windowNumber); try? await Task.sleep(nanoseconds: UInt64(wait * 1e9))
                await photograph(w, sheet, to: dir.appendingPathComponent(name + ".png"))
            }
            (p.opacity, p.vertical, p.locked, p.horizontalSize, p.fontSize, p.visibleLines, p.showOriginal) = saved
            NSApp.terminate(nil)
        }
    }

    /// The window together with the sheet behind it (nothing else on the screen); captions: the whole slide.
    private func photograph(_ w: NSWindow, _ sheet: NSWindow, to file: URL) async {
        let f = sheet.contentView is NSImageView ? sheet.frame : w.frame
        guard let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true),
              let display = content.displays.first(where: { $0.displayID == CGMainDisplayID() }) else { return }
        let numbers = ([w, sheet] + (w.childWindows ?? [])).map(\.windowNumber), ours = content.windows.filter { numbers.contains(Int($0.windowID)) }     // child windows: the rail of the caption bar, and her
        let c = SCStreamConfiguration()
        c.sourceRect = CGRect(x: f.minX, y: NSScreen.screens[0].frame.maxY - f.maxY, width: f.width, height: f.height)
        (c.width, c.height, c.showsCursor) = (Int(f.width * 2), Int(f.height * 2), false)
        guard ours.count == numbers.count, let img = try? await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(display: display, including: ours), configuration: c) else { return }
        try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: file)
    }
}

/// Stands in for the windows' translucent material (make_app.sh), with the colours of whoever is there on top
struct PhotoSurface: View {
    private let look = LookNow()
    var body: some View {
        ZStack {
            Color(nsColor: NSColor(name: nil) { NSColor(white: $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? 0.15 : 0.965, alpha: 1) })
            look.now.paper?.opacity(0.65)
        }
    }
}
