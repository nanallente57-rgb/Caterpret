import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Region capture is delegated to macOS's own selector (/usr/sbin/screencapture -i), the same UI as ⌘⇧4.
/// It maps the drag to device pixels itself on every display, so there is no point/pixel or multi-display
/// coordinate math in this app that could drift, and the PNG is used as-is (never redrawn through NSImage).
enum Capture {
    static var permissionHint: String { T("到「系統設定 → 隱私權與安全性 → 螢幕與系統錄音」打開 Caterpret，再重新打開 App。不想打開的話，也可以先按 ⌃⇧⌘4 截圖，再按 ⌃⌥⌘M。") }

    /// Returns nil when the user pressed Esc. A capture that produced no file for any other reason is an error,
    /// so a missing permission never looks like "nothing happened".
    static func interactive(completion: @escaping (Result<URL?, Error>) -> Void) {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("Caterpret-\(UUID().uuidString).png")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        p.arguments = ["-i", "-x", "-o", "-t", "png", out.path]   // -i select, -x no sound, -o no window shadow
        let err = Pipe()
        p.standardError = err
        let started = Date()
        let preflight = CGPreflightScreenCaptureAccess()
        p.terminationHandler = { proc in
            let stderr = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let secs = Date().timeIntervalSince(started)
            let exists = FileManager.default.fileExists(atPath: out.path)
            Diag.log(String(format: "screencapture exit=%d %.1fs file=%@ preflight=%@ stderr=%@",
                            proc.terminationStatus, secs, exists ? "yes" : "no", preflight ? "yes" : "no", stderr))
            DispatchQueue.main.async {
                if exists {
                    let url = keep(out)
                    if let (w, h) = ImageUtil.pixelSize(url) { Diag.log("captured \(w)x\(h) px") }
                    completion(.success(url))
                } else if !stderr.isEmpty {
                    completion(.failure(SnipError.capture(permissionHint)))
                } else if !preflight && secs < 1.5 {
                    completion(.failure(SnipError.capture(permissionHint)))
                } else {
                    completion(.success(nil))
                }
            }
        }
        do {
            try p.run()
            Diag.log("screencapture started pid=\(p.processIdentifier) preflight=\(preflight)")
        } catch {
            completion(.failure(SnipError.capture(error.localizedDescription)))
        }
    }

    /// Image already on the clipboard (e.g. from ⌃⇧⌘4). Needs no Screen Recording permission.
    static func fromClipboard() throws -> URL {
        let pb = NSPasteboard.general
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("Caterpret-\(UUID().uuidString).png")
        // Any image type (macOS 27 screenshots arrive as public.heic), decoded at its native pixel size.
        for item in pb.pasteboardItems ?? [] {
            for t in item.types where UTType(t.rawValue)?.conforms(to: .image) == true {
                guard let data = item.data(forType: t), let src = CGImageSourceCreateWithData(data as CFData, nil),
                      let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
                      let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) else { continue }
                CGImageDestinationAddImage(dest, img, nil)
                guard CGImageDestinationFinalize(dest) else { continue }
                Diag.log("clipboard image \(t.rawValue) \(img.width)x\(img.height) px")
                return keep(out)
            }
        }
        throw SnipError.capture(T("剪貼簿裡沒有圖片。請先按 ⌃⇧⌘4 截圖。"))
    }

    /// The capture becomes the single last-capture file (for checking what was captured), so no copies pile up
    /// in the temp folder. A new capture replaces it.
    private static func keep(_ url: URL) -> URL {
        let last = Settings.lastCaptureURL
        try? FileManager.default.removeItem(at: last)
        do {
            try FileManager.default.moveItem(at: url, to: last)
            return last
        } catch {
            return url
        }
    }
}
