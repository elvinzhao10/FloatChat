import AppKit
import AVFoundation
import WebKit

#if DEBUG
import SwiftUI

extension FloatChatController {
    static func runAudioSelfTest() -> Bool {
        _ = NSApplication.shared
        print("Checking mixed audio levels and M4A encoding")
        guard runAudioMixSelfTest(interleaved: false), runAudioMixSelfTest(interleaved: true),
              runAudioMixSelfTest(interleaved: false, systemAudible: false) else { return false }

        print("Checking that the website receives mixed audio and stops its sharing session")
        guard runWebsiteAudioSelfTest() else { return false }

        print("Checking hidden dictation preview isolates new text from the existing draft")
        let view = WKWebView(frame: NSRect(x: 0, y: 0, width: 420, height: 560))
        let url = URL(string: "https://chatgpt.com/c/preview-fixture")!
        view.loadHTMLString("<textarea id='prompt-textarea'>local draft</textarea>", baseURL: url)
        func wait(_ condition: () -> Bool) -> Bool {
            let deadline = Date.now.addingTimeInterval(3)
            while !condition(), Date.now < deadline {
                RunLoop.current.run(until: Date.now.addingTimeInterval(0.025))
            }
            return condition()
        }
        var loaded = false
        guard wait({ view.url == url && !view.isLoading }) else { return false }
        view.evaluateJavaScript("document.querySelector('textarea').value") { value, _ in
            loaded = value as? String == "local draft"
        }
        guard wait({ loaded }) else { return false }
        let preview = DictationPreview()
        let recorder = MeetingRecorder()
        defer {
            preview.clear()
            recorder.updateIndicator(near: nil, action: nil)
        }
        view.evaluateJavaScript("document.querySelector('textarea').hidden = true", completionHandler: nil)
        preview.captureStarted(in: view)
        var action = MeetingRecorder.IndicatorAction.reopenWebsite
        func refresh() {
            recorder.updateIndicator(near: nil, action: action, offersPreview: true, preview: preview.presentation,
                                     onWebsitePress: { _ = preview.toggle(in: view) })
        }
        preview.startWhileHidden(view, onChange: refresh)
        refresh()
        guard let content = NSApp.windows.compactMap({ $0.contentView as? RecordingIndicatorContent }).first,
              let window = content.window, let dot = content.dotFrame else { return false }
        guard recordingIndicatorRendersRed(content.ball) else {
            print("Recording indicator did not render a red center and soft falloff")
            return false
        }
        guard preview.presentation == nil, content.ball.accessibilityPerformPress(),
              window.frame.width > dot.width, content.dotFrame == dot else {
            print("Opening the transcript shifted the dot or failed to expand the window")
            return false
        }
        preview.updateCaption("live spoken words")
        guard preview.presentation == .init(text: "live spoken words", isExcerpt: true) else { return false }
        preview.captureEnded(in: view)
        action = .websiteTranscript
        refresh()
        guard content.window === window, window.frame.width > dot.width,
              preview.presentation?.text == "live spoken words" else { return false }
        view.evaluateJavaScript("""
            const old = document.querySelector('textarea');
            const field = old.cloneNode();
            old.replaceWith(field);
            field.hidden = false;
            field.value = 'local spoken words draft';
            """, completionHandler: nil)
        func excerpt() -> String? { preview.presentation.flatMap { $0.isExcerpt ? $0.text : nil } }
        guard wait({ excerpt() == "spoken words" }) else { return false }
        guard content.ball.accessibilityPerformPress(), preview.presentation == nil, window.frame == dot,
              content.ball.accessibilityPerformPress(), excerpt() == "spoken words", content.dotFrame == dot else { return false }
        view.evaluateJavaScript("document.querySelector('textarea').value = 'replacement draft'", completionHandler: nil)
        guard wait({ excerpt() == "live spoken words" }) else { return false }
        view.evaluateJavaScript("document.querySelector('textarea').value = 'local draft another utterance'", completionHandler: nil)
        guard wait({ excerpt() == "another utterance" }) else { return false }
        preview.pause()
        guard preview.presentation == nil, preview.canWatch(view) else { return false }
        preview.clear(in: view)
        guard !preview.canWatch(view) else { return false }
        print("Audio and dictation preview checks passed")
        return true
    }

