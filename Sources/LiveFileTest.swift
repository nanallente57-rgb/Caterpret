import AVFoundation
import Speech
import Translation

/// Command-line check of the 聽聲翻譯 pipeline on an audio file: the same transcriber settings, buffers pushed
/// through BufferConverter like live audio, and the same translator.
@available(macOS 26.0, *)
@MainActor
enum LiveFileTest {
    static func run(file: URL, locale id: String, target: String) async {
        let t0 = Date()
        func out(_ o: [String: Any]) {
            var o = o; o["t"] = String(format: "%.2f", Date().timeIntervalSince(t0))
            printJSON(o)
        }
        do {
            guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: id)) else { out(["error": "unsupported \(id)"]); return }
            let tr = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults], attributeOptions: [])
            if let req = try await AssetInventory.assetInstallationRequest(supporting: [tr]) { out(["note": "downloading assets"]); try await req.downloadAndInstall() }
            let lang = SpeechLanguage.byID(id)
            var translator: CaptionTranslator?
            if lang.translationID != target {
                let st = await LanguageAvailability().status(from: .init(identifier: lang.translationID), to: .init(identifier: target))
                out(["translationStatus": "\(st)"])
                if st == .installed { translator = CaptionTranslator(from: .init(identifier: lang.translationID), to: .init(identifier: target)) }
            }
            guard let fmt = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [tr]) else { out(["error": "no format"]); return }
            out(["analyzerFormat": "\(fmt)"])
            let analyzer = SpeechAnalyzer(modules: [tr])
            let (stream, cont) = AsyncStream<AnalyzerInput>.makeStream()
            try await analyzer.prepareToAnalyze(in: fmt)
            try await analyzer.start(inputSequence: stream)
            let results = Task { @MainActor in
                var volatile = 0
                for try await r in tr.results {
                    let text = String(r.text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
                    if r.isFinal {
                        let tl = await translator?.translate(text)
                        out(["final": text, "translation": tl ?? NSNull(), "volatileUpdates": volatile])
                        volatile = 0
                    } else { volatile += 1 }
                }
            }
            let f = try AVAudioFile(forReading: file)
            let conv = BufferConverter(to: fmt)
            while f.framePosition < f.length {
                guard let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: 4800) else { break }
                try f.read(into: b)
                if let c = conv.convert(b) { cont.yield(AnalyzerInput(buffer: c)) }
            }
            cont.finish()
            try await analyzer.finalizeAndFinishThroughEndOfInput()
            _ = try await results.value
            out(["done": true])
        } catch {
            out(["error": error.localizedDescription])
        }
    }
}
