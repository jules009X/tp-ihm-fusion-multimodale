import AppKit
import Speech
import AVFoundation

final class SpeechController: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    let status = NSTextField(wrappingLabelWithString: "Initialisation")
    let transcript = NSTextField(wrappingLabelWithString: "Phrase : —")
    let semantic = NSTextField(wrappingLabelWithString: "Concepts : —")
    let logView = NSTextView(frame: NSRect(x: 0,y: 0,width: 560,height: 180))
    var button: NSButton!
    let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "fr-FR"))
    let engine = AVAudioEngine()
    var request: SFSpeechAudioBufferRecognitionRequest?
    var task: SFSpeechRecognitionTask?
    var tapped = false, wanted = false, finishing = false, ivyReady = false
    var cycle = UUID(), finalHandled = false
    var lease: String?, leaseDeadline: TimeInterval = 0
    var lastLoud: TimeInterval = 0, lastPartial: TimeInterval = 0, startedAt: TimeInterval = 0
    var hasPartial = false
    var timer: Timer?
    var bridgeInput: FileHandle?, bridgeOutput: FileHandle?
    var partialLine = Data()
    let delivery = UtteranceDelivery()
    var arguments = [String:String]()
    var fileMode: String? { arguments["--audio"] }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        var i = 1
        while i + 1 < args.count { arguments[args[i]] = args[i+1]; i += 2 }
        if let pidFile = arguments["--pid-file"] { try? String(ProcessInfo.processInfo.processIdentifier).write(toFile: pidFile, atomically: true, encoding: .utf8) }
        makeWindow(); startBridge(); updateStatus()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
    }
    func makeWindow() {
        window = NSWindow(contentRect: NSRect(x: 40,y: 60,width: 600,height: 430), styleMask: [.titled,.closable,.miniaturizable,.resizable], backing: .buffered, defer: false)
        window.title = "SpeechAgent — reconnaissance française locale"
        let stack = NSStackView(); stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        button = NSButton(title: "Activer l'écoute", target: self, action: #selector(toggle))
        stack.addArrangedSubview(button)
        for label in [status, transcript, semantic] { label.maximumNumberOfLines = 4; stack.addArrangedSubview(label); label.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true }
        let scroll = NSScrollView(); scroll.hasVerticalScroller = true; scroll.borderType = .bezelBorder
        logView.isEditable = false; logView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        logView.isVerticallyResizable = true; logView.autoresizingMask = [.width]; logView.textContainer?.widthTracksTextView = true
        scroll.documentView = logView; stack.addArrangedSubview(scroll)
        scroll.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true; scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 170).isActive = true
        let view = window.contentView!; view.addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo: view.leadingAnchor,constant: 16), stack.trailingAnchor.constraint(equalTo: view.trailingAnchor,constant: -16), stack.topAnchor.constraint(equalTo: view.topAnchor,constant: 16), stack.bottomAnchor.constraint(equalTo: view.bottomAnchor,constant: -16)])
        window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    }
    func log(_ text: String) {
        print(text); fflush(stdout)
        if let path = arguments["--log-file"] {
            if !FileManager.default.fileExists(atPath: path) { FileManager.default.createFile(atPath: path, contents: nil) }
            if let file = FileHandle(forWritingAtPath: path) { file.seekToEndOfFile(); file.write(Data((text + "\n").utf8)); try? file.close() }
        }
        logView.textStorage?.append(NSAttributedString(string: text + "\n"))
        if logView.string.count > 24000 { logView.string = String(logView.string.suffix(18000)) }
        logView.scrollToEndOfDocument(nil)
    }
    func updateStatus(_ extra: String = "") {
        let mic = AVCaptureDevice.authorizationStatus(for: .audio)
        let auth = SFSpeechRecognizer.authorizationStatus()
        let mode = recognizer?.supportsOnDeviceRecognition == true ? "fr-FR local disponible" : "fr-FR local indisponible"
        status.stringValue = "Micro : \(mic == .authorized ? "autorisé" : mic == .denied ? "refusé" : "autorisation à demander") | Speech : \(auth == .authorized ? "autorisé" : auth == .denied ? "refusé" : "à autoriser")\nÉcoute : \(lease != nil ? "suspendue pour la synthèse" : engine.isRunning ? "active" : "inactive") | \(mode)\n\(extra)"
        button.title = wanted ? "Désactiver l'écoute" : "Activer l'écoute"
        if let path = arguments["--state-file"] {
            let state: [String:Any] = ["wanted":wanted,"microphoneRunning":engine.isRunning,"suspended":lease != nil,"speechAuthorized":auth == .authorized,"microphoneAuthorized":mic == .authorized,"localSupported":recognizer?.supportsOnDeviceRecognition ?? false,"ivyReady":ivyReady]
            if let data = try? JSONSerialization.data(withJSONObject: state) { try? data.write(to: URL(fileURLWithPath:path),options:.atomic) }
        }
    }
    func startBridge() {
        guard let inputPath = arguments["--pipe-in"], let outputPath = arguments["--pipe-out"] else {
            log("Lancer SpeechAgent via multimodal/lancer.command --vocal (passerelle externe requise)"); return
        }
        // L'ouverture peut attendre le partenaire : jamais sur le thread d'interface.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let input = try FileHandle(forWritingTo: URL(fileURLWithPath: inputPath))
                let output = try FileHandle(forReadingFrom: URL(fileURLWithPath: outputPath))
                DispatchQueue.main.async {
                    guard let self = self else { return }; self.bridgeInput = input; self.bridgeOutput = output
                    output.readabilityHandler = { [weak self] handle in
                        let data = handle.availableData
                        if data.isEmpty {
                            handle.readabilityHandler = nil
                            DispatchQueue.main.async {
                                guard let self = self else { return }; self.ivyReady = false; self.wanted = false; self.stopCapture()
                                self.log("Passerelle Ivy fermee"); self.updateStatus("Ivy deconnecte")
                            }
                            return
                        }
                        DispatchQueue.main.async { self?.readBridge(data) }
                    }
                    self.log("Passerelle Java externe raccordee (tubes locaux)")
                }
            } catch { DispatchQueue.main.async { self?.log("Erreur tubes Ivy : \(error)") } }
        }
    }
    func readBridge(_ data: Data) {
        partialLine.append(data)
        while let end = partialLine.firstIndex(of: 10) {
            let line = String(decoding: partialLine[..<end], as: UTF8.self); partialLine.removeSubrange(...end)
            if line.hasPrefix("READY\t") {
                ivyReady = true; log("Ivy démarré : 239.255.0.1:2010"); updateStatus("Passerelle Ivy locale")
                if let path = fileMode { recognizeFile(path) }
            } else if line.hasPrefix("MESSAGE\tTTSAgent\t") {
                let message = String(line.dropFirst("MESSAGE\tTTSAgent\t".count))
                if let requestID = message.components(separatedBy: "Request=").last, !requestID.isEmpty {
                    if message.hasPrefix("SpeechAgent Suspend ") { suspend(requestID) }
                    else if message.hasPrefix("SpeechAgent Resume ") { resume(requestID) }
                }
            } else { log(line.replacingOccurrences(of: "\t", with: " | ")) }
        }
    }
    func send(_ message: String) {
        guard ivyReady, let pipe = bridgeInput else { log("Ivy indisponible : \(message)"); return }
        do { try pipe.write(contentsOf: Data(("SEND\t" + message + "\n").utf8)) } catch { log("Erreur écriture Ivy : \(error)") }
    }
    @objc func toggle() {
        if wanted { wanted = false; stopCapture(); updateStatus(); return }
        guard fileMode == nil else { return }
        guard ivyReady else { updateStatus("Attendre la connexion Ivy"); return }
        SFSpeechRecognizer.requestAuthorization { [weak self] auth in
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard auth == .authorized else { self.log("Autorisation Speech refusée : Réglages système > Confidentialité et sécurité > Reconnaissance vocale"); self.updateStatus(); return }
                AVCaptureDevice.requestAccess(for: .audio) { granted in DispatchQueue.main.async {
                    guard granted else { self.log("Microphone refusé : Réglages système > Confidentialité et sécurité > Microphone"); self.updateStatus(); return }
                    self.wanted = true; self.beginListening()
                } }
            }
        }
    }
    func stopCapture() {
        cycle = UUID(); engine.stop()
        if tapped { engine.inputNode.removeTap(onBus: 0); tapped = false }
        request?.endAudio(); request = nil; task?.cancel(); task = nil
        finishing = false; hasPartial = false
    }
    func beginListening() {
        guard wanted, lease == nil, fileMode == nil else { updateStatus(); return }
        guard SFSpeechRecognizer.authorizationStatus() == .authorized, AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else { wanted = false; updateStatus("Autorisations nécessaires"); return }
        guard let recognizer = recognizer, recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else { wanted = false; updateStatus("Reconnaissance locale indisponible : aucun repli réseau automatique"); return }
        stopCapture(); cycle = UUID(); let id = cycle; finalHandled = false
        let req = SFSpeechAudioBufferRecognitionRequest(); req.requiresOnDeviceRecognition = true
        req.shouldReportPartialResults = true; req.taskHint = .confirmation
        req.contextualStrings = ["créer", "déplacer", "cercle", "rectangle", "carré", "triangle", "losange", "rouge", "vert", "bleu", "ici", "cet objet", "cette forme", "de cette couleur", "valider", "annuler"]
        request = req; let input = engine.inputNode; let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { wanted = false; updateStatus("Aucune entrée audio utilisable"); return }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            req.append(buffer)
            if let values = buffer.floatChannelData?[0] {
                var power: Float = 0; let n = Int(buffer.frameLength)
                if n > 0 { for i in 0..<n { power += values[i] * values[i] } }
                if n > 0 && sqrt(power / Float(n)) > 0.012 {
                    DispatchQueue.main.async { if self?.cycle == id { self?.lastLoud = Date.timeIntervalSinceReferenceDate } }
                }
            }
        }
        tapped = true; startedAt = Date.timeIntervalSinceReferenceDate; lastLoud = startedAt; lastPartial = startedAt; hasPartial = false
        task = recognizer.recognitionTask(with: req) { [weak self] result, error in DispatchQueue.main.async {
            guard let self = self, self.cycle == id, self.lease == nil else { return }
            if let result = result {
                self.transcript.stringValue = "Phrase : " + result.bestTranscription.formattedString
                if !result.isFinal { self.hasPartial = true; self.lastPartial = Date.timeIntervalSinceReferenceDate }
                if result.isFinal && !self.finalHandled {
                    self.finalHandled = true; self.deliver(result, id: id); self.restartSoon(); return
                }
            }
            if let error = error { self.log("Erreur Speech : \(error.localizedDescription)"); self.restartSoon() }
        } }
        do { engine.prepare(); try engine.start(); updateStatus("Écoute continue. Faire une courte pause entre deux paroles.") }
        catch { wanted = false; stopCapture(); log("Erreur microphone : \(error)"); updateStatus() }
    }
    func finishUtterance() {
        guard !finishing else { return }; finishing = true; startedAt = Date.timeIntervalSinceReferenceDate
        engine.stop(); if tapped { engine.inputNode.removeTap(onBus: 0); tapped = false }
        request?.endAudio(); updateStatus("Fin de phrase : attente du résultat final")
    }
    func restartSoon() {
        stopCapture(); updateStatus()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self = self, self.wanted, self.lease == nil, !self.engine.isRunning else { return }; self.beginListening()
        }
    }
    func deliver(_ result: SFSpeechRecognitionResult, id: UUID) {
        guard lease == nil else { return }
        let text = result.bestTranscription.formattedString
        do {
            let concepts = try FrenchGrammar.parse(text); semantic.stringValue = "Concepts : " + concepts.joined(separator: " ")
            let segments = result.bestTranscription.segments.map { ($0.confidence, $0.duration) }
            if let message = try delivery.message(id: id, text: text, confidences: segments) {
                log("FINAL : \(text)"); log("Confiance : moyenne des segments Apple (pas un score inventé)"); send(message)
            }
        } catch { semantic.stringValue = "Concepts : refus"; log("Phrase ignorée : \(error)") }
    }
    func suspend(_ requestID: String) {
        lease = requestID; leaseDeadline = Date.timeIntervalSinceReferenceDate + 45
        stopCapture(); updateStatus(); log("Micro suspendu avant TTS : \(requestID)")
        send("SpeechAgent Suspended Request=" + requestID)
    }
    func resume(_ requestID: String) {
        guard lease == requestID else { return }; lease = nil
        send("SpeechAgent Resumed Request=" + requestID); log("Fin TTS : reprise selon le bouton d'écoute")
        if wanted { beginListening() } else { updateStatus() }
    }
    func tick() {
        let now = Date.timeIntervalSinceReferenceDate
        if let id = lease, now >= leaseDeadline { log("Fin de suspension de sécurité après 45 s sans reprise"); resume(id); return }
        guard wanted, lease == nil, fileMode == nil else { return }
        if finishing { if now - startedAt > 4 { log("Aucun résultat final après fin de phrase"); restartSoon() }; return }
        if hasPartial && now - lastLoud > 0.8 && now - lastPartial > 0.8 { finishUtterance() }
        else if now - startedAt > 50 { if hasPartial { finishUtterance() } else { restartSoon() } }
    }
    func recognizeFile(_ path: String) {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else { log("AUDIO_TEST non exécuté : autorisation Speech nécessaire"); return }
        guard let recognizer = recognizer, recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else { log("AUDIO_TEST local indisponible"); return }
        cycle = UUID(); let id = cycle; finalHandled = false
        let req = SFSpeechURLRecognitionRequest(url: URL(fileURLWithPath: path)); req.requiresOnDeviceRecognition = true; req.shouldReportPartialResults = false
        log("AUDIO_TEST fichier enregistré, microphone inactif : " + path)
        task = recognizer.recognitionTask(with: req) { [weak self] result, error in DispatchQueue.main.async {
            guard let self = self, self.cycle == id else { return }
            if let result = result, result.isFinal, !self.finalHandled { self.finalHandled = true; self.deliver(result,id: id); self.log("AUDIO_TEST terminé") }
            if let error = error { self.log("AUDIO_TEST erreur : \(error)") }
        } }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { wanted = false; stopCapture(); timer?.invalidate(); try? bridgeInput?.close(); bridgeOutput?.readabilityHandler = nil; try? bridgeOutput?.close() }
}

// Mode texte pour tests unitaires : aucun microphone, aucune emission Ivy.
@main enum SpeechMain {
    static func main() {
        if let index = CommandLine.arguments.firstIndex(of: "--parse"), index + 1 < CommandLine.arguments.count {
            do { print(try FrenchGrammar.parse(CommandLine.arguments[index+1]).joined(separator: " ")) }
            catch { fputs("\(error)\n",stderr); exit(2) }
        } else {
            let application = NSApplication.shared; let controller = SpeechController()
            application.setActivationPolicy(.regular); application.delegate = controller
            withExtendedLifetime(controller) { application.run() }
        }
    }
}