    private static func recordingIndicatorRendersRed(_ ball: ActivityBall) -> Bool {
        let size = Int(ActivityBall.recordingSize)
        guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue),
              let layer = ball.layer, let bytes = context.data?.assumingMemoryBound(to: UInt8.self) else { return false }
        layer.render(in: context)
        let center = (size / 2 * size + size / 2) * 4
        let glow = center + 8 * 4
        let edge = center + 12 * 4
        return bytes[center] > 180 && bytes[center + 1] < 100
            && bytes[glow] > bytes[edge] && bytes[glow] > bytes[glow + 1]
    }

    private static func runAudioMixSelfTest(interleaved: Bool, systemAudible: Bool = true) -> Bool {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        defer { try? FileManager.default.removeItem(at: url) }
        let sampleRate = 32_000.0
        let frames: AVAudioFrameCount = 16_000
        guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate,
                                         channels: 2, interleaved: interleaved),
              let input = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let channels = input.floatChannelData else { return false }
        input.frameLength = frames
        let frequencies = [440.0, 1_070.0]
        for (channel, frequency) in frequencies.enumerated() {
            for index in 0..<Int(frames) {
                let gain = channel == 0 || systemAudible ? 0.2 : 0
                let sample = Float(gain * sin(2 * .pi * frequency * Double(index) / sampleRate))
                if interleaved { channels[0][index * 2 + channel] = sample }
                else { channels[channel][index] = sample }
            }
        }
        do {
            let writer = try MixedAudioWriter(url: url, sampleRate: sampleRate, microphoneChannels: 1)
            writer.write(input.audioBufferList)
            let measured = writer.audioLevel
            guard measured > (systemAudible ? 0.13 : 0.08),
                  measured < (systemAudible ? 0.15 : 0.11), writer.audioLevel == 0 else {
                writer.close()
                return false
            }
            writer.close()
            let file = try AVAudioFile(forReading: url)
            guard !writer.failed, writer.heardSystemAudio == systemAudible, file.processingFormat.channelCount == 1,
                  let output = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames) else { return false }
            try file.read(into: output)
            guard let mixed = output.floatChannelData?[0], output.frameLength >= frames / 2 else { return false }
            let length = Int(output.frameLength)
            return frequencies.enumerated().allSatisfy { channel, frequency in
                var sine = 0.0
                var cosine = 0.0
                for index in 0..<length {
                    let phase = 2 * Double.pi * frequency * Double(index) / sampleRate
                    sine += Double(mixed[index]) * sin(phase)
                    cosine += Double(mixed[index]) * cos(phase)
                }
                let level = hypot(sine, cosine) / Double(length)
                return channel == 0 || systemAudible ? level > 0.04 : level < 0.015
            }
        } catch {
            print("Audio mix test failed: \(error)")
            return false
        }
    }

    private final class AudioRelayFixture: NSObject, WKScriptMessageHandlerWithReply {
        var stopped = false
        private var offset = 0

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                                   replyHandler: @escaping @MainActor (Any?, String?) -> Void) {
            let body = message.body as? [String: String]
            switch body?["action"] {
            case "start":
                replyHandler(["token": "fixture", "sampleRate": 48_000], nil)
            case "pull" where body?["token"] == "fixture":
                let samples = (offset..<(offset + 4560)).map { Float(sin(Double($0) * .pi / 50)) * 0.3 }
                offset += 4560
                replyHandler(samples.withUnsafeBytes { Data($0).base64EncodedString() }, nil)
            case "stop" where body?["token"] == "fixture":
                stopped = true
                replyHandler(true, nil)
            default:
                replyHandler(nil, "Unexpected request")
            }
        }
    }

    private static func runWebsiteAudioSelfTest() -> Bool {
        guard WebsiteAudioRelay.supports(URL(string: "https://chatgpt.com/c/fixture")),
              WebsiteAudioRelay.supports(URL(string: "https://claude.ai/new")),
              !WebsiteAudioRelay.supports(URL(string: "http://chatgpt.com/c/fixture")),
              !WebsiteAudioRelay.supports(URL(string: "https://chatgpt.com:8080/c/fixture")),
              nativeWebsiteCaptureDecision(.microphone, fromTrustedPage: true) == .deny,
              nativeWebsiteCaptureDecision(.cameraAndMicrophone, fromTrustedPage: true) == .deny,
              nativeWebsiteCaptureDecision(.camera, fromTrustedPage: false) == .deny,
              nativeWebsiteCaptureDecision(.camera, fromTrustedPage: true) == .prompt else { return false }

        let fixture = AudioRelayFixture()
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.mediaTypesRequiringUserActionForPlayback = .all
        config.userContentController.addScriptMessageHandler(fixture, contentWorld: .page, name: WebsiteAudioRelay.handler)
        let fixtureSetup = """
            globalThis.floatChatWebsiteAudioEnabled = true;
            globalThis.rawMicrophoneCalls = 0;
            navigator.mediaDevices.getUserMedia = async () => {
                globalThis.rawMicrophoneCalls++;
                throw new Error('The real microphone should never be called');
            };
            """
        config.userContentController.addUserScript(WKUserScript(source: fixtureSetup + WebsiteAudioRelay.script,
                                                               injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let view = WKWebView(frame: .zero, configuration: config)
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 300, height: 150),
                            styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentView = view
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        defer { panel.orderOut(nil) }
        view.loadHTMLString("<button style='position:fixed;inset:0'>Local website microphone fixture</button>", baseURL: URL(string: "https://chatgpt.com/c/fixture"))
        let loadDeadline = Date.now.addingTimeInterval(4)
        while view.isLoading && Date.now < loadDeadline { RunLoop.current.run(until: Date.now.addingTimeInterval(0.04)) }
        var result: Bool?
        view.callAsyncJavaScript("""
            const button = document.querySelector('button');
            globalThis.fixturePhase = 'Waiting for click';
            return await new Promise((resolve, reject) => {
              button.addEventListener('click', () => run().then(resolve, reject), {once: true});
            });
            async function run() {
            const context = new AudioContext();
            const resumed = context.resume();
            await new Promise(resolve => setTimeout(resolve, 200));
            globalThis.fixturePhase = 'Getting microphone, activation: ' + navigator.userActivation.isActive;
            const stream = await navigator.mediaDevices.getUserMedia({audio: true});
            await resumed;
            globalThis.fixturePhase = 'Recording track';
            const source = context.createMediaStreamSource(stream);
            const analyser = context.createAnalyser();
            const silent = context.createGain();
            silent.gain.value = 0;
            source.connect(analyser).connect(silent).connect(context.destination);
            const recorder = new MediaRecorder(stream);
            const recorded = new Promise(resolve => recorder.addEventListener('dataavailable', event => resolve(event.data.size), {once: true}));
            recorder.start();
            await new Promise(resolve => setTimeout(resolve, 550));
            const samples = new Float32Array(analyser.fftSize);
            analyser.getFloatTimeDomainData(samples);
            recorder.stop();
            const size = await recorded;
            stream.getTracks().forEach(track => track.stop());
            await context.close();
            globalThis.fixturePhase = 'Recorded ' + size + ' bytes, signal: ' + samples.some(sample => Math.abs(sample) > 0.05);
            globalThis.floatChatWebsiteAudioEnabled = false;
            let denied = false;
            try { await navigator.mediaDevices.getUserMedia({audio: true}); }
            catch (_) { denied = true; }
            return denied && globalThis.rawMicrophoneCalls === 0 &&
                size > 0 && samples.some(sample => Math.abs(sample) > 0.05);
            }
            """, arguments: [:], in: nil, in: .page) { answer in
                switch answer {
                case .success(let value): result = value as? Bool ?? false
                case .failure(let error):
                    print("Website audio fixture failed: \(error.localizedDescription)")
                    result = false
                }
            }
        var ready = false
        view.evaluateJavaScript("globalThis.fixturePhase === 'Waiting for click'") { value, _ in
            ready = value as? Bool == true
        }
        let readyDeadline = Date.now.addingTimeInterval(3)
        while !ready && Date.now < readyDeadline { RunLoop.current.run(until: Date.now.addingTimeInterval(0.04)) }
        guard ready else { print("Audio fixture listener was not ready"); return false }
        let point = NSPoint(x: 150, y: 60)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                  windowNumber: panel.windowNumber, context: nil, eventNumber: 0,
                                                  clickCount: 1, pressure: 1) else { return false }
            panel.sendEvent(event)
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.05))
        }
        let deadline = Date.now.addingTimeInterval(8)
        while result == nil && Date.now < deadline { RunLoop.current.run(until: Date.now.addingTimeInterval(0.04)) }
        RunLoop.current.run(until: Date.now.addingTimeInterval(0.15))
        if result != true || !fixture.stopped {
            var phase: String?
            view.evaluateJavaScript("globalThis.fixturePhase ?? 'not started'") { value, _ in phase = value as? String }
            let logDeadline = Date.now.addingTimeInterval(1)
            while phase == nil && Date.now < logDeadline { RunLoop.current.run(until: Date.now.addingTimeInterval(0.04)) }
            print("Website audio fixture: \(phase ?? "no response"), stop received: \(fixture.stopped)")
        }
        return result == true && fixture.stopped
    }

    private final class DictationTestPage: WKWebView {
        private var simulatedCapture: WKMediaCaptureState = .none
        override var microphoneCaptureState: WKMediaCaptureState { simulatedCapture }

        func simulateCapture(_ state: WKMediaCaptureState) {
            willChangeValue(forKey: "microphoneCaptureState")
            simulatedCapture = state
            didChangeValue(forKey: "microphoneCaptureState")
        }

        override func setMicrophoneCaptureState(_ state: WKMediaCaptureState, completionHandler: (@MainActor () -> Void)? = nil) {
            simulateCapture(state)
            completionHandler?()
        }
    }

    // Opt-in only. The regular suite must never replace the user's system clipboard.
    private static func checkEditKeys(_ panel: FloatChatPanel, _ original: WKWebView, _ other: WKWebView,
                                      _ controller: FloatChatController, _ first: Int) -> Bool {
        let board = NSPasteboard.general
        let previous = board.changeCount
        var saved: [NSPasteboardItem] = []
        for item in board.pasteboardItems ?? [] {
            let copy = NSPasteboardItem()
            for type in item.types {
                guard let bytes = item.data(forType: type), copy.setData(bytes, forType: type) else { return false }
            }
            saved.append(copy)
        }
        guard previous == board.changeCount else { return false }
        let sample = "FloatChat 测试 🍎"
        var testChange: Int?
        defer {
            if board.changeCount == testChange || board.string(forType: .string) == sample {
                board.clearContents()
                if !saved.isEmpty { board.writeObjects(saved) }
            }
        }
        func key(_ letter: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags = .command) {
            guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil,
                characters: letter, charactersIgnoringModifiers: letter, isARepeat: false, keyCode: code) else { return }
            let handled = panel.performKeyEquivalent(with: event)
            if !handled { panel.sendEvent(event) }
            RunLoop.current.run(until: .now.addingTimeInterval(0.15))
        }
        func matches(_ view: WKWebView, _ script: String) -> Bool {
            var result: Bool?
            view.evaluateJavaScript(script) { value, _ in result = value as? Bool ?? false }
            let limit = Date.now.addingTimeInterval(2)
            while result == nil && Date.now < limit { RunLoop.current.run(until: .now.addingTimeInterval(0.02)) }
            return result == true
        }
        print("Checking WebKit copy, paste, cut and paste without formatting")
        guard matches(original, "document.querySelector('#answer').textContent = '\(sample)'; getSelection().selectAllChildren(document.querySelector('#answer')); true") else { return false }
        key("c", 8)
        guard board.string(forType: .string) == sample else { print("WebKit copy failed"); return false }
        controller.selectProvider(1)
        guard matches(other, "document.querySelector('#draft').select(); true") else { return false }
        key("v", 9)
        guard matches(other, "document.querySelector('#draft').value === '\(sample)'") else { print("WebKit paste failed"); return false }
        key("a", 0)
        key("x", 7)
        guard matches(other, "document.querySelector('#draft').value === ''"), board.string(forType: .string) == sample else { print("WebKit cut failed"); return false }
        key("v", 9, [.command, .shift, .option])
        guard matches(other, "document.querySelector('#draft').value === '\(sample)'") else { print("Plain paste failed"); return false }
        guard matches(other, """
            document.querySelector('#draft').blur();
            document.querySelector('#draft').hidden = true;
            const rich = document.createElement('div');
            rich.contentEditable = 'true';
            rich.setAttribute('role','textbox');
            rich.id = 'rich';
            document.body.append(rich);
            true
            """) else { return false }
        controller.focusSelectedPage()
        guard matches(other, "document.activeElement.id === 'rich'") else { print("Visible editor not focused"); return false }
        key("v", 9)
        guard matches(other, "document.querySelector('#rich').textContent === '\(sample)'") else { print("Rich paste failed"); return false }
        guard matches(other, """
            window.pastedTypes = [];
            window.readPaste = event => {
                window.pastedTypes.push(Array.from(event.clipboardData.files, f => f.type).join(',') || 'none');
                event.preventDefault();
            };
            document.addEventListener('paste', window.readPaste);
            true
            """) else { return false }
        let png = NSImage(size: NSSize(width: 24, height: 24), flipped: false) { rect in
            NSColor.blue.setFill(); rect.fill(); return true
        }
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        do { try Data(sample.utf8).write(to: temp) } catch { return false }
        defer { try? FileManager.default.removeItem(at: temp) }
        board.clearContents()
        board.writeObjects([png])
        testChange = board.changeCount
        key("v", 9)
        guard matches(other, "pastedTypes[0]?.startsWith('image/') === true") else { print("Image paste failed"); return false }
        board.clearContents()
        board.writeObjects([temp as NSURL])
        testChange = board.changeCount
        key("v", 9)
        guard matches(other, "pastedTypes.length === 2 && pastedTypes[1] === 'text/plain'") else { print("File paste failed"); return false }
        RunLoop.current.run(until: .now.addingTimeInterval(0.7))
        guard let shelf = controller.shelf, shelf.isHidden else { print("Duplicate paste fallback"); return false }
        guard matches(other, "document.removeEventListener('paste',window.readPaste); document.querySelector('#rich').blur();true") else { return false }
        key("v", 9)
        RunLoop.current.run(until: .now.addingTimeInterval(0.7))
        guard shelf.files == [temp] else { print("Unhandled file missing from shelf"); return false }
        shelf.clear()
        board.clearContents()
        board.writeObjects([png])
        testChange = board.changeCount
        key("v", 9)
        RunLoop.current.run(until: .now.addingTimeInterval(0.7))
        guard let image = shelf.files.first, NSImage(contentsOf: image) != nil else { print("Unhandled image missing from shelf"); return false }
        shelf.clear()
        guard !FileManager.default.fileExists(atPath: image.path) else { print("Image cleanup failed"); return false }
        controller.toggleChatOverview()
        key("v", 9)
        guard controller.overviewPage == nil, panel.keyboardPage === other, shelf.files.count == 1,
              matches(other, "pastedTypes.length === 2") else { print("Overview paste failed"); return false }
        shelf.clear()
        _ = matches(other, "document.querySelector('#rich').remove();document.querySelector('#draft').hidden=false;true")
        controller.selectProvider(first)
        print("WebKit edit keys passed")
        return true
    }

    static func runPanelSelfTest() -> Bool {
        _ = NSApplication.shared
        EditMenu.install()
        let suite = "dev.quickchat.omni.panel-tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let downloadDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do { try FileManager.default.createDirectory(at: downloadDirectory, withIntermediateDirectories: false) }
        catch { return false }
        defer { try? FileManager.default.removeItem(at: downloadDirectory) }
        let controller = FloatChatController(preferences: defaults, downloadDirectory: downloadDirectory)
        let panel = controller.makePanel()
        guard let stack = controller.contentStack else { return false }
        defer {
            controller.tearDown()
            defaults.removePersistentDomain(forName: suite)
        }

        print("Checking marked text")
        let composer = NSTextView()
        composer.isRichText = false
        stack.addArrangedSubview(composer)
        var dismissals = 0
        panel.onCancel = { dismissals += 1 }
        guard panel.makeFirstResponder(composer) else { return false }
        composer.setMarkedText("ni", selectedRange: NSRange(location: 2, length: 0),
                               replacementRange: NSRange(location: NSNotFound, length: 0))
        guard composer.hasMarkedText() else { return false }
        panel.cancelOperation(nil)
        guard dismissals == 0 else { return false }
        composer.unmarkText()
        panel.cancelOperation(nil)
        guard dismissals == 1 else { return false }

        print("Checking copy and paste")
        let draft = "FloatChat 测试"
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        composer.string = draft
        composer.setSelectedRange(NSRange(location: 0, length: draft.utf16.count))
        guard composer.writeSelection(to: pasteboard, types: composer.writablePasteboardTypes),
              pasteboard.string(forType: .string) == draft else {
            print("Copy did not write the selection")
            return false
        }
        composer.string = ""
        composer.setSelectedRange(NSRange(location: 0, length: 0))
        guard composer.readSelection(from: pasteboard), composer.string == draft else {
            print("Paste did not restore the selection")
            return false
        }
        stack.removeArrangedSubview(composer)
        composer.removeFromSuperview()

        print("Checking WebKit setup")
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        controller.configureScripts(config.userContentController)
        let original = ShelfWebView(frame: .zero, configuration: config)
        original.shelf = controller.shelf
        let alternate = ShelfWebView(frame: .zero, configuration: config)
        alternate.shelf = controller.shelf
        defaults.set(true, forKey: "glassEnabled")
        controller.applySurfaceAppearance()
        guard let legacyAlpha = stack.layer?.backgroundColor?.alpha,
              abs(legacyAlpha - 0.6) < 0.001, stack.alphaValue == 1, original.alphaValue == 1 else { return false }
        controller.setPanelTranslucency(32)
        guard let sliderAlpha = stack.layer?.backgroundColor?.alpha, abs(sliderAlpha - 0.2) < 0.001 else { return false }
        controller.setPanelTranslucency(0)
        guard stack.layer?.backgroundColor?.alpha == 1, stack.alphaValue == 1 else { return false }
        let first = controller.selectedIndex
        let firstKey = controller.providers[first].key
        let secondKey = controller.providers[1].key
        controller.parkedPages[firstKey] = ParkedPage(view: original, parkedAt: .now, isPinned: false)
        controller.parkedPages[secondKey] = ParkedPage(view: alternate, parkedAt: .now, isPinned: false)
        panel.makeKeyAndOrderFront(nil)
        controller.attachSelectedPage()
        guard controller.webView === original, panel.isVisible else { return false }

        print("Checking fixture load")
        let fixture = "<form onsubmit='sent++; return false'><textarea id='draft'></textarea><button>Send</button></form><script>let sent = 0;</script>"
        original.loadHTMLString(fixture, baseURL: URL(string: "https://chatgpt.com/"))
        alternate.loadHTMLString(fixture, baseURL: nil)
        func evaluate(_ script: String, in page: WKWebView, world: WKContentWorld = .page) -> String? {
            var result: String?
            var done = false
            page.evaluateJavaScript(script, in: nil, in: world) { outcome in
                if case .success(let value) = outcome { result = value as? String }
                done = true
            }
            let deadline = Date.now.addingTimeInterval(5)
            while !done && Date.now < deadline { RunLoop.current.run(until: Date.now.addingTimeInterval(0.05)) }
            return result
        }
        let deadline = Date.now.addingTimeInterval(10)
        while (original.isLoading || alternate.isLoading) && Date.now < deadline {
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.05))
        }
        let value = "document.querySelector('#draft').value + ':' + sent"
        func typeTestKey() -> Bool {
            guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: panel.windowNumber, context: nil, characters: "q", charactersIgnoringModifiers: "q",
                isARepeat: false, keyCode: 12) else { return false }
            panel.sendEvent(event)
            return true
        }
        func waitForValue(_ expected: String, in page: WKWebView, script: String? = nil) -> Bool {
            let deadline = Date.now.addingTimeInterval(6)
            repeat {
                if evaluate(script ?? value, in: page) == expected { return true }
                RunLoop.current.run(until: Date.now.addingTimeInterval(0.05))
            } while Date.now < deadline
            print("WebKit value mismatch: expected \(expected), observed \(evaluate(script ?? value, in: page) ?? "unavailable")")
            return false
        }
        controller.focusSelectedPage()
        let writingPreferences = """
            const field = document.querySelector('#draft');
            field.focus();
            ['autocorrect', 'autocapitalize', 'writingsuggestions'].map(name => field.getAttribute(name)).join(':')
            """
        guard waitForValue("off:off:false", in: original, script: writingPreferences) else { return false }
        guard evaluate("document.querySelector('#draft').value = '测试草稿'", in: original) == "测试草稿" else { return false }
        controller.selectProvider(1)
        guard controller.webView === alternate,
              typeTestKey(), waitForValue("q:0", in: alternate),
              evaluate(value, in: original) == "测试草稿:0" else { return false }
        print("Checking keyboard delivery after switching back")
        controller.selectProvider(first)
        guard controller.webView === original,
              typeTestKey(), waitForValue("测试草稿q:0", in: original),
              evaluate(value, in: alternate) == "q:0" else { return false }

        print("Checking tab cycling and focus on a retained page")
        let cycle: [(NSEvent.ModifierFlags, WKWebView)] = [(.control, alternate), ([.control, .shift], original)]
        for (flags, target) in cycle {
            guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                windowNumber: panel.windowNumber, context: nil, characters: "\t", charactersIgnoringModifiers: "\t",
                isARepeat: false, keyCode: 48) else { return false }
            panel.sendEvent(event)
            guard controller.webView === target else { return false }
        }
        print("Checking answer selection after returning from Chat Overview")
        let selectAnswer = """
            (() => {
              document.querySelector('#draft').blur();
              const answer = document.createElement('p');
              answer.id = 'answer';
              answer.textContent = 'Answer 测试';
              document.body.append(answer);
              getSelection().selectAllChildren(answer);
              return getSelection().toString();
            })()
            """
        guard evaluate(selectAnswer, in: original) == "Answer 测试" else { return false }
        controller.toggleChatOverview()
        controller.toggleChatOverview()
        let afterOverview = evaluate("getSelection().toString()", in: original) == "Answer 测试"
        controller.selectProvider(1)
        controller.selectProvider(first)
        let retained = afterOverview && evaluate("getSelection().toString()", in: original) == "Answer 测试"
        guard retained else { print("Reply selection lost during overview or tab switching"); return false }
        if ProcessInfo.processInfo.environment["FLOATCHAT_TEST_EDIT_KEYS"] == "1" {
            guard checkEditKeys(panel, original, alternate, controller, first) else { return false }
        }
        guard retained else { return false }
        _ = evaluate("document.querySelector('#answer').remove();document.querySelector('#draft').focus();'ready'", in: original)

        print("Checking translucency after a client-side conversation layout change")
        if original.responds(to: NSSelectorFromString("_setDrawsBackground:")) {
            controller.setPanelTranslucency(32)
            let layout = """
                <main id="canvas" style="position:fixed;inset:0;background-color:rgb(20,30,40);background-image:linear-gradient(#141e28,#28323c)">
                  <h1>New chat</h1><section><p id="stream"></p></section>
                </main>
                <footer id="foot" style="position:fixed;inset:auto 0 0;height:105px;background-color:rgb(45,50,55)">
                  <textarea id="composer" style="display:block;margin:6px auto;width:90%;background-color:rgb(60,65,70)">Sample</textarea>
                </footer>
                """
            let encodedLayout = String(decoding: try! JSONEncoder().encode(layout), as: UTF8.self)
            let background = """
                ['#canvas', '#foot', '#composer'].map(selector => getComputedStyle(document.querySelector(selector)).backgroundColor)
                    .concat(getComputedStyle(document.querySelector('#composer')).opacity).join(':')
                """
            let translucent = "rgba(0, 0, 0, 0):rgba(0, 0, 0, 0):rgb(60, 65, 70):1"
            guard evaluate("document.body.insertAdjacentHTML('beforeend', \(encodedLayout)); 'done'", in: original) == "done",
                  waitForValue(translucent, in: original, script: background) else { return false }

            guard evaluate("getComputedStyle(document.querySelector('#canvas')).backgroundImage", in: original) == "none" else { return false }
            let replacement = """
                document.querySelector('#canvas').remove();
                document.querySelector('#foot').remove();
                document.body.insertAdjacentHTML('beforeend', \(encodedLayout));
                'done'
                """
            guard evaluate(replacement, in: original) == "done",
                  waitForValue(translucent, in: original, script: background) else { return false }

            print("Checking a Claude-style inset composer backdrop")
            let insetLayout = """
                const footer = document.querySelector('#foot');
                footer.style.inset = 'auto 8px 8px';
                footer.innerHTML = '<div id="card" style="position:absolute;inset:0;background:rgb(50,55,60);border-radius:14px">'
                    + footer.innerHTML + '</div>';
                'done'
                """
            let insetBackground = "getComputedStyle(document.querySelector('#card')).backgroundColor + ':' + (" + background + ")"
            guard evaluate(insetLayout, in: original) == "done",
                  waitForValue("rgb(50, 55, 60):" + translucent, in: original, script: insetBackground)
                  else { return false }

            print("Checking a composer backing strip above the bottom edge")
            let backing = """
                const strip = document.querySelector('#foot');
                strip.style.inset = 'auto 8px 60px';
                strip.style.backgroundImage = 'linear-gradient(#111, #222)';
                document.querySelector('#composer').id = 'prompt-textarea';
                'ready'
                """
            let backingPaint = """
                [getComputedStyle(document.querySelector('#foot')).backgroundImage,
                 getComputedStyle(document.querySelector('#card')).backgroundColor,
                 getComputedStyle(document.querySelector('#prompt-textarea')).opacity].join(':')
                """
            guard evaluate(backing, in: original) == "ready",
                  waitForValue("none:rgb(50, 55, 60):1", in: original, script: backingPaint),
                  evaluate("document.querySelector('#prompt-textarea').id = 'composer'; document.querySelector('#foot').style.inset = 'auto 8px 8px'; 'reset'", in: original) == "reset"
                  else { return false }

            print("Checking ChatGPT's non-hit-testable composer backdrop")
            let footerPaint = """
                <style>
                  [data-thread-scroll-footer] { background: rgb(17,17,17); }
                  [data-thread-scroll-footer]::after {
                    content: ''; position: absolute; inset: 0; pointer-events: none;
                    background-image: linear-gradient(transparent, rgb(17,17,17));
                  }
                </style>
                <div data-thread-scroll-footer=""
                     style="position:fixed;inset:auto 0 0;height:44px;pointer-events:none"></div>
                """
            let encodedFooterPaint = String(decoding: try! JSONEncoder().encode(footerPaint), as: UTF8.self)
            let paintStyle = """
                (() => {
                    const footer = document.querySelector('[data-thread-scroll-footer]');
                    return [getComputedStyle(footer).backgroundColor, getComputedStyle(footer, '::after').backgroundImage].join(':');
                })()
                """
            guard evaluate("document.body.insertAdjacentHTML('beforeend', \(encodedFooterPaint)); 'done'", in: original) == "done",
                  waitForValue("rgba(0, 0, 0, 0):none", in: original, script: paintStyle),
                  evaluate(insetBackground, in: original) == "rgb(50, 55, 60):" + translucent
                  else { return false }

            print("Checking a drawer over a split page")
            let paneMarkup = """
                <nav id="rail" style="position:fixed;inset:0 auto 0 0;width:10%;background:#222"></nav>
                <aside id="drawer" style="position:fixed;inset:0 auto 0 10%;width:45%;background-color:rgb(30,40,50)">
                    <button style="background-color:rgb(60,65,70)">New chat</button>
                </aside>
                <section id="mainPane" style="position:fixed;inset:0 0 0 45%;background-color:rgb(35,45,55)"></section>
                """
            let encodedPanes = String(decoding: try! JSONEncoder().encode(paneMarkup), as: UTF8.self)
            let paneStyle = """
                [getComputedStyle(document.querySelector('#drawer')).backgroundColor.startsWith('rgb('),
                    getComputedStyle(document.querySelector('#drawer')).backdropFilter]
                    .concat(['#mainPane', '#drawer button'].map(selector => getComputedStyle(document.querySelector(selector)).backgroundColor),
                            getComputedStyle(document.querySelector('#drawer button')).opacity,
                            document.querySelector('#drawer').hasAttribute('data-floatchat-drawer'),
                            document.querySelector('#mainPane').hasAttribute('data-floatchat-drawer'),
                            document.querySelector('#rail').hasAttribute('data-floatchat-drawer')).join(':')
                """
            guard evaluate("document.body.insertAdjacentHTML('beforeend', \(encodedPanes)); 'done'", in: original) == "done",
                  waitForValue("true:none:rgba(0, 0, 0, 0):rgb(60, 65, 70):1:true:false:true", in: original, script: paneStyle)
                  else { return false }
            guard evaluate("document.querySelector('#drawer').remove(); document.querySelector('#rail').remove(); document.querySelector('#mainPane').remove(); 'done'", in: original) == "done",
                  waitForValue(translucent, in: original, script: background) else { return false }
            // Let the coalesced layout update from closing the drawer finish before measuring streaming.
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.15))

            print("Checking that streaming text does not resample the page surfaces")
            let instrument = """
                globalThis.fixtureSurfaceReads = 0;
                const actualHitTest = document.elementsFromPoint.bind(document);
                document.elementsFromPoint = (...args) => {
                    globalThis.fixtureSurfaceReads++;
                    return actualHitTest(...args);
                };
                'ready'
                """
            guard evaluate(instrument, in: original, world: .defaultClient) == "ready",
                  evaluate("for (let i = 0; i < 100; i++) document.querySelector('#stream').append('x'); 'done'", in: original) == "done"
                  else { return false }
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.2))
            guard evaluate("String(globalThis.fixtureSurfaceReads)", in: original, world: .defaultClient) == "0" else { return false }

            print("Checking document-start translucency after navigation and reload")
            let freshDocument = """
                <body style="background-color:rgb(20,30,40)">
                    <footer id="thread-bottom-container" style="background-color:rgb(17,17,17)">
                        <textarea id="draft" style="background-color:rgb(60,65,70)">Sample</textarea>
                    </footer>
                    <script>
                        document.body.dataset.firstPaint = [getComputedStyle(document.body).backgroundColor,
                            getComputedStyle(document.querySelector('footer')).backgroundColor,
                            getComputedStyle(document.querySelector('textarea')).opacity].join(':');
                    </script>
                </body>
                """
            // Use the parked view so the active-page sampler cannot satisfy this check.
            let sample = "document.body.dataset.firstPaint"
            let clearCanvas = "rgba(0, 0, 0, 0):rgba(0, 0, 0, 0):1"
            alternate.loadHTMLString(freshDocument, baseURL: URL(string: "https://chatgpt.com/c/fixture"))
            guard waitForValue(clearCanvas, in: alternate, script: sample) else {
                print("Missing initial ChatGPT styles in the new document")
                return false
            }
            // A file-backed fixture can reload without a network request.
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).html")
            defer { try? FileManager.default.removeItem(at: file) }
            guard (try? freshDocument.write(to: file, atomically: true, encoding: .utf8)) != nil else { return false }
            alternate.loadFileURL(file, allowingReadAccessTo: file)
            let clearRoot = "rgba(0, 0, 0, 0):rgb(17, 17, 17):1"
            guard waitForValue(clearRoot, in: alternate, script: sample),
                  evaluate("delete document.body.dataset.firstPaint; 'cleared'", in: alternate) == "cleared" else { return false }
            alternate.reload()
            guard waitForValue(clearRoot, in: alternate, script: sample) else {
                print("Missing initial page styles after reloading the local fixture")
                return false
            }

            controller.setPanelTranslucency(0)
            guard waitForValue("rgb(20, 30, 40):rgb(45, 50, 55):rgb(60, 65, 70):1", in: original, script: background)
                  else { return false }
            guard evaluate(paintStyle, in: original)?.hasPrefix("rgb(17, 17, 17):linear-gradient(") == true
                  else { return false }
        }

        if Self.canClearWebBackground {
            print("Checking a split layout with a late, separate composer backdrop")
            controller.setPanelTranslucency(32)
            for (host, editorAttributes) in [
                ("chatgpt.com", "id='prompt-textarea' contenteditable='true'"),
                ("claude.ai", "class='ProseMirror' contenteditable='true'"),
                ("unknown-chat.example", "role='textbox' contenteditable='true'")
            ] {
                original.loadHTMLString("""
                    <style>
                        #liveHeader::after, #card::before {
                            content: ''; position: absolute; inset: 0; pointer-events: none;
                            background: linear-gradient(#111,#222); box-shadow: 0 0 14px #000;
                        }
                        #card::after { content: 'Hint'; position: absolute; bottom: 0; right: 0; }
                    </style>
                    <header id="liveHeader" style="position:fixed;z-index:2;inset:8px 0 auto;height:40px;
                        background:linear-gradient(#000,#111);box-shadow:0 10px 40px #000">
                        <button style="background:rgb(44,45,46)">Conversation</button>
                    </header>
                    <main style="position:fixed;inset:0 32% 0 0;pointer-events:none">
                      <article style="position:absolute;inset:70px 0 auto;height:100px;background:rgb(36,37,38)">
                        <div style="background:rgb(26,27,28)">An answer with a card</div>
                      </article>
                      <div id="dock" style="position:absolute;inset:auto 0 0;height:125px;pointer-events:auto">
                        <div id="card" style="position:relative;width:100%;height:72px;border-radius:20px;background:rgb(50,55,60)">
                          <div \(editorAttributes)>Reply</div>
                        </div>
                        <button>Attach</button><button>Send</button>
                      </div>
                    </main>
                    """, baseURL: URL(string: "https://\(host)/c/fixture"))
                guard waitForValue(host, in: original, script: "document.querySelector('#dock') ? location.hostname : ''"),
                      evaluate("""
                          const dock = document.querySelector('#dock');
                          dock.insertAdjacentHTML('afterbegin', '<div><div><div id="new-band" aria-hidden="true" style="position:absolute;inset:0;pointer-events:none;backdrop-filter:blur(10px);box-shadow:0 0 0 12px #000;background:linear-gradient(#181818,#222)"></div></div></div>');
                          'shown'
                          """, in: original) == "shown" else { return false }
                let paint = """
                    [getComputedStyle(document.querySelector('#new-band')).backgroundImage,
                     getComputedStyle(document.querySelector('#new-band')).backdropFilter,
                     getComputedStyle(document.querySelector('#new-band')).boxShadow,
                     getComputedStyle(document.querySelector('#card')).backgroundColor,
                     getComputedStyle(document.querySelector('[contenteditable]')).opacity].join(':')
                    """
                guard waitForValue("none:none:none:rgb(50, 55, 60):1", in: original, script: paint) else { return false }
                let generatedPaint = """
                    [getComputedStyle(document.querySelector('#liveHeader')).backgroundImage,
                     String(document.querySelector('#liveHeader').hasAttribute('data-floatchat-bar')),
                     getComputedStyle(document.querySelector('#card'), '::before').backgroundImage,
                     getComputedStyle(document.querySelector('#card'), '::after').content,
                     getComputedStyle(document.querySelector('header button')).backgroundColor,
                     getComputedStyle(document.querySelector('article')).backgroundColor].join(':')
                    """
                guard waitForValue("none:true:none:\"Hint\":rgb(44, 45, 46):rgb(36, 37, 38)",
                                   in: original, script: generatedPaint) else { return false }
                if host == "unknown-chat.example" {
                    guard evaluate("document.body.insertAdjacentHTML('beforeend','<div id=app-shell><div><div id=mount></div></div></div>'); 'ready'", in: original) == "ready" else { return false }
                    RunLoop.current.run(until: Date.now.addingTimeInterval(0.15))
                    let inset = """
                        document.querySelector('#mount').insertAdjacentHTML('beforeend',
                          '<main id="centerPane" style="position:fixed;inset:12% 18% 30%;background:#161616"><div role="log" style="height:100%;background:#222"><article style="background:rgb(31,32,33)">Message</article></div></main>');
                        'ready'
                        """
                    let panePaint = "['#centerPane','#centerPane [role=log]','#centerPane article'].map(s=>getComputedStyle(document.querySelector(s)).backgroundColor).join('|')"
                    guard evaluate(inset, in: original) == "ready",
                          waitForValue("rgba(0, 0, 0, 0)|rgba(0, 0, 0, 0)|rgb(31, 32, 33)", in: original, script: panePaint) else { return false }
                }
                if host == "chatgpt.com" {
                    let portal = """
                        document.body.insertAdjacentHTML('beforeend',
                            '<div aria-hidden="true" style="pointer-events:none"><div id="bottom-portal" style="position:fixed;left:18px;right:18px;bottom:-4px;height:23px;background:rgb(18,18,18)"></div></div>');
                        'ready'
                        """
                    let portalColor = "getComputedStyle(document.querySelector('#bottom-portal')).backgroundColor"
                    guard evaluate(portal, in: original) == "ready",
                          waitForValue("rgba(0, 0, 0, 0)", in: original, script: portalColor) else { return false }
                }
                controller.setPanelTranslucency(0)
                let restorePaint = """
                    String(['#liveHeader', '#card'].every((selector, index) =>
                        getComputedStyle(document.querySelector(selector), index ? '::before' : '::after')
                            .backgroundImage.startsWith('linear-gradient(')))
                    """
                guard waitForValue("true", in: original, script: restorePaint) else { return false }
                controller.setPanelTranslucency(32)
            }
            controller.setPanelTranslucency(0)
        }

        if Self.canClearWebBackground {
            print("Checking the painted pixels below ChatGPT’s rounded composer")
            // Mirror the provider's separate solid and gradient pseudo-elements. An SVG
            // beneath the dock gives the WebKit snapshot a known color to reveal.
            original.loadHTMLString("""
                <style>
                    :root { --color-surface:rgb(14,14,14) }
                    body { margin:0 }
                    .dock { position:fixed;inset:0 14px;pointer-events:none }
                    .dock:has([data-thread-composer-backdrop] [data-composer-body])::before,
                    .dock:has([data-thread-composer-backdrop] [data-composer-body])::after {
                        content:'';position:absolute;inset-inline:0;pointer-events:none
                    }
                    .dock::before { top:70%;bottom:20px;background:linear-gradient(transparent,var(--color-surface)) }
                    .dock::after { bottom:0;height:20px;background:var(--color-surface) }
                    [data-thread-composer-backdrop] { position:absolute;inset:auto -14px 0;height:110px;background:#111; }
                    [data-composer-body] { position:absolute;bottom:20px;left:0;right:0;height:70px;
                        border-radius:22px;background:var(--color-surface);pointer-events:auto;z-index:1 }
                </style>
                <svg style="position:fixed;inset:0;width:100%;height:100%"><rect width="100%" height="100%" fill="lime"/></svg>
                <main class="dock"><section data-thread-composer-backdrop><div data-composer-body>
                    <div id="prompt-textarea" contenteditable="true">Message</div></div></section></main>
                """, baseURL: URL(string: "https://chatgpt.com/c/paint-fixture"))
            guard waitForValue("ready", in: original, script: "document.querySelector('.dock') ? 'ready' : ''") else { return false }
            func footerPixelIsGreen() -> Bool? {
                let config = WKSnapshotConfiguration()
                config.rect = CGRect(x: original.bounds.midX, y: original.bounds.height - 10, width: 4, height: 4)
                var result: Bool?
                var finished = false
                original.takeSnapshot(with: config) { image, _ in
                    defer { finished = true }
                    guard let data = image?.tiffRepresentation, let bitmap = NSBitmapImageRep(data: data),
                          let pixel = bitmap.colorAt(x: 1, y: 1)?.usingColorSpace(.sRGB) else { return }
                    result = pixel.greenComponent > 0.8 && pixel.redComponent < 0.2
                }
                let deadline = Date.now.addingTimeInterval(3)
                while !finished && Date.now < deadline { RunLoop.current.run(until: Date.now.addingTimeInterval(0.025)) }
                return result
            }
            for value in [0.0, 32, 0] {
                controller.setPanelTranslucency(value)
                let clear = value > 0
                let colors = "[getComputedStyle(document.querySelector('.dock'),'::after').backgroundColor,getComputedStyle(document.querySelector('[data-composer-body]')).backgroundColor].join('|')"
                guard waitForValue((clear ? "rgba(0, 0, 0, 0)" : "rgb(14, 14, 14)") + "|rgb(14, 14, 14)", in: original, script: colors),
                      footerPixelIsGreen() == clear else { print("Footer paint mismatch at translucency \(value)"); return false }
            }
        }

        if Self.canClearWebBackground {
            print("Checking a sticky toolbar over changing conversation content")
            original.loadHTMLString("""
                <style>
                  body { margin:0 }
                  .fixture-toolbar { position:sticky;top:0;margin-inline:12px;height:48px;color:white;z-index:1 }
                  article { height:1600px;background:repeating-linear-gradient(90deg,black 0 2px,white 2px 4px) }
                </style>
                <div class="fixture-toolbar"><button id="toggle" aria-expanded="false"
                    onclick="side.hidden=!side.hidden;this.setAttribute('aria-expanded',String(!side.hidden))">Sidebar</button>
                    <aside id="side" hidden style="position:fixed;top:48px;bottom:0;left:0;width:45%;background:#222">
                      <button onclick="toggle.click()">Close sidebar</button>
                    </aside></div><article>Conversation</article>
                """, baseURL: URL(string:"https://layout.example/chat"))
            guard waitForValue("ready", in: original, script: "document.querySelector('article') ? 'ready' : ''") else { return false }
            controller.setPanelTranslucency(32)
            let barColor = "getComputedStyle(document.querySelector('.fixture-toolbar')).backgroundColor"
            guard waitForValue("true", in: original, script: "String(getComputedStyle(document.querySelector('.fixture-toolbar'),'::before').backdropFilter.includes('blur'))"),
                  evaluate("window.scrollTo(0,180); 'ok'", in: original) == "ok" else { return false }
            guard evaluate("globalThis.firstTracker = globalThis.floatChatCanvas; 'ready'", in: original, world: .defaultClient) == "ready",
                  evaluate("void " + Self.pageAppearanceScript(translucent: true) + "; String(firstTracker === globalThis.floatChatCanvas)", in: original, world: .defaultClient) == "true" else { return false }
            func toolbarPixel() -> NSColor? {
                var pixel: NSColor?
                var finished = false
                let crop = WKSnapshotConfiguration()
                crop.rect = original.bounds
                original.takeSnapshot(with:crop) { image, _ in
                    defer { finished = true }
                    if let data = image?.tiffRepresentation {
                        if let bitmap = NSBitmapImageRep(data:data) {
                            let y = Int(20 * CGFloat(bitmap.pixelsHigh) / original.bounds.height)
                            pixel = bitmap.colorAt(x:bitmap.pixelsWide/2,y:y)?.usingColorSpace(.sRGB)
                        }
                    }
                }
                let deadline = Date.now.addingTimeInterval(3)
                while !finished && Date.now < deadline { RunLoop.current.run(until:Date.now.addingTimeInterval(0.02)) }
                return pixel
            }
            guard let firstPixel = toolbarPixel(),
                  evaluate("document.querySelector('article').style.background = 'repeating-linear-gradient(90deg,white 0 2px,black 2px 4px)'; 'ok'", in: original) == "ok",
                  let shifted = toolbarPixel() else { return false }
            // WebKit snapshots can flatten backdrop filters. Even the tint alone must
            // attenuate a full black-to-white change behind the controls.
            guard firstPixel.alphaComponent >= 0.7, abs(firstPixel.redComponent - shifted.redComponent) < 0.35 else {
                print("Toolbar fine-detail regression: \(firstPixel), \(shifted)")
                return false
            }
            let clickSidebar = """
                (() => {
                    const toggle = document.querySelector('#toggle'), rect = toggle.getBoundingClientRect();
                    if (!document.elementFromPoint(rect.x+4,rect.y+4)?.closest('#toggle')) return 'covered';
                    toggle.click();
                    const side = document.querySelector('#side');
                    if (!side.hidden && !side.contains(document.elementFromPoint(8,innerHeight-10))) return 'clipped';
                    return toggle.getAttribute('aria-expanded');
                })()
                """
            guard evaluate(clickSidebar, in: original) == "true", evaluate(clickSidebar, in: original) == "false"
                else { print("Sidebar toggle or full-height drawer was obscured"); return false }
            controller.setPanelTranslucency(0)
            guard waitForValue("rgba(0, 0, 0, 0)", in: original, script: barColor) else { return false }
        }

        if Self.canClearWebBackground {
            print("Checking ChatGPT header icon contrast in light and dark appearances")
            original.loadHTMLString("""
                <style>body{margin:0}header{position:sticky;top:0;height:44px;background:#202020}
                svg{color:#252525}button{background:transparent}</style>
                <header><button aria-label="Open sidebar"><svg width="16" height="16" fill="none"><path stroke="#252525" d="M1 1L15 15"/></svg></button>
                <button aria-label="Temporary chat"><svg width="16" height="16" fill="currentColor"></svg></button></header>
                """, baseURL: URL(string:"https://chatgpt.com/"))
            guard waitForValue("ready", in: original, script: "document.querySelector('path') ? 'ready' : ''") else { return false }
            controller.setPanelTranslucency(32)
            let paints = "[getComputedStyle(document.querySelector('path')).stroke,getComputedStyle(document.querySelector('button:last-child svg')).fill,getComputedStyle(document.querySelector('svg')).fill].join('|')"
            guard waitForValue("rgb(244, 244, 245)|rgb(244, 244, 245)|none", in: original, script: paints),
                  evaluate("document.querySelector('header').style.background = '#fafafa'; 'ok'", in: original) == "ok",
                  waitForValue("rgb(34, 35, 38)|rgb(34, 35, 38)|none", in: original, script: paints) else { return false }
            controller.setPanelTranslucency(0)
            guard waitForValue("rgb(37, 37, 37)|rgb(37, 37, 37)|none", in: original, script: paints) else { return false }
        }

        if Self.canClearWebBackground {
            print("Checking overlapping Chat/Work titlebar layers")
            original.loadHTMLString("""
                <style>body{margin:0}.row{position:fixed;inset:0 0 auto;height:52px;pointer-events:none}
                button{pointer-events:auto}.tabs{text-align:center}</style>
                <header class="row shell-header-controls"><button aria-label="Open sidebar">Sidebar</button></header>
                <div class="row tabs"><button>Chat</button><button>Work</button></div>
                <form><textarea id="prompt-textarea"></textarea></form>
                """, baseURL: URL(string:"https://chatgpt.com/"))
            controller.setPanelTranslucency(32)
            guard waitForValue("true", in: original, script: """
                String(document.querySelector('header')?.hasAttribute('data-floatchat-frost') &&
                    !document.querySelector('.tabs').hasAttribute('data-floatchat-bar'))
                """) else { return false }
            let headerPaint = """
                (() => {
                    const paint = getComputedStyle(document.querySelector('header'), '::before');
                    if (paint.content === 'none') return 'clear';
                    return paint.maskImage.includes('linear-gradient') && paint.backdropFilter.includes('blur') ? 'frost' : 'other';
                })()
                """
            guard waitForValue("clear", in: original, script: headerPaint),
                  evaluate("document.body.append(document.createElement('article')); 'ok'", in: original) == "ok",
                  waitForValue("frost", in: original, script: headerPaint),
                  evaluate("document.querySelector('article').remove(); 'ok'", in: original) == "ok",
                  waitForValue("clear", in: original, script: headerPaint) else { return false }
            guard evaluate("document.querySelector('header').style.backdropFilter='blur(8px)'; 'ok'", in: original) == "ok",
                  waitForValue("true", in: original, script: """
                    String(!document.querySelector('header').hasAttribute('data-floatchat-frost')
                        && !document.querySelector('.tabs').hasAttribute('data-floatchat-bar')
                        && getComputedStyle(document.querySelector('header')).backdropFilter === 'blur(8px)')
                    """) else { return false }
            controller.setPanelTranslucency(0)
        }

        print("Checking native translucency for a custom site with opaque embedded content")
        let customURL = URL(string: "https://fixture.example/")!
        original.loadHTMLString("<iframe srcdoc='<canvas></canvas>'></iframe>", baseURL: customURL)
        guard waitForValue("ready", in: original, script: "document.querySelector('iframe') ? 'ready' : ''") else { return false }
        controller.setPanelTranslucency(32)
        panel.contentView?.layoutSubtreeIfNeeded()
        guard let root = panel.contentView, let header = controller.chromeView,
              let material = root.subviews.first(where: { $0.identifier?.rawValue == "FloatChat.panelMaterial" }),
              material.frame == root.bounds,
              material.frame.contains(root.convert(original.bounds.insetBy(dx: 1, dy: 1), from: original)) else { return false }
        guard original.url == customURL, original.alphaValue == 1,
              abs((stack.layer?.backgroundColor?.alpha ?? 1) - 0.2) < 0.001 else { return false }
        controller.setPanelTranslucency(0)
        guard original.alphaValue == 1, stack.layer?.backgroundColor?.alpha == 1 else { return false }

        guard let hostLabel = header.subviews.compactMap({ $0 as? NSStackView }).flatMap(\.arrangedSubviews)
            .first(where: { $0.identifier?.rawValue == "FloatChat.destinationHost" }) as? NSTextField,
              !hostLabel.isHidden, hostLabel.stringValue == customURL.host else { return false }
        original.loadHTMLString("<textarea></textarea>", baseURL: controller.providers[first].url)
        guard waitForValue("ready", in: original, script: "document.querySelector('textarea') ? 'ready' : ''"),
              hostLabel.isHidden else { return false }

        if ProcessInfo.processInfo.environment["FLOATCHAT_LIVE_SITES"] == "1" {
            print("Checking public provider pages using the nonpersistent test store")
            original.navigationDelegate = controller
            original.customUserAgent = Self.safariUserAgent
            for provider in controller.providers {
                if let filter = ProcessInfo.processInfo.environment["FLOATCHAT_SITE_HOST"],
                   !filter.split(separator: ",").contains(where: { String($0) == provider.url.host }) { continue }
                controller.setPanelTranslucency(32)
                original.load(controller.pageRequest(provider.url))
                let deadline = Date.now.addingTimeInterval(10)
                while original.isLoading && Date.now < deadline { RunLoop.current.run(until: Date.now.addingTimeInterval(0.05)) }
                let readinessDeadline = Date.now.addingTimeInterval(35)
                var rendered = false
                repeat {
                    rendered = controller.isProviderHost(original.url?.host, provider: provider)
                        && evaluate("document.readyState === 'complete' && document.body?.innerText?.trim().length > 15 ? 'ready' : ''", in: original) == "ready"
                    if !rendered { RunLoop.current.run(until: Date.now.addingTimeInterval(0.3)) }
                } while !rendered && Date.now < readinessDeadline
                RunLoop.current.run(until: Date.now.addingTimeInterval(0.7))
                let state = evaluate("document.readyState + ' ' + location.hostname + ' ' + document.title", in: original) ?? "unavailable"
                // Probe the rendered web surface (not the native backing), including paint
                // from pseudo-elements and non-hit-testable decorations.
                var backgroundVisible = false
                // Hydrating apps can replace a fully loaded document with a redirect or
                // a blank transition frame. Wait for a real foreground before scoring it.
                for attempt in 0..<8 {
                    if attempt > 0 { RunLoop.current.run(until: Date.now.addingTimeInterval(1.5)) }
                    var sampled = false
                    original.takeSnapshot(with: nil) { [rendered] image, _ in
                        defer { sampled = true }
                        guard let data = image?.tiffRepresentation, let pixels = NSBitmapImageRep(data: data) else { return }
                        if let path = ProcessInfo.processInfo.environment["FLOATCHAT_SITE_SNAPSHOT"] {
                            try? pixels.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
                        }
                        var clear = 0
                        var total = 0
                        for y in stride(from: 4, to: pixels.pixelsHigh, by: 8) {
                            for x in stride(from: 4, to: pixels.pixelsWide, by: 8) {
                                total += 1
                                if let pixel = pixels.colorAt(x: x, y: y), pixel.alphaComponent < 0.5 { clear += 1 }
                            }
                        }
                        backgroundVisible = clear > 0 && clear < total
                        print("Live transparent samples \(provider.name): \(clear)/\(total); content ready: \(rendered)")
                    }
                    let snapshotDeadline = Date.now.addingTimeInterval(3)
                    while !sampled && Date.now < snapshotDeadline { RunLoop.current.run(until: Date.now.addingTimeInterval(0.05)) }
                    if backgroundVisible { break }
                }
                let cssStatus = evaluate("""
                    (() => {
                        const sheet = document.getElementById('floatchat-canvas')?.sheet;
                        const probe = document.createElement('div');
                        probe.setAttribute('data-floatchat-canvas', '');
                        probe.style.backgroundColor = 'rgb(1,2,3)';
                        document.body.append(probe);
                        const color = getComputedStyle(probe).backgroundColor;
                        probe.remove();
                        const paint = new Set();
                        for (const y of [.08,.3,.5,.7,.92,.98]) for (const x of [.05,.25,.5,.75,.95]) {
                            for (let node = document.elementFromPoint(x*innerWidth,y*innerHeight); node; node = node.parentElement) {
                                const style = getComputedStyle(node), r = node.getBoundingClientRect();
                                if (r.width > innerWidth*.3 && (style.backgroundImage !== 'none' ||
                                    !['transparent','rgba(0, 0, 0, 0)'].includes(style.backgroundColor))) {
                                    paint.add(node.localName+'.'+[...node.classList].slice(0,3).join('.')+' '+Math.round(r.width)+'x'+Math.round(r.height));
                                }
                            }
                        }
                        return JSON.stringify({tracking:!!globalThis.floatChatCanvas,remaining:[...paint].slice(0,12),rules:sheet?.cssRules?.length, probe:color,
                            body:getComputedStyle(document.body).backgroundColor});
                    })()
                    """, in: original, world: .defaultClient) ?? "unavailable"
                let sidebar = evaluate("""
                    JSON.stringify([...document.querySelectorAll('button,[role=button]')].filter(n =>
                        /sidebar|navigation menu/i.test([n.getAttribute('aria-label'),n.title,n.dataset.testid].join(' '))
                    ).map(n=>[n.getAttribute('aria-label'),n.dataset.testid,Math.round(n.getBoundingClientRect().width)]))
                    """, in: original) ?? "unavailable"
                let enabledSidebar = evaluate("String([...document.querySelectorAll('button[aria-label=\"Open sidebar\"]')].some(b => !b.disabled && b.getBoundingClientRect().width > 0))", in: original)
                if provider.url.host == "chatgpt.com", sidebar.contains("Open sidebar"), enabledSidebar == "true" {
                    func pressSidebarControl(_ label: String) -> Bool {
                        let script = """
                            (() => {
                                for (const el of document.querySelectorAll('button[aria-label="\(label)"]')) {
                                    const r = el.getBoundingClientRect();
                                    for (const fraction of [0.5, 0.9, 0.1]) {
                                        const x = r.x + r.width * fraction, y = r.y + r.height / 2;
                                        if (r.width && el.contains(document.elementFromPoint(x,y))) return [x,y].join(',');
                                    }
                                }
                                return '';
                            })()
                            """
                        guard let coords = evaluate(script, in: original)?.split(separator:",").compactMap({ Double($0) }), coords.count == 2 else { return false }
                        let point = original.convert(NSPoint(x: coords[0], y: original.isFlipped ? coords[1] : original.bounds.height - coords[1]), to: nil)
                        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                            guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { return false }
                            panel.sendEvent(event)
                            RunLoop.current.run(until: Date.now.addingTimeInterval(0.05))
                        }
                        return true
                    }
                    let open = "String([...document.querySelectorAll('aside[aria-label=Sidebar],nav[aria-label=Sidebar]')].some(el => { const r=el.getBoundingClientRect(); return r.width>50 && r.right>50 && el.contains(document.elementFromPoint(r.left+r.width/2,r.top+r.height/2)); }))"
                    guard pressSidebarControl("Open sidebar"), waitForValue("true", in: original, script: open),
                          pressSidebarControl("Close sidebar"), waitForValue("false", in: original, script: open)
                    else { print("Public ChatGPT sidebar interaction failed"); return false }
                    print("Public ChatGPT sidebar opened and closed")
                } else if provider.url.host == "chatgpt.com" {
                    print("Public ChatGPT has no enabled, visible sidebar opener in this session")
                }
                print("Public sidebar controls \(provider.name): \(sidebar)")
                print("Live CSS \(provider.name): \(cssStatus)")
                print("Live page \(provider.name): \(state), opacity \(original.alphaValue), loading \(original.isLoading)")
                if rendered && !backgroundVisible { print("No mixed foreground/glass snapshot for \(provider.name)"); return false }
                if let dir = ProcessInfo.processInfo.environment["FLOATCHAT_DOC_IMAGES"], provider.url.host == "chatgpt.com" {
                    func capture(_ name: String) -> Bool {
                        panel.makeKeyAndOrderFront(nil)
                        RunLoop.current.run(until: Date.now.addingTimeInterval(0.35))
                        // Occluded test windows can lose WebKit's backing tiles between captures.
                        if original.window === panel {
                            var painted = false
                            original.takeSnapshot(with: nil) { _, _ in painted = true }
                            let deadline = Date.now.addingTimeInterval(3)
                            while !painted && Date.now < deadline {
                                RunLoop.current.run(until: Date.now.addingTimeInterval(0.02))
                            }
                        }
                        let capture = Process()
                        capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                        capture.arguments = ["-x", "-o", "-l", String(panel.windowNumber), dir + "/" + name + ".png"]
                        do { try capture.run(); capture.waitUntilExit() } catch { print("Screenshot failed: \(error)"); return false }
                        return capture.terminationStatus == 0
                    }
                    controller.setPanelTranslucency(12)
                    _ = evaluate("document.activeElement?.blur(); 'ok'", in: original)
                    panel.setContentSize(NSSize(width: 480, height: 640))
                    panel.center()
                    var pin = provider
                    pin.pinned = true
                    pin.manualTopic = "Project notes"
                    pin.sessionID = "example-pin"
                    controller.savedSessions.append(pin)
                    defaults.set(false, forKey: "pinnedFirst")
                    controller.refreshPicker()
                    guard capture("panel") else { return false }
                    original.showShelfHint(true)
                    guard capture("drop") else { return false }
                    original.showShelfHint(false)
                    let notes = downloadDirectory.appendingPathComponent("Project notes.txt")
                    let brief = downloadDirectory.appendingPathComponent("Brief.md")
                    try? Data("Project notes".utf8).write(to: notes)
                    try? Data("Brief".utf8).write(to: brief)
                    let folder = downloadDirectory.appendingPathComponent("References", isDirectory: true)
                    do { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false) }
                    catch { return false }
                    controller.shelf?.stage([folder, notes, brief])
                    guard capture("shelf") else { return false }
                    controller.shelf?.clear()
                    controller.toggleChatOverview()
                    guard capture("overview") else { return false }
                    controller.closeChatOverview()
                    controller.savedSessions.removeLast()
                    controller.refreshPicker()
                }
                original.stopLoading()
                controller.setPanelTranslucency(0)
            }
            original.navigationDelegate = nil
            original.loadHTMLString("<textarea></textarea>", baseURL: customURL)
            guard waitForValue("ready", in: original, script: "document.querySelector('textarea') ? 'ready' : ''") else { return false }
        }
        print("Checking the in-panel chat overview and switching to an existing page")
        guard let overviewButton = controller.overviewButton else { return false }
        var samplePin = controller.providers[first]
        samplePin.sessionID = "test-overview-pin"
        samplePin.pinned = true
        samplePin.manualTopic = "Pinned conversation"
        controller.savedSessions.append(samplePin)
        guard !controller.pinnedFirst, let leading = controller.enabledTabIndices.first,
              !controller.providers[leading].isPinned else { print("Instant chats should lead"); return false }
        defaults.set(true, forKey: "pinnedFirst")
        overviewButton.performClick(nil)
        panel.contentView?.layoutSubtreeIfNeeded()
        guard overviewButton.image != nil, !overviewButton.isBordered, overviewButton.contentTintColor == .controlAccentColor,
              let overview = controller.overviewPage, overview.window === panel, overview.bounds.width < panel.frame.width, controller.contentStack?.isHidden == false, panel.attachedSheet == nil,
              let scroll = overview.subviews.compactMap({ $0 as? NSScrollView }).first,
              let rows = scroll.documentView as? NSStackView,
              rows.arrangedSubviews.compactMap({ ($0 as? NSImageView)?.toolTip }) == [AppText.t("Pinned Conversations"), AppText.t("Instant Chats")],
              rows.arrangedSubviews.compactMap({ $0 as? NSButton }).count == controller.enabledTabIndices.count,
              let overviewRow = rows.arrangedSubviews.first(where: { $0.identifier?.rawValue == secondKey }) as? NSButton else { return false }
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            guard controller.overviewOverlay?.layer?.animation(forKey: "floatChatReveal") is CASpringAnimation else {
                print("Overview reveal missing")
                return false
            }
        }
        if let file = ProcessInfo.processInfo.environment["FLOATCHAT_OVERVIEW_SNAPSHOT"],
           let root = panel.contentView, let bitmap = root.bitmapImageRepForCachingDisplay(in: root.bounds) {
            root.cacheDisplay(in: root.bounds, to: bitmap)
            try? bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath:file))
        }
        func pressOverviewKey(_ code: UInt16) {
            let arrow = code == 125 || code == 126
            let text = arrow ? (code == 125 ? "\u{f701}" : "\u{f700}") : "\r"
            if let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: arrow ? [.numericPad, .function] : [],
                                            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                                            context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code) {
                panel.sendEvent(event)
            }
        }
        print("Checking keyboard selection without loading intermediate chats")
        panel.makeFirstResponder(nil)
        pressOverviewKey(125)
        guard panel.firstResponder === overviewRow, controller.webView === original else { print("Overview arrow failed"); return false }
        pressOverviewKey(126)
        guard (panel.firstResponder as? NSButton)?.identifier?.rawValue == firstKey else { print("Overview up failed"); return false }
        pressOverviewKey(125)
        pressOverviewKey(36)
        guard controller.overviewPage == nil, panel.onOverviewArrow == nil, controller.webView === alternate else { return false }
        controller.selectProvider(first)
        overviewButton.performClick(nil)
        // A click outside the popover should reach WebKit on the same press.
        guard evaluate("document.addEventListener('click', () => window.overviewClick = true, {once:true}); 'ready'", in: original) == "ready" else { return false }
        let outside = original.convert(NSPoint(x: 20, y: original.bounds.midY), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(with: type, location: outside, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { return false }
            panel.sendEvent(event)
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.05))
        }
        guard controller.overviewPage == nil, waitForValue("true", in: original, script: "String(window.overviewClick)") else { return false }
        overviewButton.performClick(nil)
        panel.cancelOperation(nil)
        guard controller.overviewPage == nil, panel.isVisible else { return false }
        overviewButton.performClick(nil)
        guard let reopened = controller.overviewPage?.subviews.compactMap({ $0 as? NSScrollView }).first?.documentView as? NSStackView,
              let selection = reopened.arrangedSubviews.first(where: { $0.identifier == overviewRow.identifier }) as? NSButton else { return false }
        selection.performClick(nil)
        guard controller.overviewPage == nil, controller.webView === alternate else { return false }
        defaults.set(false, forKey: "pinnedFirst")
        controller.savedSessions.removeAll { $0.key == samplePin.key }
        controller.selectProvider(first)
        let actions = (overviewButton.superview as? NSStackView)?.arrangedSubviews.compactMap { $0 as? NSButton } ?? []
        let expected = ["Chat Overview", "Pin Conversation", "Record and Attach Audio", "Settings", "Open in Browser"]
        guard !overviewButton.isBordered, actions.map({ $0.identifier?.rawValue }) == expected.map({ "toolbar:" + $0 }),
              actions.allSatisfy({ !$0.isHidden && $0.imagePosition == .imageOnly && $0.image != nil && $0.bounds.width >= 25 }) else { return false }
        print("Checking a WebKit download and its Finder menu")
        original.startDownload(using: URLRequest(url: URL(string: "data:text/plain;base64,ZmxvYXQ=")!)) {
            $0.delegate = controller
        }
        let downloadDeadline = Date.now.addingTimeInterval(8)
        while controller.downloadResults.isEmpty && Date.now < downloadDeadline {
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.025))
        }
        guard let saved = controller.downloadResults.first, saved.error == nil,
              (try? Data(contentsOf: saved.url)) == Data("float".utf8),
              let menu = controller.quickMenuItems().first(where: { $0.title == AppText.t("Downloads") })?.submenu,
              menu.items.first?.title == saved.url.lastPathComponent,
              menu.items.last?.title == AppText.t("Open Downloads Folder") else { return false }
        print("Checking quick switching, upper drop target, and temporary sizing")
        let top = original.convert(NSPoint(x: original.frame.midX, y: original.frame.height * 0.75), from: nil)
        let bottom = original.convert(NSPoint(x: original.frame.midX, y: original.frame.height * 0.25), from: nil)
        guard controller.showsTabStrip, controller.chatTitle?.isHidden == true,
              original.targetsShelf(top), !original.targetsShelf(bottom) else {
            print("Drop zones failed", original.bounds, top, bottom)
            return false
        }
        panel.remembersFrame = false
        panel.resetSize()
        panel.center()
        let compact = panel.frame
        panel.fitChat(pinned: true, hasFiles: false)
        guard panel.frame.height > compact.height, panel.frame.maxY == compact.maxY else {
            print("Pin fit failed", compact, panel.frame)
            return false
        }
        panel.fitChat(pinned: false, hasFiles: false)
        guard panel.frame == compact else { print("Restore failed", compact, panel.frame); return false }
        panel.fitChat(pinned: true, hasFiles: true)
        panel.setContentSize(NSSize(width: compact.width, height: 510))
        panel.fitChat(pinned: false, hasFiles: false)
        guard panel.frame.height == 510 else { print("Manual height was lost"); return false }
        panel.setFrame(compact, display: true)
        print("Checking shelf staging, deduplication, and removal")
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.writeObjects([saved.url as NSURL])
        guard let shelf = controller.shelf, shelf.stage(FileShelf.read(board)), shelf.stage([saved.url]),
              shelf.files == [saved.url], !shelf.isHidden, shelf.bounds.width > 200,
              panel.frame.height == compact.height + FileShelf.rowHeight, shelf.bounds.height >= 28 else { print("Shelf layout failed", controller.shelf?.frame as Any); return false }
        controller.selectProvider(1)
        guard shelf.files == [saved.url], controller.webView === alternate else { return false }
        controller.selectProvider(first)
        guard controller.webView === original, shelf.files == [saved.url] else { return false }
        defaults.set(true, forKey: "showTabStrip")
        controller.updateTabLayout()
        guard header.subviews.compactMap({ $0 as? ChatTabScrollView }).first?.isHidden == false else { return false }
        defaults.set(false, forKey: "showTabStrip")
        controller.updateTabLayout()
        guard header.subviews.compactMap({ $0 as? ChatSelectorButton }).first?.isHidden == false else { return false }
        let batch = (1...8).map { downloadDirectory.appendingPathComponent("Project supporting document \($0).txt") }
        for url in batch { guard FileManager.default.createFile(atPath: url.path, contents: Data()) else { return false } }
        guard shelf.stage(batch), shelf.files.count == 9, shelf.bundle.urls == shelf.files,
              shelf.bundle.bounds.width >= 60, shelf.bundle.bounds.width <= 210,
              shelf.bundle.dragItems(at: .zero).count == 9 else { print("Shelf bundle failed", shelf.bundle.frame); return false }
        let dragBoard = NSPasteboard.withUniqueName()
        defer { dragBoard.releaseGlobally() }
        let payload = shelf.bundle.dragItems(at: .zero).compactMap { $0.item as? NSPasteboardWriting }
        guard dragBoard.writeObjects(payload), FileShelf.read(dragBoard) == shelf.files else {
            print("Bundle drag lost files")
            return false
        }
        shelf.openBundle()
        guard shelf.rows.arrangedSubviews.count == 9,
              let last = shelf.rows.arrangedSubviews.last as? NSStackView,
              let file = last.arrangedSubviews.first as? ShelfFileButton,
              file.urls == [batch[7]], file.dragItems(at: .zero).count == 1,
              let remove = last.arrangedSubviews.last as? NSButton else { print("Shelf contents failed"); return false }
        remove.performClick(nil)
        guard shelf.rows.arrangedSubviews.count == 8, shelf.files.last == batch[6], FileManager.default.fileExists(atPath: batch[7].path) else { return false }
        shelf.clear()
        guard panel.frame == compact, shelf.isHidden, FileManager.default.fileExists(atPath: saved.url.path) else { return false }
        print("Checking folder drops, mixed stacks, and native Finder drag payloads")
        let folder = downloadDirectory.appendingPathComponent("Project files", isDirectory: true)
        let nested = folder.appendingPathComponent("Keep.txt")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            try Data("keep".utf8).write(to: nested)
        } catch { return false }
        board.clearContents()
        guard board.writeObjects([folder as NSURL]), shelf.stage(FileShelf.read(board)),
              shelf.files == [folder], shelf.bundle.urls == [folder], !shelf.isHidden,
              shelf.stage([folder, saved.url]), shelf.files == [folder, saved.url] else { return false }
        dragBoard.clearContents()
        let mixed = shelf.bundle.dragItems(at: .zero).compactMap { $0.item as? NSPasteboardWriting }
        guard dragBoard.writeObjects(mixed), FileShelf.read(dragBoard) == [folder, saved.url] else { return false }
        shelf.clear()
        guard shelf.isHidden, (try? Data(contentsOf: nested)) == Data("keep".utf8) else { return false }
        print("Checking native website editor field layout")
        let editor = NSAlert()
        editor.messageText = "Edit Website"
        editor.addButton(withTitle: "Save")
        let name = NSTextField(string: "ChatGPT")
        let address = NSTextField(string: "https://chatgpt.com/")
        editor.accessoryView = websiteEditorFields([name, address])
        editor.layout()
        guard name.frame.width >= 290, address.frame.width == name.frame.width,
              name.frame.minY > address.frame.maxY else { return false }

        print("Checking first launch, shortcut setup and replaying Quick Start")
        controller.shortcutControls = {
            [.init(id: "miniChat", title: AppText.t("Enable Global Shortcut"), checked: false,
                   enabled: true, detail: nil, toggle: {}),
             .init(id: "disableShowMini", title: "Disable Show Mini Shortcut", checked: false,
                   enabled: true, detail: nil, toggle: {})]
        }
        controller.offerQuickStart()
        RunLoop.current.run(until: .now.addingTimeInterval(0.4))
        guard let guide = panel.attachedSheet, guide.isVisible, guide.frame.width >= 350,
              guide.frame.width <= 400, guide.frame.height > 260 else { print("Quick Start layout failed"); return false }
        if let path = ProcessInfo.processInfo.environment["FLOATCHAT_GUIDE_SNAPSHOT"] {
            let capture = Process()
            capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            capture.arguments = ["-x", "-o", "-l", String(guide.windowNumber), path]
            do { try capture.run(); capture.waitUntilExit() } catch { return false }
            guard capture.terminationStatus == 0 else { return false }
        }
        panel.endSheet(guide, returnCode: .continue)
        RunLoop.current.run(until: .now.addingTimeInterval(0.45))
        controller.offerQuickStart()
        guard panel.attachedSheet == nil, let settingsView = controller.settingsHost?.rootView,
              settingsView.fields.generalSelected else { print("Shortcut setup failed"); return false }
        settingsView.replayQuickStart()
        RunLoop.current.run(until: .now.addingTimeInterval(0.4))
        guard let parent = controller.settingsWindow, let replay = parent.attachedSheet,
              replay.isVisible, replay !== guide else { print("Replay failed"); return false }
        guard let escape = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: replay.windowNumber, context: nil,
            characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53) else { return false }
        NSApp.sendEvent(escape)
        RunLoop.current.run(until: .now.addingTimeInterval(0.4))
        guard parent.attachedSheet == nil, settingsView.fields.generalSelected else { print("Quick Start Escape failed"); return false }
        panel.makeKeyAndOrderFront(nil)
        controller.presentQuickStart(on: panel)
        RunLoop.current.run(until: .now.addingTimeInterval(0.4))
        guard let welcome = panel.attachedSheet,
              let overviewKey = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [.command, .shift],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: welcome.windowNumber, context: nil,
                characters: "F", charactersIgnoringModifiers: "F", isARepeat: false, keyCode: 3) else { return false }
        NSApp.sendEvent(overviewKey)
        RunLoop.current.run(until: .now.addingTimeInterval(0.5))
        guard panel.attachedSheet == nil, controller.overviewPage != nil else { print("Welcome overview shortcut failed", panel.attachedSheet != nil, controller.overviewPage != nil, welcome.isKeyWindow); return false }
        controller.toggleChatOverview()
        settingsView.fields.generalSelected = false
        print("Checking independent Settings and chat windows")
        defaults.set(true, forKey: "hideOnClickAway")
        controller.showSettings()
        guard let settings = controller.settingsWindow, settings.isVisible, panel.isVisible,
              controller.webView === original else { return false }
        for value in [0.0, 16, 40, 24] {
            controller.setPanelTranslucency(value)
            guard let backing = controller.settingsBacking, let settingsAlpha = backing.layer?.backgroundColor?.alpha,
                  let mainAlpha = controller.contentStack?.layer?.backgroundColor?.alpha,
                  abs(settingsAlpha - mainAlpha) < 0.001, backing.bounds.height > (controller.settingsHost?.frame.height ?? 0)
            else { print("Settings material mismatch at", value); return false }
        }
        controller.show()
        guard settings.isVisible, panel.isVisible else { return false }
        if let path = ProcessInfo.processInfo.environment["FLOATCHAT_SETTINGS_SNAPSHOT"],
           let host = controller.settingsHost {
            settings.makeKeyAndOrderFront(nil)
            let image = URL(fileURLWithPath: path)
            for general in [false, true] {
                host.rootView.fields.generalSelected = general
                RunLoop.current.run(until: Date.now.addingTimeInterval(0.25))
                let output = general ? image.deletingPathExtension().path + "-general.png" : path
                let capture = Process()
                capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                capture.arguments = ["-x", "-o", "-l", String(settings.windowNumber), output]
                do { try capture.run(); capture.waitUntilExit() } catch { return false }
                guard capture.terminationStatus == 0 else { return false }
            }
        }
        settings.close()
        guard panel.isVisible else { return false }

        print("Checking hide and retain")
        controller.hide(restoreFocus: false)
        guard controller.webView == nil, !panel.isVisible,
              controller.parkedPages[firstKey]?.view === original else { return false }
        controller.selectProvider(1)
        guard controller.webView == nil else { return false }
        print("Checking parked failure")
        let failed = controller.providers[1].url.appendingPathComponent("retry")
        controller.pageFailed(alternate, error: NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet,
            userInfo: [NSURLErrorFailingURLErrorKey: failed]))
        panel.orderFrontRegardless()
        controller.attachSelectedPage()
        guard controller.webView === alternate, controller.failureURL == failed else { return false }
        controller.offline = true
        guard controller.retryURL == failed else { return false }
        controller.offline = false
        controller.failureURL = nil
        guard controller.retryURL == nil else { return false }
        print("Checking immediate release")
        controller.setRetention(0, forPinned: false)
        controller.hide(restoreFocus: false)
        guard controller.webView == nil, controller.parkedPages.isEmpty,
              controller.evictionTimer == nil else { return false }

        print("Checking that a pin restores its saved conversation")
        guard let fixtureURL = original.url else { return false }
        var pin = Provider(name: "Fixture", url: fixtureURL)
        pin.sessionID = "pinned-test"
        pin.pinned = true
        pin.conversationURL = fixtureURL
        controller.parkedPages[pin.key] = ParkedPage(view: original, parkedAt: .now, isPinned: true)
        guard controller.takeParkedPage(for: pin)?.view === original else { return false }
        pin.conversationURL = fixtureURL.appendingPathComponent("saved-conversation")
        controller.parkedPages[pin.key] = ParkedPage(view: original, parkedAt: .now, isPinned: true)
        guard controller.takeParkedPage(for: pin) == nil else { return false }

        print("Checking draft isolation and restore after a fresh document")
        let draftView = WKWebView(frame: NSRect(x: 0, y: 0, width: 400, height: 500), configuration: config)
        let conversation = URL(string: "https://chatgpt.com/c/private-fixture")!
        let editorMarkup = "<textarea id='prompt-textarea'></textarea><button data-testid='stop-button'>Stop</button>"
        draftView.loadHTMLString(editorMarkup, baseURL: conversation)
        let draftValue = "document.querySelector('#prompt-textarea')?.value"
        guard waitForValue("", in: draftView, script: draftValue),
              evaluate("document.querySelector('textarea').value = 'local draft'", in: draftView) == "local draft",
              evaluate("String(" + GenerationIndicator.generating + ")", in: draftView) == "true",
              evaluate("document.querySelector('button').remove(); String(" + GenerationIndicator.generating + ")", in: draftView) == "false"
              else { return false }
        let drafts = PinnedDrafts()
        drafts.capture(draftView, key: "one", url: conversation)
        RunLoop.current.run(until: Date.now.addingTimeInterval(0.2))
        draftView.loadHTMLString(editorMarkup, baseURL: conversation)
        guard waitForValue("", in: draftView, script: draftValue) else { return false }
        drafts.restore(draftView, key: "other-pin", url: conversation)
        guard evaluate(draftValue, in: draftView) == "" else { return false }
        drafts.restore(draftView, key: "one", url: conversation)
        guard waitForValue("local draft", in: draftView, script: draftValue),
              evaluate("document.querySelector('textarea').value = 'website draft'", in: draftView) == "website draft"
              else { return false }
        drafts.restore(draftView, key: "one", url: conversation)
        guard evaluate(draftValue, in: draftView) == "website draft" else { return false }

        print("Checking concurrent replies and delayed stop controls")
        let other = WKWebView(frame: draftView.frame, configuration: config)
        let controls = """
            <div id="shell" style="display:none">
              <form><textarea id="prompt-textarea"></textarea><button aria-label="Stop">Stop</button></form>
            </div>
            """
        other.loadHTMLString(controls, baseURL: URL(string: "https://example.com/chat"))
        guard waitForValue("ready", in: other, script: "document.querySelector('button') ? 'ready' : ''"),
              evaluate("String(" + GenerationIndicator.generating + ")", in: other) == "false" else { return false }
        let indicator = GenerationIndicator()
        defer { indicator.stop() }
        indicator.watch(draftView, key: "pinned")
        indicator.watch(other, key: "custom")
        RunLoop.current.run(until: Date.now.addingTimeInterval(2.2))
        guard indicator.generatingKeys == ["pinned"], indicator.isWatching(other),
              evaluate("document.querySelector('#shell').style.display = 'block'; 'started'", in: other) == "started"
              else { return false }
        let startDeadline = Date.now.addingTimeInterval(3)
        while indicator.generatingKeys.count < 2 && Date.now < startDeadline {
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.05))
        }
        guard indicator.generatingKeys == ["pinned", "custom"], indicator.mostRecentKey == "custom",
              evaluate("document.querySelector('button').remove(); 'finished'", in: other) == "finished" else { return false }
        let endDeadline = Date.now.addingTimeInterval(3.5)
        while indicator.isWatching(other) && Date.now < endDeadline {
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.05))
        }
        guard indicator.generatingKeys == ["pinned"], !indicator.isWatching(other) else { return false }
        indicator.stopWatching(draftView)
        guard indicator.generatingKeys.isEmpty else { return false }

        print("Checking recording filenames and explicit upload picker navigation")
        let recordings = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: recordings) }
        do { try FileManager.default.createDirectory(at: recordings, withIntermediateDirectories: false) }
        catch { return false }
        let firstRecording = MeetingRecorder.recordingURL(in: recordings)
        let anotherRecording = MeetingRecorder.recordingURL(in: recordings)
        guard firstRecording != anotherRecording, firstRecording.pathExtension == "m4a",
              firstRecording.deletingLastPathComponent().path == recordings.path else { return false }
        do { try Data([0]).write(to: anotherRecording) } catch { return false }
        let picker = NSOpenPanel()
        let shortcut = RecordingPickerShortcut(picker: picker, directory: recordings)
        picker.accessoryView = shortcut
        shortcut.performClick(nil)
        guard picker.directoryURL?.resolvingSymlinksInPath().path == recordings.resolvingSymlinksInPath().path,
              picker.urls.isEmpty else { return false }

        print("Checking an optional Downloads copy keeps existing files")
        let downloads = recordings.appendingPathComponent("Downloads", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: false)
            let existing = downloads.appendingPathComponent(anotherRecording.lastPathComponent)
            try Data([1]).write(to: existing)
            let copy = try Self.copyRecording(anotherRecording, to: downloads)
            guard copy.path != existing.path, try Data(contentsOf: copy) == Data([0]),
                  try Data(contentsOf: existing) == Data([1]),
                  try Data(contentsOf: anotherRecording) == Data([0]) else { return false }
        } catch { return false }

        print("Checking automatic attachment to the original parked chat")
        let receivingPage = WKWebView(frame: draftView.frame, configuration: config)
        let receivingURL = URL(string: "https://chatgpt.com/c/recording-fixture")!
        let key = controller.providers[controller.selectedIndex].key
        let source = ChatRecording(key: key, view: receivingPage, url: receivingURL)
        controller.webView = receivingPage
        receivingPage.uiDelegate = controller
        controller.recordingChat = source
        stack.addArrangedSubview(receivingPage)
        panel.orderFrontRegardless()
        receivingPage.loadHTMLString("""
            <form onsubmit="window.sent = true; return false">
              <input type="file" accept="image/*">
              <input id="audio" type="file" accept="audio/*">
              <textarea id="prompt-textarea"></textarea>
            </form>
            <script>
              document.querySelector('#audio').addEventListener('change', async event => {
                window.receivedByte = new Uint8Array(await event.target.files[0].arrayBuffer())[0];
              });
            </script>
            """, baseURL: receivingURL)
        guard waitForValue("ready", in: receivingPage, script: "document.querySelector('#audio') ? 'ready' : ''"),
              !source.matches(other, key: key), !source.matches(receivingPage, key: "a-different-tab") else { return false }
        panel.orderOut(nil)
        controller.parkActivePage()
        guard controller.webView == nil, controller.parkedPages[key]?.view === receivingPage else { return false }
        controller.recordingDidSave(anotherRecording, automaticallyAttach: true)
        let handoff = "String(document.querySelector('#audio').files.length) + ':' + String(window.receivedByte) + ':' + String(window.sent === true) + ':' + document.querySelector('textarea').value"
        guard waitForValue("1:0:false:" + AppText.t("Please transcribe this audio recording."), in: receivingPage, script: handoff),
              !panel.isVisible, source.didHandOff, source.attachmentConfirmed else { return false }
        controller.show()
        guard controller.webView === receivingPage,
              evaluate("history.replaceState({}, '', '/c/different'); 'changed'", in: receivingPage) == "changed",
              !source.matches(receivingPage, key: key), source.didHandOff else { return false }

        print("Checking unsupported audio pickers leave the recording available to save")
        guard let currentURL = receivingPage.url,
              evaluate("document.querySelector('#audio').remove(); 'ready'", in: receivingPage) == "ready" else { return false }
        let unsupported = ChatRecording(key: key, view: receivingPage, url: currentURL)
        controller.recordingChat = unsupported
        controller.recordingDidSave(anotherRecording, automaticallyAttach: true)
        let attachmentDeadline = Date.now.addingTimeInterval(3)
        while !unsupported.attachmentFailed && Date.now < attachmentDeadline {
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.05))
        }
        guard unsupported.attachmentFailed, !unsupported.attachmentConfirmed,
              controller.lastRecordingFile == anotherRecording else { return false }

        print("Checking temporary recordings expire without touching recent or unrelated files")
        let stale = firstRecording
        let unrelated = recordings.appendingPathComponent("Unrelated.m4a")
        do {
            try Data([0]).write(to: stale)
            try Data([0]).write(to: unrelated)
            let past = Date.now.addingTimeInterval(-MeetingRecorder.stagingLifetime - 60)
            for file in [stale, unrelated] {
                try FileManager.default.setAttributes([.modificationDate: past], ofItemAtPath: file.path)
            }
            MeetingRecorder.removeExpiredStaging(in: recordings)
            guard !FileManager.default.fileExists(atPath: stale.path),
                  FileManager.default.fileExists(atPath: unrelated.path),
                  FileManager.default.fileExists(atPath: anotherRecording.path) else { return false }
        } catch { return false }

        print("Checking website dictation survives the window’s minimize action")
        controller.hide(restoreFocus: false)
        let dictationPage = DictationTestPage(frame: draftView.frame, configuration: config)
        controller.setRetention(10, forPinned: false)
        controller.parkedPages[key] = ParkedPage(view: dictationPage, parkedAt: .now, isPinned: false)
        controller.show()
        guard controller.webView === dictationPage else { return false }
        controller.setRetention(0, forPinned: false)
        panel.onCancel = { [weak controller] in controller?.hide(restoreFocus: false) }
        dictationPage.simulateCapture(.active)
        guard let minimize = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                                              timestamp: 0, windowNumber: panel.windowNumber, context: nil,
                                              characters: "m", charactersIgnoringModifiers: "m", isARepeat: false, keyCode: 46),
              panel.performKeyEquivalent(with: minimize) else { return false }
        guard !panel.isVisible, controller.webView === dictationPage, dictationPage.window === panel,
              dictationPage.microphoneCaptureState == .active, controller.meetingRecorder.isIndicatorVisible else { return false }
        dictationPage.simulateCapture(.none)
        guard controller.hiddenMicrophoneGrace != nil, !controller.meetingRecorder.isIndicatorVisible,
              controller.webView === dictationPage else { return false }
        controller.show()
        guard panel.isVisible, controller.webView === dictationPage,
              controller.hiddenMicrophoneGrace == nil else { return false }

        print("Checking the recording overlay leaves the chat layout in place")
        let canvas = NSView(frame: NSRect(x: 0, y: 0, width: 420, height: 560))
        let page = NSView(frame: canvas.bounds)
        canvas.addSubview(page)
        let overlay = RecordingOverlay(target: NSApp, action: #selector(NSApplication.stop(_:)))
        canvas.addSubview(overlay, positioned: .above, relativeTo: page)
        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: canvas.topAnchor, constant: 8),
            overlay.trailingAnchor.constraint(equalTo: canvas.trailingAnchor, constant: -10)
        ])
        if #available(macOS 26, *) {
            guard overlay.subviews.compactMap({ $0 as? NSGlassEffectView }).first?.contentView === overlay.backing else { return false }
        }
        guard overlay.isHidden else { return false }
        overlay.display("Recording", recording: true, action: "Stop")
        canvas.layoutSubtreeIfNeeded()
        guard !overlay.isHidden, overlay.frame.width > 60, canvas.bounds.contains(overlay.frame), page.frame == canvas.bounds else { return false }
        overlay.display(nil)
        guard overlay.isHidden, page.frame == canvas.bounds else { return false }

        print("Checking frame recovery")
        panel.setFrameOrigin(NSPoint(x: 60_000, y: 60_000))
        controller.keepPanelReachable(panel)
        guard NSScreen.screens.contains(where: { $0.visibleFrame.intersects(panel.frame) }) else { return false }
        print("Panel checks passed: marked text, copy and paste, WebKit draft retention, switching, hide and expiry, parked failure, off-screen recovery")
        return true
    }

    static func runCacheSelfTest() -> Bool {
        _ = NSApplication.shared
        guard ProviderAddress.matchesWebsite(host: "perplexity.ai", baseHost: "www.perplexity.ai"),
              !ProviderAddress.matchesWebsite(host: "chatgpt.com.evil.example", baseHost: "chatgpt.com"),
              !ProviderAddress.matchesWebsite(host: "notchatgpt.com", baseHost: "chatgpt.com") else { return false }
        let suite = "dev.quickchat.omni.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let controller = FloatChatController(preferences: defaults)
        let selected = controller.chatURL
        defaults.set("zh-Hans", forKey: "appLanguage")
        guard controller.pageRequest(selected).value(forHTTPHeaderField: "Accept-Language") == "zh-CN,zh;q=0.9" else { return false }
        defaults.set("en", forKey: "appLanguage")
        guard controller.pageRequest(selected).value(forHTTPHeaderField: "Accept-Language") == "en-US,en;q=0.9" else { return false }
        controller.reorderProviders(IndexSet(integer: 0), to: 3)
        guard controller.chatURL == selected, controller.providers[2].url == selected else { return false }
        let restored = FloatChatController(preferences: defaults)
        guard restored.providers[2].url == selected else { return false }
        guard controller.addWebsite("Example", address: "EXAMPLE.com", fetchIcon: false),
              !controller.addWebsite("Duplicate", address: "https://example.com:443/"),
              !controller.addWebsite("Unsafe", address: "http://example.net/"),
              !controller.addWebsite("Credentials", address: "https://user:secret@example.net/") else { return false }
        guard ProviderAddress.parse(" https://EXAMPLE.com:443 ")?.absoluteString == "https://example.com/" else { return false }
        let custom = controller.providers.firstIndex(where: { $0.url.host == "example.com" })!
        controller.deleteProvider(custom)
        guard !controller.providers.contains(where: { $0.url.host == "example.com" }), controller.chatURL == selected else { return false }
        let before = controller.providers.count
        controller.deleteProvider(controller.selectedIndex)
        guard controller.providers.count == before - 1, controller.chatURL != selected else { return false }
        guard controller.addWebsite("ChatGPT", address: selected.absoluteString, fetchIcon: false) else { return false }
        let first = controller.providers.firstIndex(where: { $0.url == selected })!
        controller.toggleProvider(first)
        guard controller.chatURL != selected else { return false }
        controller.toggleProvider(first)
        let sample = controller.providers[controller.selectedIndex]
        guard !controller.canRemember(sample.url.appendingPathComponent("sign_in"), provider: sample),
              !controller.canRemember(URL(string: sample.url.absoluteString + "?access_token=test")!, provider: sample) else { return false }
        let accounts = FloatChatController(preferences: defaults)
        accounts.addAccount(for: sample)
        let account = accounts.providers[accounts.selectedIndex]
        guard account.accountID != nil, account.url == sample.url, account.key != sample.key else { return false }
        accounts.togglePin(url: account.url.appendingPathComponent("c/account-test"), title: "Account pin")
        let reopened = FloatChatController(preferences: defaults)
        guard reopened.providers[reopened.selectedIndex].accountID == account.accountID,
              reopened.providers[reopened.selectedIndex].isPinned,
              reopened.providers.contains(where: { $0.key == account.key && !$0.isPinned }) else { return false }
        let profile = accounts.makeWebView(for: account).configuration.websiteDataStore
        let pinnedProfile = reopened.makeWebView(for: reopened.providers[reopened.selectedIndex]).configuration.websiteDataStore
        guard profile.identifier == account.accountID, pinnedProfile.identifier == profile.identifier,
              accounts.makeWebView(for: sample).configuration.websiteDataStore.identifier == nil else { return false }
        controller.saveSessions()
        let instantKey = controller.providers[controller.selectedIndex].key
        let sessionURL = controller.providers[controller.selectedIndex].url.appendingPathComponent("c/test-conversation")
        controller.togglePin(url: sessionURL, title: "A pinned test conversation")
        guard controller.savedSessions.count == 1 else { return false }
        let pinnedKey = controller.providers[controller.selectedIndex].key
        guard pinnedKey != instantKey else { return false }
        let pinProvider = controller.providers[controller.selectedIndex]
        controller.setZoom(1.5, for: pinnedKey)
        controller.setZoom(1.1, for: instantKey)
        guard controller.zoom(for: pinProvider) == 1.5,
              controller.zoom(for: sample) == 1.1,
              !controller.canRemember(URL(string: sample.url.absoluteString + "#access_token=test")!, provider: sample),
              controller.providers.contains(where: { $0.url == Self.doubaoURL }) else { return false }
        controller.rememberPinnedTitle("A different page", at: sessionURL.appendingPathComponent("other"), for: pinnedKey)
        controller.rememberPinnedTitle("\(sample.name): The saved topic", at: sessionURL, for: pinnedKey)
        controller.rememberPinnedTitle(sample.name, at: sessionURL, for: pinnedKey)
        controller.rememberPinnedTitle("New chat", at: sessionURL, for: pinnedKey)
        let persisted = FloatChatController(preferences: defaults)
        guard let savedPin = persisted.providers.first(where: { $0.key == pinnedKey && $0.conversationURL == sessionURL }),
              persisted.preview(for: savedPin) == "The saved topic" else { return false }
        var secondPin = controller.savedSessions[0]
        secondPin.sessionID = UUID().uuidString
        secondPin.topic = "Second pinned conversation"
        controller.savedSessions.append(secondPin)
        controller.saveSessions()
        defaults.set(true, forKey: "pinnedFirst")
        let secondIndex = controller.providers.firstIndex(where: { $0.key == secondPin.key })!
        let firstIndex = controller.providers.firstIndex(where: { $0.key == pinnedKey })!
        controller.reorderProviders(IndexSet(integer: secondIndex), to: firstIndex)
        guard controller.providers[controller.enabledTabIndices[0]].key == secondPin.key,
              controller.providers[controller.selectedIndex].key == pinnedKey else { return false }
        let builtIn = controller.providers.first { $0.url == selected }!
        let orderBeforeEdit = controller.providers.map(\.key)
        let modifiedURL = URL(string: "https://example.org/chat")!
        let builtInIndex = controller.providers.firstIndex { $0.key == builtIn.key }!
        controller.toggleProvider(builtInIndex)
        controller.setZoom(1.25, for: builtIn.key)
        guard !controller.saveWebsiteEdit(builtIn, name: "Duplicate", address: Self.doubaoURL.absoluteString, fetchIcon: false),
              controller.saveWebsiteEdit(builtIn, name: "My ChatGPT", address: modifiedURL.absoluteString, fetchIcon: false),
              controller.providers.map(\.key) == orderBeforeEdit else { return false }
        let editedSettings = FloatChatController(preferences: defaults)
        guard let edited = editedSettings.providers.first(where: { $0.key == builtIn.key }),
              edited.name == "My ChatGPT", edited.url == modifiedURL,
              editedSettings.disabledURLs.contains(edited.key), editedSettings.zoom(for: edited) == 1.25,
              editedSettings.providers.contains(where: { $0.key == pinnedKey && $0.conversationURL == sessionURL }),
              !editedSettings.providers.contains(where: { $0.url == selected }),
              !controller.addWebsite("Duplicate original address", address: selected.absoluteString, fetchIcon: false) else { return false }
        guard controller.saveWebsiteEdit(edited, name: builtIn.name, address: selected.absoluteString, fetchIcon: false) else { return false }
        controller.toggleProvider(builtInIndex)
        let restoredGroups = FloatChatController(preferences: defaults)
        guard restoredGroups.pinnedFirst, restoredGroups.providers[restoredGroups.enabledTabIndices[0]].key == secondPin.key else { return false }
        controller.deleteProvider(controller.providers.firstIndex(where: { $0.key == secondPin.key })!)
        defaults.set(false, forKey: "pinnedFirst")
        guard !controller.providers[controller.enabledTabIndices[0]].isPinned else { return false }
        controller.parkedPages[instantKey] = ParkedPage(view: WKWebView(), parkedAt: .distantPast, isPinned: false)
        controller.parkedPages[pinnedKey] = ParkedPage(view: WKWebView(), parkedAt: .distantPast, isPinned: true)
        controller.prunePages()
        guard controller.chatURL == sessionURL else { return false }
        let hiddenPin = controller.providers.firstIndex(where: { $0.key == pinnedKey })!
        controller.toggleProvider(hiddenPin)
        let beforeUnpin = controller.providers[controller.selectedIndex].key
        controller.unpinProvider(hiddenPin)
        guard controller.savedSessions.isEmpty, controller.providers[controller.selectedIndex].key == beforeUnpin else { return false }
        let now = Date()
        defaults.set(5, forKey: "retentionMinutes")
        guard controller.retentionMinutes(forPinned: true) == 5 else { return false }
        controller.setRetention(1, forPinned: false)
        guard controller.retentionMinutes(forPinned: false) == 1,
              controller.retentionMinutes(forPinned: true) == 5 else { return false }
        for index in 0..<6 {
            controller.parkedPages[String(index)] = ParkedPage(view: WKWebView(), parkedAt: now, isPinned: index == 5)
        }
        controller.prunePages(at: now.addingTimeInterval(59))
        guard controller.parkedPages.count == 6 else { return false }
        controller.prunePages(at: now.addingTimeInterval(60))
        guard Set(controller.parkedPages.keys) == Set(["5"]) else { return false }
        controller.prunePages(at: now.addingTimeInterval(300))
        guard controller.parkedPages.isEmpty, controller.evictionTimer == nil else { return false }
        controller.setRetention(0, forPinned: true)
        controller.parkedPages["immediate"] = ParkedPage(view: WKWebView(), parkedAt: now, isPinned: true)
        controller.prunePages(at: now)
        guard controller.parkedPages.isEmpty, controller.evictionTimer == nil else { return false }
        controller.tearDown()
        print("Checks passed: provider ordering and persistence, URL validation, duplicate rejection, active-provider fallback, deletion and re-adding, independent sessions, pinned URL persistence, group ordering, language headers, unpinning, independent timed retention without a count limit, and immediate release")
        return true
    }
}
#endif

