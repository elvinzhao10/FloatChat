import AppKit

private final class OverviewDismissArea: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return hit === self ? nil : hit
    }
}

private final class OverviewClipView: NSClipView {
    override var isFlipped: Bool { true }
}

private final class OverviewRowButton: NSButton {
    var actions: (() -> NSMenu?)?
    override func menu(for event: NSEvent) -> NSMenu? { actions?() }
    var current = false
    private var hoverArea: NSTrackingArea?
    override var acceptsFirstResponder: Bool { true }

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        scrollToVisible(bounds)
        highlightRow(false, focused: true)
        return true
    }

    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        highlightRow(false, focused: false)
        return true
    }

    override func keyDown(with event: NSEvent) {
        guard event.modifierFlags.intersection([.control, .command, .option, .shift]).isEmpty else {
            super.keyDown(with: event)
            return
        }
        switch event.keyCode {
        case 36, 76:
            if !event.isARepeat { sendAction(action, to: target) }
        case 53:
            window?.cancelOperation(nil)
        default:
            super.keyDown(with: event)
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect],
                                  owner: self, userInfo: nil)
        hoverArea = area
        addTrackingArea(area)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        highlightRow(false)
    }

    override func mouseEntered(with event: NSEvent) { highlightRow(true) }
    override func mouseExited(with event: NSEvent) { highlightRow(false) }

    func highlightRow(_ hovered: Bool, focused: Bool? = nil) {
        guard let layer else { return }
        let alpha: CGFloat = (current ? 0.08 : 0) + (hovered ? 0.06 : 0)
        let previous = layer.presentation()?.backgroundColor
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let navigating = focused ?? (window?.firstResponder === self)
            layer.backgroundColor = navigating && !current
                ? NSColor.controlAccentColor.withAlphaComponent(0.22).cgColor
                : NSColor.labelColor.withAlphaComponent(alpha).cgColor
        }
        guard let previous, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let fade = CABasicAnimation(keyPath: "backgroundColor")
        fade.fromValue = previous
        fade.toValue = layer.backgroundColor
        fade.duration = hovered ? 0.08 : 0.14
        layer.add(fade, forKey: "rowHighlight")
    }
}

private final class OverviewRowCell: NSButtonCell {
    override func drawInterior(withFrame cellFrame: NSRect, in controlView: NSView) {
        var content = cellFrame.insetBy(dx: 9, dy: 0)
        if (controlView as? OverviewRowButton)?.current == true {
            let mark = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 12, weight: .bold))?
                .withSymbolConfiguration(.init(paletteColors: [.controlAccentColor]))
            mark?.draw(in: NSRect(x: content.maxX - 14, y: content.midY - 7, width: 14, height: 14),
                       from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            content.size.width -= 20
        }
        super.drawInterior(withFrame: content, in: controlView)
    }
}

extension FloatChatController {
    @objc func toggleChatOverview() {
        if overviewPage != nil {
            closeChatOverview()
            focusSelectedPage()
            return
        }
        guard let panel, let root = panel.contentView, let anchor = overviewButton, panel.attachedSheet == nil else { return }
        let overlay = OverviewDismissArea(frame: root.bounds)
        overlay.wantsLayer = true
        overlay.autoresizingMask = [.width, .height]
        root.addSubview(overlay, positioned: .above, relativeTo: nil)
        overviewOverlay = overlay
        let page = NSView()
        let material = floatingControlMaterial(content: page, radius: 18)
        overlay.addSubview(material)
        material.translatesAutoresizingMaskIntoConstraints = false
        let alignment = material.centerXAnchor.constraint(equalTo: anchor.centerXAnchor)
        alignment.priority = .defaultLow
        let height = material.heightAnchor.constraint(equalToConstant: 360)
        height.priority = .defaultHigh
        overviewHeight = height
        NSLayoutConstraint.activate([
            alignment, height, material.widthAnchor.constraint(equalToConstant: 272),
            material.leadingAnchor.constraint(greaterThanOrEqualTo: overlay.leadingAnchor, constant: 10),
            material.trailingAnchor.constraint(lessThanOrEqualTo: overlay.trailingAnchor, constant: -10),
            material.topAnchor.constraint(equalTo: anchor.bottomAnchor, constant: 8),
            material.bottomAnchor.constraint(lessThanOrEqualTo: overlay.bottomAnchor, constant: -10)
        ])
        panel.onPointerDown = { [weak self, weak anchor, weak material] point in
            guard let self, let material, let anchor,
                  !material.bounds.contains(material.convert(point, from: nil)),
                  !anchor.bounds.contains(anchor.convert(point, from: nil)) else { return }
            if let title = self.chatTitle, !title.isHidden, title.bounds.contains(title.convert(point, from: nil)) { return }
            self.closeChatOverview()
            self.panel?.keyboardPage = self.webView
        }
        anchor.symbolConfiguration = .init(pointSize: 15, weight: .bold)
        anchor.setAccessibilityValue(true)
        anchor.contentTintColor = .controlAccentColor
        page.wantsLayer = true
        page.layer?.cornerRadius = 18
        overviewPage = page
        applySurfaceAppearance()
        if let webView { panel.detachKeyboardFromPage(webView) }
        refreshChatOverview()
        root.layoutSubtreeIfNeeded()
        let source = overlay.convert(NSPoint(x: anchor.bounds.midX, y: anchor.bounds.midY), from: anchor)
        overlay.animateReveal(from: 0.90, bounce: 0.25, duration: 0.24, origin: source)
    }

