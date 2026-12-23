import AppKit
import Carbon.HIToolbox
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    private let hotKeys = HotKeys()
    private var converter: MathConverter!
    private var panel: ResultPanel!
    var translatePanel: TranslatePanel!
    private let model = AppModel()
    var statusPanel: StatusPanel!
    var mainWindow: MainWindow?
    var settingsWindow: SettingsWindow?
    /// 公式視窗那張截圖的內容（檔案只有「最後一張截圖」一個，可能已經被截圖翻譯蓋掉）
    private var lastCapture: Data?

    func applicationDidFinishLaunching(_ n: Notification) {
        do {
            converter = try MathConverter(temmlURL: Bundle.main.url(forResource: "temml.min", withExtension: "js")!)
        } catch {
            Diag.log("start: \(error)")
            fatal(T("App 裡少了必要的檔案，請重新下載安裝。"))
        }
        panel = ResultPanel(converter: converter)
        panel.onCopy = { [weak self] tex, mode in self?.copy(tex, as: mode) }
        panel.onRetry = { [weak self] in self?.recognizeAgain() }
        panel.onPickEngine = { [weak self] e in self?.pick(e) }
        panel.onPickHand = { [weak self] in self?.pick(hand: $0) }
        translatePanel = TranslatePanel()
        translatePanel.model.onPickEngine = { [weak self] e in if let e { self?.model.engine = e } else { self?.showSettings(.recognition) } }

        model.actions = Actions(
            snip: { [weak self] in self?.afterHidingWindows { self?.snip() } },
            snipClipboard: { [weak self] in self?.snipClipboard() },
            snipTranslate: { [weak self] in self?.afterHidingWindows { self?.snipTranslate() } },
            translateClipboard: { [weak self] in self?.translateClipboard() },
            toggleLive: { [weak self] in self?.toggleLive() },
            showTranscript: { [weak self] in self?.showTranscript() },
            showMain: { [weak self] in self?.showMain() },
            showSettings: { [weak self] in self?.showSettings($0) },
            showLastCapture: { NSWorkspace.shared.open(Settings.lastCaptureURL) })
        NSApp.mainMenu = MainMenu.make(target: self)
        NotificationCenter.default.addObserver(forName: .languageChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.languageChanged() }
        }
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { n in
            // 主視窗開著才有 Dock 圖示和上方的選單，關掉就只留在選單列
            if n.object is MainWindow { DispatchQueue.main.async { NSApp.setActivationPolicy(.accessory) } }
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusPanel = StatusPanel(model: model)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusClicked)
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        setUpStatusImage()
        hotKeys.start()
        if !hotKeys.register(keyCode: kVK_ANSI_M, modifiers: controlKey | cmdKey, action: { [weak self] in self?.snip() }) {
            model.hotKeyProblems.append("⌃⌘M")
        }
        if !hotKeys.register(keyCode: kVK_ANSI_M, modifiers: controlKey | optionKey | cmdKey, action: { [weak self] in self?.snipClipboard() }) {
            model.hotKeyProblems.append("⌃⌥⌘M")
        }
        if !hotKeys.register(keyCode: kVK_ANSI_T, modifiers: controlKey | cmdKey, action: { [weak self] in self?.snipTranslate() }) {
            model.hotKeyProblems.append("⌃⌘T")
        }
        if !hotKeys.register(keyCode: kVK_ANSI_T, modifiers: controlKey | optionKey | cmdKey, action: { [weak self] in self?.translateClipboard() }) {
            model.hotKeyProblems.append("⌃⌥⌘T")
        }
        if !hotKeys.register(keyCode: kVK_ANSI_L, modifiers: controlKey | cmdKey, action: { [weak self] in self?.toggleLive() }) {
            model.hotKeyProblems.append("⌃⌘L")
        }
        Diag.log("launch \(Bundle.main.bundlePath) engine=\(Settings.engine.rawValue) model=\(Settings.engine.modelName) screenRecording=\(CGPreflightScreenCaptureAccess()) hotkeysTaken=\(model.hotKeyProblems)")
        // Opening the app again while it runs (double-click) always brings the window back.
        if Settings.showControlOnLaunch || modelMissing { showMain() }
        let test = ProcessInfo.processInfo.environment["CATERPRET_TEST"] ?? ""       // for looking at the download on screen
        if test.contains("dark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        if test.contains("settings") { showSettings(.recognition) }
        if test.contains("download") { ModelStore.shared.download() }
    }

    func applicationWillTerminate(_ n: Notification) {
        LiveCaptionEngine.shared.stop()
        PaddleRecognizer.shared.stop()
    }

    /// caterpret://snip, caterpret://clipboard, caterpret://translate-snip, caterpret://translate,
    /// caterpret://live, caterpret://transcript, caterpret://settings — lets Apple's Shortcuts app (or any launcher) bind its own keyboard shortcut
    /// if the built-in ones are taken.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            Diag.log("url \(url.absoluteString)")
            switch url.host {
            case "snip": snip()
            case "clipboard": snipClipboard()
            case "translate-snip": snipTranslate()
            case "translate": translateClipboard()
            case "live": toggleLive()
            case "transcript": showTranscript()
            case "settings": showSettings(nil)
            default: showMain()
            }
        }
    }

    /// Double-clicking the app while it runs brings the main window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        Diag.log("reopen")
        showMain()
        return false
    }

    // MARK: windows

    @objc func statusClicked() {
        guard let b = statusItem.button else { return }
        model.refresh()
        ModelStore.shared.refresh()
        ModelStore.hand.refresh()
        // After the button's own mouse-down handling, or it would switch the highlight off again.
        DispatchQueue.main.async { self.statusPanel.toggle(under: b) }
    }

    @objc func showMain() {
        if mainWindow == nil { mainWindow = MainWindow(model: model) }
        model.refresh()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func menuShowSettings() { showSettings(nil) }

    func showSettings(_ tab: SettingsTab?) {
        if settingsWindow == nil { settingsWindow = SettingsWindow(model: model) }
        if let tab { settingsWindow?.page = tab }
        model.refresh()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// Captures start after Caterpret's own windows are out of the way, so they are never in the shot.
    func afterHidingWindows(_ f: @escaping () -> Void) {
        if mainWindow?.isVisible == true {
            mainWindow?.orderOut(nil)
            NSApp.setActivationPolicy(.accessory)
        }
        settingsWindow?.orderOut(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: f)
    }

    /// The SwiftUI views redraw themselves; menus and window titles are AppKit's.
    private func languageChanged() {
        NSApp.mainMenu = MainMenu.make(target: self)
        settingsWindow?.retitle()
        transcript?.title = T("逐字稿")
    }

    private var overlay: CaptionOverlay?
    private var transcript: NSWindow?
    private var liveObserver: AnyCancellable?

    // MARK: live captions

    @objc func toggleLive() {
        let engine = LiveCaptionEngine.shared
        if liveObserver == nil {
            liveObserver = engine.$phase.receive(on: RunLoop.main).sink { [weak self] _ in
                DispatchQueue.main.async { self?.liveStateChanged() }
            }
        }
        if engine.isActive {
            engine.stop()
            overlay?.orderOut(nil)   // ⌃⌘L / the menu put the bar away; its own ⏸ keeps it on screen
        } else {
            if overlay == nil {
                overlay = CaptionOverlay(engine: engine, onTranscript: { [weak self] in self?.showTranscript() })
            }
            overlay?.ensureOnScreen()
            overlay?.orderFrontRegardless()
            engine.start()
        }
    }

    @objc func showTranscript() {
        if transcript == nil { transcript = TranscriptWindow(engine: LiveCaptionEngine.shared) }
        NSApp.activate(ignoringOtherApps: true)
        transcript?.makeKeyAndOrderFront(nil)
    }

    private func liveStateChanged() {
        let running = LiveCaptionEngine.shared.isActive
        if model.liveRunning != running { model.liveRunning = running }
        if running != statusShowsLive {
            statusShowsLive = running
            updateStatusImage(animated: true)
        }
    }

    // MARK: menu bar picture

    /// The capture frame with cat ears (one colour: macOS turns it light or dark), or the waveform while 聽聲翻譯 runs.
    /// Switching cross-fades.
    private var statusShowsLive = false

    private func setUpStatusImage() {
        guard let button = statusItem.button else { return }
        button.wantsLayer = true
        updateStatusImage(animated: false)
    }

    private func updateStatusImage(animated: Bool) {
        guard let button = statusItem.button else { return }
        let image: NSImage?
        if statusShowsLive {
            image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "Caterpret")
        } else {
            image = NSImage(named: "StatusIcon")
            image?.isTemplate = true
            image?.accessibilityDescription = "Caterpret"
        }
        if button.image === image { return }
        if animated {
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 0.35
            fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            button.layer?.add(fade, forKey: "statusImage")
        }
        button.image = image
    }

    // MARK: flows

    /// Formulas are set to be read by the app's own model, and it has not been downloaded yet
    private var modelMissing: Bool { Settings.engine == .builtin && !ModelFiles.main.isInstalled }
    /// The formula page has the download button at the top
    private func showModelDownload() {
        model.tool = .formula
        showMain()
    }

    @objc func snip() {
        Diag.log("snip requested")
        guard !modelMissing else { return showModelDownload() }
        Capture.interactive { [weak self] r in
            switch r {
            case .success(let url?): self?.process(url)
            case .success(nil): break   // Esc
            case .failure(let e): self?.alert(T("無法截圖"), e.localizedDescription)
            }
        }
    }

    @objc func snipClipboard() {
        Diag.log("clipboard snip requested")
        guard !modelMissing else { return showModelDownload() }
        do { process(try Capture.fromClipboard()) } catch { panel.showCapture(Settings.lastCaptureURL); panel.showError(error) }
    }

    /// Select a region, read its text, translate it.
    @objc func snipTranslate() {
        Diag.log("screenshot translation requested")
        Capture.interactive { [weak self] r in
            switch r {
            case .success(let url?): self?.translatePanel.translate(capture: url)
            case .success(nil): break   // Esc
            case .failure(let e): self?.alert(T("無法截圖"), e.localizedDescription)
            }
        }
    }

    /// Clipboard image (e.g. from ⌃⇧⌘4, needs no Screen Recording permission) → read and translate;
    /// clipboard text → translate directly.
    @objc func translateClipboard() {
        Diag.log("clipboard translation requested")
        if let png = try? Capture.fromClipboard() {
            translatePanel.translate(capture: png)
        } else {
            translatePanel.translate(text: NSPasteboard.general.string(forType: .string) ?? "")
        }
    }

    /// 公式視窗換了辨識方式：用新的再辨識同一張；還缺模型或金鑰就先去設定
    private func pick(_ e: Engine?) {
        guard let e else { return showSettings(.recognition) }
        model.engine = e
        if !e.ready { return showSettings(.recognition) }
        recognizeAgain()
    }

    /// 公式視窗的「印刷｜手寫」：只重讀這一張，下一張照設定
    private func pick(hand: Bool) {
        recognizeAgain(hand: hand)
    }

    private func recognizeAgain(hand: Bool? = nil) {
        guard let lastCapture, (try? lastCapture.write(to: Settings.lastCaptureURL)) != nil else { return }
        process(Settings.lastCaptureURL, hand: hand ?? panel.model.hand)
    }

    private func process(_ png: URL, hand: Bool? = nil) {
        let hand = (hand ?? Settings.handFirst) && Settings.canReadHand
        lastCapture = try? Data(contentsOf: png)
        panel.showCapture(png, hand: hand)
        var recognizer = Settings.engine.recognizer
        // No API key yet, but the app's own model is there: use it instead of failing.
        if Settings.engine == .cloud, CloudService.current.key == nil, Engine.builtin.ready {
            recognizer = Engine.builtin.recognizer
            Diag.log("no API key, using the built-in model")
        }
        Task { @MainActor in
            do {
                let r = try await hand ? PaddleRecognizer.shared.recognize(png: png, hand: true) : recognizer.recognize(png: png)
                let mode = Settings.outputMode
                let ok = copy(Chinese.fit(r.latex), as: mode)
                Diag.log(String(format: "recognized in %.2fs, copied=%@ (%@)", r.seconds, ok ? "yes" : "no", mode.rawValue))
                panel.showResult(r, copiedAs: ok ? mode : nil)
            } catch {
                Diag.log("recognition failed: \(error.localizedDescription)")
                panel.showError(error)
            }
        }
    }

    @discardableResult
    private func copy(_ tex: String, as mode: OutputMode) -> Bool {
        let pb = NSPasteboard.general
        switch mode {
        case .latex:
            pb.clearContents()
            pb.setString(tex, forType: .string)
            return true
        case .word:
            do {
                let mml = try converter.wordMathML(fromLaTeX: tex)
                pb.clearContents()
                pb.setString(mml, forType: .string)   // Word turns pasted MathML text into an equation
                return true
            } catch {
                panel.showError(error)
                return false
            }
        }
    }

    private func alert(_ title: String, _ text: String) {
        Diag.log("alert: \(title) — \(text)")
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.addButton(withTitle: T("好"))
        a.addButton(withTitle: T("打開系統設定"))
        if a.runModal() == .alertSecondButtonReturn,
           let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(u)
        }
    }

    private func fatal(_ msg: String) {
        let a = NSAlert(); a.messageText = T("Caterpret 無法啟動"); a.informativeText = msg; a.runModal()
        NSApp.terminate(nil)
    }
}

