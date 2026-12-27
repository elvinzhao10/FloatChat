import SwiftUI

final class QuickStartPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "w", let parent = sheetParent {
            parent.endSheet(self, returnCode: .cancel)
            return true
        }
        if flags == [.command, .shift], event.charactersIgnoringModifiers?.lowercased() == "f",
           let parent = sheetParent {
            parent.endSheet(self, returnCode: .openOverview)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let parent = sheetParent {
            let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
            if flags.isEmpty && (event.keyCode == 53 || event.keyCode == 36) {
                parent.endSheet(self, returnCode: event.keyCode == 53 ? .cancel : .OK)
                return
            }
        }
        super.sendEvent(event)
    }
}

private extension NSApplication.ModalResponse {
    static let openOverview = NSApplication.ModalResponse(rawValue: 101)
}

/// A single native sheet, shared by first launch and Settings.
private struct QuickStart: View {
    let shortcutEnabled: Bool
    let finish: (NSApplication.ModalResponse) -> Void

    private func tip(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .frame(width: 24, height: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(AppText.t(title)).font(.headline)
                Text(AppText.t(detail)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(AppText.t("Welcome to FloatChat")).font(.title2.bold())
            tip("sidebar.left", "Choose a chat",
                "Press ⇧⌘F to see all chats. Choose a site and sign in with your usual account.")
            tip("pin", "Keep a conversation",
                "Click the pin to save a chat. Right-click its tab to rename it.")
            tip("paperclip", "Keep files handy",
                "Drop files on the top half of the window, then drag them into a chat or Finder.")
            tip("menubar.rectangle", AppText.t("Show or hide FloatChat") + "  " + Shortcut.load().displayString,
                shortcutEnabled ? "Press the shortcut from any app. You can also choose Open Chat in the menu bar."
                    : "Use Open Chat in the menu bar, or enable the shortcut in General.")
            Divider()
            HStack {
                Button(AppText.t("Shortcut Settings…")) { finish(.continue) }
                Spacer()
                Button(AppText.t("Done")) { finish(.OK) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 376)
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension FloatChatController {
    func offerQuickStart() {
        guard !preferences.bool(forKey: "didShowQuickStart"), let panel, panel.isVisible,
              panel.attachedSheet == nil else { return }
        presentQuickStart(on: panel)
        preferences.set(true, forKey: "didShowQuickStart")
    }

    func presentQuickStart(on parent: NSWindow) {
        guard parent.attachedSheet == nil else { return }
        let sheet = QuickStartPanel(contentRect: .zero,
                                    styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
                                    backing: .buffered, defer: false)
        sheet.appearance = parent === panel ? chromeView?.effectiveAppearance : parent.effectiveAppearance
        sheet.title = AppText.t("Welcome to FloatChat")
        sheet.titleVisibility = .hidden
        sheet.titlebarAppearsTransparent = true
        sheet.hidesOnDeactivate = false
        let enabled = shortcutControls?().first { $0.id == "miniChat" }?.checked == true
        let host = NSHostingView(rootView: QuickStart(shortcutEnabled: enabled) { [weak sheet] response in
            guard let sheet else { return }
            sheet.sheetParent?.endSheet(sheet, returnCode: response)
        })
        sheet.contentView = host
        sheet.setContentSize(host.fittingSize)
        parent.beginSheet(sheet) { [weak self, weak parent] response in
            guard let self else { return }
            if response == .continue {
                self.openShortcutSettings()
            } else if response == .openOverview {
                // AppKit clears attachedSheet after this completion returns.
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    if self.panel?.isVisible != true { self.show() }
                    self.panel?.makeKeyAndOrderFront(nil)
                    if self.overviewPage == nil { self.toggleChatOverview() }
                }
            } else if parent === self.panel, parent?.isVisible == true {
                self.focusSelectedPage()
            }
        }
    }
}