    func closeChatOverview() {
        panel?.onPointerDown = nil
        panel?.onOverviewArrow = nil
        overviewButton?.symbolConfiguration = .init(pointSize: 15, weight: .semibold)
        overviewButton?.setAccessibilityValue(false)
        overviewButton?.contentTintColor = .labelColor
        overviewOverlay?.removeFromSuperview()
        overviewHeight = nil
        self.overviewPage = nil
    }

    func refreshChatOverview() {
        guard let page = overviewPage else { return }
        page.subviews.forEach { $0.removeFromSuperview() }
        let heading = NSTextField(labelWithString: AppText.t("Chat Overview"))
        heading.font = .systemFont(ofSize: 15, weight: .semibold)
        let done = NSButton(image: NSImage(systemSymbolName: "xmark", accessibilityDescription: AppText.t("Done"))!, target: self, action: #selector(toggleChatOverview))
        done.isBordered = false
        done.toolTip = AppText.t("Done")
        let scroll = NSScrollView()
        scroll.contentView = OverviewClipView()
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.contentView.drawsBackground = false
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        let rows = NSStackView()
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 3
        for pinned in pinnedFirst ? [true, false] : [false, true] {
            let indices = enabledTabIndices.filter { providers[$0].isPinned == pinned }
            guard !indices.isEmpty else { continue }
            let groupName = AppText.t(pinned ? "Pinned Conversations" : "Instant Chats")
            let section = NSImageView()
            section.image = NSImage(systemSymbolName: pinned ? "pin.fill" : "bubble.left", accessibilityDescription: groupName)
            section.symbolConfiguration = .init(pointSize: 11, weight: .medium)
            section.contentTintColor = .secondaryLabelColor
            section.toolTip = groupName
            section.setAccessibilityLabel(groupName)
            section.widthAnchor.constraint(equalToConstant: 38).isActive = true
            section.heightAnchor.constraint(equalToConstant: 18).isActive = true
            rows.addArrangedSubview(section)
            for index in indices {
                let provider = providers[index]
                let topic = preview(for: provider)
                let title = topic == AppText.t("New chat") ? provider.name : topic
                let detail = title == provider.name ? nil : provider.name
                let button = OverviewRowButton()
                button.actions = { [weak self] in self?.tabMenu(for: provider) }
                button.cell = OverviewRowCell(textCell: "")
                button.target = self
                button.action = #selector(openOverviewChat(_:))
                button.identifier = NSUserInterfaceItemIdentifier(provider.key)
                button.image = ProviderIcon.image(for: provider.url, size: 20)
                button.imagePosition = .imageLeading
                button.alignment = .left
                button.isBordered = false
                button.focusRingType = .none
                button.wantsLayer = true
                button.layer?.cornerRadius = 9
                button.layer?.cornerCurve = .continuous
                button.current = index == selectedIndex
                button.setAccessibilitySelected(button.current)
                let label = NSMutableAttributedString(string: "  " + title, attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.labelColor])
                if let detail {
                    label.append(NSAttributedString(string: "\n  " + detail, attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]))
                }
                button.attributedTitle = label
                button.cell?.lineBreakMode = .byTruncatingTail
                button.toolTip = [title, detail, provider.url.host].compactMap { $0 }.joined(separator: " — ")
                button.setAccessibilityLabel(button.toolTip)

                rows.addArrangedSubview(button)
                button.highlightRow(false)
                button.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
                button.heightAnchor.constraint(equalToConstant: detail == nil ? 30 : 42).isActive = true
            }
            if let last = rows.arrangedSubviews.last { rows.setCustomSpacing(10, after: last) }
        }
        let add = NSButton(image: NSImage(systemSymbolName: "paperclip", accessibilityDescription: AppText.t("Add Files or Folders…"))!, target: self, action: #selector(chooseShelfFiles))
        add.isBordered = false
        add.toolTip = AppText.t("Add Files or Folders…") + "  ⇧⌘S"
        let more = NSButton(image: NSImage(systemSymbolName: "ellipsis", accessibilityDescription: AppText.t("More Actions"))!, target: self, action: #selector(overviewActions(_:)))
        more.isBordered = false
        more.toolTip = AppText.t("More Actions")
        for button in [add, more, done] {
            button.symbolConfiguration = .init(pointSize: 13, weight: .medium)
            button.contentTintColor = .labelColor
            button.heightAnchor.constraint(equalToConstant: 24).isActive = true
        }
        for view in [heading, add, more, done, scroll] {
            page.addSubview(view)
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        rows.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = rows
        NSLayoutConstraint.activate([
            heading.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 18),
            heading.topAnchor.constraint(equalTo: page.topAnchor, constant: 15),
            add.trailingAnchor.constraint(equalTo: more.leadingAnchor, constant: -6),
            add.centerYAnchor.constraint(equalTo: heading.centerYAnchor),
            add.widthAnchor.constraint(equalToConstant: 24),
            more.trailingAnchor.constraint(equalTo: done.leadingAnchor, constant: -8),
            more.centerYAnchor.constraint(equalTo: heading.centerYAnchor),
            more.widthAnchor.constraint(equalToConstant: 24),
            done.trailingAnchor.constraint(equalTo: page.trailingAnchor, constant: -16),
            done.centerYAnchor.constraint(equalTo: heading.centerYAnchor),
            scroll.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 14),
            scroll.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: done.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: page.bottomAnchor, constant: -12),
            rows.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            rows.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            rows.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor)
        ])
        overviewHeight?.constant = min(500, rows.fittingSize.height + 66)
        page.window?.contentView?.layoutSubtreeIfNeeded()
        // A toolbar click or a web page can reclaim first responder after opening.
        // Keep arrows scoped to this overview and fall back to the active chat.
        panel?.onOverviewArrow = { [weak rows, weak panel] step in
            guard let panel, let rows else { return }
            let buttons = rows.arrangedSubviews.compactMap { $0 as? OverviewRowButton }
            guard let index = buttons.firstIndex(where: { $0 === panel.firstResponder })
                    ?? buttons.firstIndex(where: { $0.current }) else { return }
            let next = buttons[(index + step + buttons.count) % buttons.count]
            panel.makeFirstResponder(next)
        }
        if let current = rows.arrangedSubviews.first(where: { $0.identifier?.rawValue == providers[selectedIndex].key }) {
            current.scrollToVisible(current.bounds)
            panel?.makeFirstResponder(current)
        }
    }

    @objc private func overviewActions(_ sender: NSButton) {
        let menu = NSMenu()
        let strip = ActionMenuItem(AppText.t("Show Tab Strip")) { [weak self] in
            guard let self else { return }
            self.preferences.set(!self.showsTabStrip, forKey: "showTabStrip")
            self.updateTabLayout()
        }
        strip.state = showsTabStrip ? .on : .off
        menu.addItem(strip)
        let sizing = ActionMenuItem(AppText.t("Dynamic Window Size")) { [weak self] in
            guard let self else { return }
            self.preferences.set(!self.dynamicSizing, forKey: "dynamicSizing")
            self.fitChatWindow()
        }
        sizing.state = dynamicSizing ? .on : .off
        menu.addItem(sizing)
        menu.addItem(ActionMenuItem(AppText.t("Reset Window Size")) { [weak self] in self?.panel?.resetSize() })
        menu.addItem(ActionMenuItem(AppText.t("Expand or Restore")) { [weak self] in self?.panel?.toggleMaximize() })
        menu.addItem(.separator())
        menu.addItem(ActionMenuItem(AppText.t("Add Another Account")) { [weak self] in
            guard let self else { return }
            self.closeChatOverview()
            self.addAccount(for: self.providers[self.selectedIndex])
        })
        if FileShelf.containsAttachment(.general) {
            menu.addItem(ActionMenuItem(AppText.t("Paste to Shelf")) { [weak self] in
                guard let self else { return }
                self.closeChatOverview()
                self.shelf?.pasteAttachment(.general)
                self.focusSelectedPage()
            })
        }
        if let last = downloadResults.first(where: { $0.error == nil && FileManager.default.fileExists(atPath: $0.url.path) }) {
            menu.addItem(ActionMenuItem(AppText.t("Stage Last Download")) { [weak self] in
                self?.closeChatOverview()
                self?.shelf?.stage([last.url])
                self?.focusSelectedPage()
            })
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.maxY), in: sender)
    }

    @objc private func openOverviewChat(_ sender: NSButton) {
        guard let key = sender.identifier?.rawValue, let index = providers.firstIndex(where: { $0.key == key }) else { return }
        selectProvider(index)
    }
}