#if DEBUG
extension FloatChatController {
    @MainActor
    private final class LanguageScriptProbe: NSObject, WKNavigationDelegate {
        let controller: FloatChatController
        let defaults: UserDefaults
        let view: WKWebView
        var step = 0
        var finished = false
        var passed = true
        init(controller: FloatChatController, defaults: UserDefaults) {
            self.controller = controller
            self.defaults = defaults
            let config = WKWebViewConfiguration()
            config.websiteDataStore = .nonPersistent()
            controller.configureScripts(config.userContentController)
            view = WKWebView(frame: .zero, configuration: config)
            super.init()
            view.navigationDelegate = self
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.evaluateJavaScript("navigator.language") { [weak self] value, error in
                guard let self else { return }
                let expected = self.step == 0 ? "en-US" : "zh-CN"
                guard error == nil, value as? String == expected else {
                    self.passed = false; self.finished = true; return
                }
                if self.step == 0 {
                    self.step = 1
                    self.defaults.set("zh-Hans", forKey: "appLanguage")
                    self.controller.configureScripts(webView.configuration.userContentController)
                    webView.loadHTMLString("<p>Locale check two</p>", baseURL: nil)
                } else { self.finished = true }
            }
        }
    }
    static func runLanguageSelfTest() -> Bool {
        _ = NSApplication.shared
        let suite = "dev.quickchat.omni.locale-tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("en", forKey: "appLanguage")
        let controller = FloatChatController(preferences: defaults)
        let probe = LanguageScriptProbe(controller: controller, defaults: defaults)
        probe.view.loadHTMLString("<p>Locale check one</p>", baseURL: nil)
        let deadline = Date.now.addingTimeInterval(15)
        while !probe.finished && Date.now < deadline {
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.05))
        }
        probe.view.stopLoading()
        print("WebKit language checks: English and Chinese = \(probe.finished && probe.passed)")
        return probe.finished && probe.passed
    }
}
#endif