/// The menu at the top of the screen while the main window is open. It exists all the time: ⌘C, ⌘V, ⌘Z, ⌘W and ⌘,
/// in Caterpret's windows work through it even when it is not on show.
@MainActor
enum MainMenu {
    static func make(target: AppDelegate) -> NSMenu {
        let bar = NSMenu()
        func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenu {
            let top = NSMenuItem(), m = NSMenu(title: title)
            items.forEach(m.addItem)
            top.submenu = m
            bar.addItem(top)
            return m
        }
        func item(_ title: String, _ action: Selector, _ key: String = "", _ mods: NSEvent.ModifierFlags = .command, to t: AnyObject? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
            i.keyEquivalentModifierMask = mods
            i.target = t
            return i
        }
        _ = menu("Caterpret", [
            item(T("關於 Caterpret"), #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
            .separator(),
            item(T("設定…"), Selector(("menuShowSettings")), ",", to: target),
            .separator(),
            item(T("隱藏 Caterpret"), #selector(NSApplication.hide(_:)), "h"),
            item(T("隱藏其他"), #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            .separator(),
            item(T("結束 Caterpret"), #selector(NSApplication.terminate(_:)), "q"),
        ])
        // 快捷鍵是全系統的（HotKey.swift），這裡只列出來
        let tools = menu(T("工具"), [
            item(T("截取公式"), #selector(AppDelegate.snip), "m", [.control, .command], to: target),
            item(T("辨識剪貼簿圖片"), #selector(AppDelegate.snipClipboard), "m", [.control, .option, .command], to: target),
            .separator(),
            item(T("截圖翻譯"), #selector(AppDelegate.snipTranslate), "t", [.control, .command], to: target),
            item(T("翻譯剪貼簿"), #selector(AppDelegate.translateClipboard), "t", [.control, .option, .command], to: target),
            .separator(),
            item(T("開始或停止字幕"), #selector(AppDelegate.toggleLive), "l", [.control, .command], to: target),
            item(T("逐字稿"), #selector(AppDelegate.showTranscript), to: target),
        ])
        tools.autoenablesItems = false
        _ = menu(T("編輯"), [
            item(T("還原"), Selector(("undo:")), "z"),
            item(T("重做"), Selector(("redo:")), "z", [.command, .shift]),
            .separator(),
            item(T("剪下"), #selector(NSText.cut(_:)), "x"),
            item(T("拷貝"), #selector(NSText.copy(_:)), "c"),
            item(T("貼上"), #selector(NSText.paste(_:)), "v"),
            item(T("全選"), #selector(NSText.selectAll(_:)), "a"),
        ])
        NSApp.windowsMenu = menu(T("視窗"), [
            item(T("主視窗"), #selector(AppDelegate.showMain), "0", to: target),
            .separator(),
            item(T("縮到最小"), #selector(NSWindow.performMiniaturize(_:)), "m"),
            item(T("關閉"), #selector(NSWindow.performClose(_:)), "w"),
        ])
        return bar
    }
}
