import AppKit

// Command-line modes for testing; with no arguments the menu bar app starts.
//   --download-model|--download-hand [seconds] [again]  download the formula model or the one for handwriting (pause after some seconds, go on at once), print the progress
//   --convert <latex>                 print Word-ready MathML
//   --copy-word <latex>               put Word-ready MathML on the clipboard
//   --recognize <png>                 run the selected engine (CATERPRET_ENGINE=local|cloud), print JSON
//   --models <local|cloud>            the models the selected service offers, as JSON
//   --translate <text> [from] [to]    translate with Apple's on-device Translation framework, print JSON
//   --ocr-translate <png>             read the text in an image with the selected model, translate, print JSON
//   --transcribe <audio> [locale] [target]  speech → text (+ translation) through the same 聽聲翻譯 pipeline, print JSON lines
let args = CommandLine.arguments
let temml = Bundle.main.url(forResource: "temml.min", withExtension: "js")

func printJSON(_ o: Any) {
    let d = try! JSONSerialization.data(withJSONObject: o, options: [.prettyPrinted, .withoutEscapingSlashes])
    print(String(data: d, encoding: .utf8)!)
}

if args.count >= 2, ["--download-model", "--download-hand"].contains(args[1]) {
    Task { @MainActor in
        var again = args.count > 3
        let m = args[1] == "--download-hand" ? ModelStore.hand : .shared
        var stop = args.count > 2 ? Date().addingTimeInterval(Double(args[2]) ?? 0) : .distantFuture
        m.download()
        while [.downloading, .checking].contains(m.state) {
            print(m.state, m.progressText, "\(Int(m.speed / 1e6)) MB/s")
            if Date() > stop { m.pause() }
            if again, Date() > stop {
                while m.state == .downloading { await Task.yield() }
                (again, stop) = (false, .distantFuture)
                m.download()
            }
            try? await Task.sleep(for: .milliseconds(500))
        }
        print(m.state, m.progressText)
        exit(m.state == .installed ? 0 : 1)
    }
    dispatchMain()
}

if args.count >= 3 {
    switch args[1] {
    case "--convert", "--copy-word":
        do {
            let mml = try MathConverter(temmlURL: temml!).wordMathML(fromLaTeX: args[2])
            if args[1] == "--copy-word" {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(mml, forType: .string)
            }
            print(mml)
            exit(0)
        } catch { FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8)); exit(1) }
    case "--recognize":
        let url = URL(fileURLWithPath: args[2])
        let recognizer = Settings.engine.recognizer
        let sem = DispatchSemaphore(value: 0)
        Task {
            do {
                let r = try await Settings.handFirst ? PaddleRecognizer.shared.recognize(png: url, hand: true) : recognizer.recognize(png: url), latex = Chinese.fit(r.latex)
                let mml = (try? MathConverter(temmlURL: temml!).wordMathML(fromLaTeX: latex)) ?? "(conversion failed)"
                printJSON(["latex": latex, "seconds": r.seconds, "note": r.note, "wordMathML": mml])
            } catch {
                printJSON(["error": error.localizedDescription])
            }
            PaddleRecognizer.shared.stop()
            sem.signal()
        }
        sem.wait()
        exit(0)
    case "--models":
        Task {
            do {
                let ids = args[2] == "local" ? try await ServerRecognizer(service: .current).models() : try await CloudRecognizer(service: .current).models()
                printJSON(ids)
            } catch { printJSON(["error": error.localizedDescription]) }
            exit(0)
        }
        dispatchMain()
    case "--translate":
        Task {
            do {
                let r = try await Translator.translate(args[2], from: args.count > 3 ? args[3] : Translator.auto, to: args.count > 4 ? args[4] : Translator.auto)
                printJSON(["from": r.from, "to": r.to, "text": r.text, "seconds": r.seconds])
            } catch {
                printJSON(["error": error.localizedDescription])
            }
            exit(0)
        }
        dispatchMain()
    case "--ocr-translate":
        Task {
            do {
                let t0 = Date()
                let (read, engine) = try await TextOCR.read(URL(fileURLWithPath: args[2])), text = Chinese.fit(read)
                let ocrSeconds = Date().timeIntervalSince(t0)
                let r = try await Translator.translate(text)
                printJSON(["engine": engine, "ocrSeconds": ocrSeconds, "text": text, "from": r.from, "to": r.to,
                           "translation": r.text, "translateSeconds": r.seconds])
            } catch {
                printJSON(["error": error.localizedDescription])
            }
            PaddleRecognizer.shared.stop()
            exit(0)
        }
        dispatchMain()
    case "--transcribe":
        Task { @MainActor in
            await LiveFileTest.run(file: URL(fileURLWithPath: args[2]), locale: args.count > 3 ? args[3] : "en-US",
                                   target: args.count > 4 ? args[4] : "zh-Hant")
            exit(0)
        }
        dispatchMain()
    default:
        break
    }
}

// Thin overlay scroll bars, also with a mouse plugged in (only in Caterpret's own settings; same as Pearlite).
UserDefaults.standard.set("WhenScrolling", forKey: "AppleShowScrollBars")

let app = NSApplication.shared
L10n.applyToSystemPanels()
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
