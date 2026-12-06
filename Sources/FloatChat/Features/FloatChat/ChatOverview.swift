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

private final class OverviewRowCell: NSButtonCell {
    override func drawInterior(withFrame cellFrame: NSRect, in controlView: NSView) {
        super.drawInterior(withFrame: cellFrame.insetBy(dx: 9, dy: 0), in: controlView)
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
    }

    func closeChatOverview() {
        panel?.onPointerDown = nil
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
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        let rows = NSStackView()
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 3
        for pinned in [true, false] {
            let indices = enabledTabIndices.filter { providers[$0].isPinned == pinned }
            guard !indices.isEmpty else { continue }
            let groupName = AppText.t(pinned ? "Pinned Conversations" : "Instant Chats")
            let section = NSImageView()
            section.image = NSImage(systemSymbolName: pinned ? "pin.fill" : "bubble.left", accessibilityDescription: groupName)
            section.symbolConfiguration = .init(pointSize: 11, weight: .medium)
            section.contentTintColor = .secondaryLabelColor
            section.toolTip = groupName
            section.setAccessibilityLabel(groupName)
            rows.addArrangedSubview(section)
            for index in indices {
                let provider = providers[index]
                let topic = preview(for: provider)
                let title = topic == AppText.t("New chat") ? provider.name : topic
                let detail = title == provider.name ? nil : provider.name
                let button = NSButton()
                button.cell = OverviewRowCell(textCell: "")
                button.target = self
                button.action = #selector(openOverviewChat(_:))
                button.identifier = NSUserInterfaceItemIdentifier(provider.key)
                button.image = ProviderIcon.image(for: provider.url, size: 20)
                button.imagePosition = .imageLeading
                button.alignment = .left
                button.isBordered = false
                button.wantsLayer = true
                button.layer?.cornerRadius = 7
                let backing = index == selectedIndex ? NSColor.labelColor.withAlphaComponent(0.08) : NSColor.clear
                button.layer?.backgroundColor = backing.cgColor
                let label = NSMutableAttributedString(string: title, attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.labelColor])
                if let detail {
                    label.append(NSAttributedString(string: "\n" + detail, attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]))
                }
                button.attributedTitle = label
                button.cell?.lineBreakMode = .byTruncatingTail
                button.toolTip = [title, detail, provider.url.host].compactMap { $0 }.joined(separator: " — ")
                button.setAccessibilityLabel(button.toolTip)

                rows.addArrangedSubview(button)
                button.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
                button.heightAnchor.constraint(equalToConstant: detail == nil ? 27 : 39).isActive = true
            }
            if let last = rows.arrangedSubviews.last { rows.setCustomSpacing(10, after: last) }
        }
        for view in [heading, done, scroll] {
            page.addSubview(view)
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        rows.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = rows
        NSLayoutConstraint.activate([
            heading.leadingAnchor.constraint(equalTo: page.leadingAnchor, constant: 18),
            heading.topAnchor.constraint(equalTo: page.topAnchor, constant: 15),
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
        overviewHeight?.constant = min(392, rows.fittingSize.height + 64)
        panel?.makeFirstResponder(done)
    }

    @objc private func openOverviewChat(_ sender: NSButton) {
        guard let key = sender.identifier?.rawValue, let index = providers.firstIndex(where: { $0.key == key }) else { return }
        closeChatOverview()
        selectProvider(index)
        focusSelectedPage()
    }
}
