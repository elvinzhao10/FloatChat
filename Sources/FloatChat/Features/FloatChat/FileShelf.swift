import AppKit
import QuickLookUI
import WebKit

/// Session-only references. Staging never sends files to a website.
final class FileShelf: NSView {
    static let rowHeight: CGFloat = 44
    var pickerClosed: (() -> Void)?
    var visibilityChanged: (() -> Void)?
    private(set) var files: [URL] = []
    let bundle = ShelfFileButton()
    private var collection: NSPopover?
    private(set) var rows = NSStackView()
    private var preview: NSPopover?
    private let imageFolder = FileManager.default.temporaryDirectory
        .appendingPathComponent("FloatChat-" + UUID().uuidString, isDirectory: true)
    private var imageNumber = 0
    private var ownedImages = Set<URL>()
    private var copiedImages = Set<URL>()
    private var copiedRevision: Int?

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: Self.rowHeight).isActive = true
        bundle.wantsLayer = true
        bundle.target = self
        bundle.action = #selector(openBundle)
        bundle.isBordered = false
        bundle.imagePosition = .imageLeading
        bundle.font = .systemFont(ofSize: 13, weight: .medium)
        bundle.lineBreakMode = .byTruncatingMiddle
        bundle.widthAnchor.constraint(lessThanOrEqualToConstant: 210).isActive = true
        let actions = NSStackView(views: [bundle, control("plus", "Add Files or Folders…", #selector(chooseFiles)),
                                         control("xmark", "Clear Shelf", #selector(clear))])
        actions.spacing = 6
        actions.edgeInsets = .init(top: 3, left: 10, bottom: 3, right: 7)
        let surface = floatingControlMaterial(content: actions, radius: 17)
        surface.translatesAutoresizingMaskIntoConstraints = false
        addSubview(surface)
        NSLayoutConstraint.activate([
            surface.centerXAnchor.constraint(equalTo: centerXAnchor),
            surface.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -2),
            surface.heightAnchor.constraint(equalToConstant: 34),
            surface.widthAnchor.constraint(equalTo: actions.widthAnchor)
        ])
        wantsLayer = true
        isHidden = true
        registerForDraggedTypes([.fileURL, .png, .tiff])
        NotificationCenter.default.addObserver(self, selector: #selector(removeTemporaryImages),
            name: NSApplication.willTerminateNotification, object: nil)
    }

    required init?(coder: NSCoder) { nil }

    private func control(_ symbol: String, _ label: String, _ selector: Selector) -> NSButton {
        let button = NSButton(image: NSImage(systemSymbolName: symbol, accessibilityDescription: AppText.t(label))!,
                              target: self, action: selector)
        button.isBordered = false
        button.toolTip = AppText.t(label)
        button.contentTintColor = .labelColor
        button.symbolConfiguration = .init(pointSize: 12, weight: .medium)
        button.heightAnchor.constraint(equalToConstant: 24).isActive = true
        button.widthAnchor.constraint(equalToConstant: 22).isActive = true
        return button
    }

    @objc func chooseFiles() {
        guard let window, window.attachedSheet == nil else { return }
        let picker = NSOpenPanel()
        picker.canChooseDirectories = true
        picker.canChooseFiles = true
        picker.allowsMultipleSelection = true
        picker.beginSheetModal(for: window) { [weak self] result in
            if result == .OK { self?.stage(picker.urls) }
            self?.pickerClosed?()
        }
    }

    static func read(_ board: NSPasteboard) -> [URL] {
        board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }

    static func containsAttachment(_ board: NSPasteboard) -> Bool {
        if board.availableType(from: [.fileURL]) != nil { return true }
        // Rich text copied from a web page may also include a rendered preview.
        return board.availableType(from: [.string, .html, .rtf]) == nil &&
            board.availableType(from: [.png, .tiff]) != nil
    }

    @objc func removeTemporaryImages() {
        for url in ownedImages { try? FileManager.default.removeItem(at: url) }
        if (try? FileManager.default.contentsOfDirectory(atPath: imageFolder.path))?.isEmpty == true {
            try? FileManager.default.removeItem(at: imageFolder)
        }
    }

    @discardableResult
    func pasteAttachment(_ board: NSPasteboard) -> Bool {
        if board.availableType(from: [.fileURL]) != nil { return stage(Self.read(board)) }
        guard Self.containsAttachment(board) else { return false }
        let png = board.data(forType: .png) ?? board.data(forType: .tiff).flatMap {
            NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:])
        }
        guard let png, NSBitmapImageRep(data: png) != nil else { return false }
        do {
            try FileManager.default.createDirectory(at: imageFolder, withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
            imageNumber += 1
            let url = imageFolder.appendingPathComponent(AppText.t("Pasted Image") + " \(imageNumber).png")
            try png.write(to: url, options: .atomic)
            ownedImages.insert(url)
            return stage([url])
        } catch {
            NSSound.beep()
            return false
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        sender.draggingSource is ShelfFileButton || !sender.draggingSourceOperationMask.contains(.copy) ? [] : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        pasteAttachment(sender.draggingPasteboard)
    }

    @discardableResult
    func stage(_ urls: [URL]) -> Bool {
        // Keep a directory as a single Finder item. Never enumerate its contents.
        let accepted = urls.filter { url in
            guard url.isFileURL, let type = try? url.resourceValues(forKeys: [.isRegularFileKey, .isDirectoryKey]) else { return false }
            return type.isRegularFile == true || type.isDirectory == true
        }
        guard !accepted.isEmpty else { return false }
        var known = Set(files.map(\.standardizedFileURL.path))
        let additions = accepted.filter { known.insert($0.standardizedFileURL.path).inserted }
        guard !additions.isEmpty else { return true }
        files.append(contentsOf: additions)
        rebuild()
        bundle.animateReveal(from: 0.88, bounce: 0.35, duration: 0.24)
        return true
    }

    @objc func clear() {
        files.removeAll()
        rebuild()
    }

    private func rebuild() {
        preview?.close()
        // Remove only shelf-owned previews. Never delete a user-supplied file.
        // A copied bundle contains file URLs. Keep its images usable after Clear Shelf.
        if copiedRevision != NSPasteboard.general.changeCount { copiedImages.removeAll() }
        for url in ownedImages.subtracting(files).subtracting(copiedImages) {
            try? FileManager.default.removeItem(at: url)
            ownedImages.remove(url)
        }
        if ownedImages.isEmpty && imageNumber > 0 { removeTemporaryImages() }
        let editing = collection?.isShown == true && files.count > 1
        if !editing {
            collection?.close()
            collection = nil
        }
        rows = NSStackView()
        let changed = isHidden != files.isEmpty
        isHidden = files.isEmpty
        bundle.urls = files
        if let first = files.first {
            let single = files.count == 1
            bundle.title = "  " + (single ? first.lastPathComponent : "\(files.count) " + AppText.t("items"))
            bundle.image = Self.stackIcon(files)
            bundle.toolTip = single ? AppText.t("Click to preview or drag to a chat") : AppText.t("Click to see items or drag all")
            bundle.setAccessibilityLabel(bundle.title)
            bundle.menu = fileMenu(files)
        } else {
            bundle.menu = nil
            bundle.image = nil
        }
        if editing, let collection { populate(collection) }
        if changed { visibilityChanged?() }
        window?.contentView?.layoutSubtreeIfNeeded()
    }

    private static func stackIcon(_ urls: [URL]) -> NSImage {
        let icons = urls.prefix(3).map { NSWorkspace.shared.icon(forFile: $0.path) }
        return NSImage(size: NSSize(width: 22 + 5 * (icons.count - 1), height: 26), flipped: false) { _ in
            for (index, image) in icons.enumerated().reversed() {
                image.draw(in: NSRect(x: index * 5, y: index + 1, width: 22, height: 22))
            }
            return true
        }
    }

    private func fileMenu(_ urls: [URL]) -> NSMenu {
        let menu = NSMenu()
        let folder = imageFolder
        menu.addItem(ActionMenuItem(AppText.t(urls.count == 1 ? "Copy" : "Copy All Items")) { [weak self] in
            NSPasteboard.general.clearContents()
            if urls.count == 1, urls[0].deletingLastPathComponent() == folder,
               let image = NSImage(contentsOf: urls[0]) {
                NSPasteboard.general.writeObjects([image])
            } else {
                if NSPasteboard.general.writeObjects(urls as [NSURL]), let self {
                    self.copiedImages = self.ownedImages.intersection(urls)
                    self.copiedRevision = NSPasteboard.general.changeCount
                }
            }
        })
        menu.addItem(ActionMenuItem(AppText.t("Show in Finder")) {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        })
        return menu
    }

    @objc func openBundle() {
        guard !files.isEmpty else { return }
        if files.count == 1 { showPreview(bundle); return }
        if collection?.isShown == true { collection?.close(); return }
        let popover = NSPopover()
        popover.behavior = .transient
        populate(popover)
        collection = popover
        popover.show(relativeTo: bundle.bounds, of: bundle, preferredEdge: .minY)
    }

    private func populate(_ popover: NSPopover) {
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 286, height: min(6, files.count) * 36 + 16))
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        rows = NSStackView()
        rows.orientation = .vertical
        rows.spacing = 0
        rows.edgeInsets = .init(top: 8, left: 12, bottom: 8, right: 12)
        let grouped = Dictionary(grouping: files, by: \.lastPathComponent)
        for url in files {
            let file = ShelfFileButton(title: url.lastPathComponent, target: self, action: #selector(showPreview(_:)))
            file.urls = [url]
            file.onDrag = { [weak popover] in popover?.close() }
            file.menu = fileMenu([url])
            file.alignment = .left
            let duplicate = (grouped[url.lastPathComponent]?.count ?? 0) > 1
            let parent = url.deletingLastPathComponent().lastPathComponent
            file.title = "  " + (duplicate ? parent + "/" : "") + url.lastPathComponent
            file.image = NSWorkspace.shared.icon(forFile: url.path).copy() as? NSImage
            file.image?.size = NSSize(width: 16, height: 16)
            file.imagePosition = .imageLeading
            file.isBordered = false
            file.font = .systemFont(ofSize: 12, weight: .medium)
            file.lineBreakMode = .byTruncatingMiddle
            file.widthAnchor.constraint(equalToConstant: 230).isActive = true
            file.toolTip = url.path + "\n" + AppText.t("Click to preview or drag to a chat")
            let remove = control("xmark.circle.fill", "Remove from Shelf", #selector(removeFile(_:)))
            remove.setAccessibilityLabel(AppText.t("Remove from Shelf") + " · " + url.lastPathComponent)
            remove.tag = rows.arrangedSubviews.count
            let chip = NSStackView(views: [file, remove])
            chip.heightAnchor.constraint(equalToConstant: 36).isActive = true
            rows.addArrangedSubview(chip)
        }
        rows.setFrameSize(rows.fittingSize)
        rows.layoutSubtreeIfNeeded()
        scroll.documentView = rows
        rows.scrollToVisible(rows.arrangedSubviews[0].frame)
        let controller = NSViewController()
        controller.view = scroll
        popover.contentViewController = controller
        popover.contentSize = scroll.frame.size
    }

    @objc private func removeFile(_ button: NSButton) {
        guard files.indices.contains(button.tag) else { return }
        files.remove(at: button.tag)
        rebuild()
    }

    @objc private func showPreview(_ sender: ShelfFileButton) {
        guard let url = sender.urls.first, FileManager.default.fileExists(atPath: url.path) else { NSSound.beep(); return }
        preview?.close()
        let controller = NSViewController()
        let view = QLPreviewView(frame: NSRect(x: 0, y: 0, width: 360, height: 320), style: .compact)!
        view.previewItem = url as NSURL
        controller.view = view
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = controller
        popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
        preview = popover
    }
}

final class ShelfFileButton: NSButton, NSDraggingSource {
    var urls: [URL] = []
    var onDrag: (() -> Void)?

    func dragItems(at point: NSPoint) -> [NSDraggingItem] {
        guard urls.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) else { return [] }
        return urls.map { url in
            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            item.setDraggingFrame(NSRect(x: point.x - 18, y: point.y - 18, width: 36, height: 36),
                                  contents: NSWorkspace.shared.icon(forFile: url.path))
            return item
        }
    }

    override func mouseDown(with event: NSEvent) {
        guard !urls.isEmpty else { return }
        while let next = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if next.type == .leftMouseUp {
                if bounds.contains(convert(next.locationInWindow, from: nil)) { performClick(nil) }
                return
            }
            if hypot(next.locationInWindow.x - event.locationInWindow.x, next.locationInWindow.y - event.locationInWindow.y) < 4 { continue }
            let items = dragItems(at: convert(next.locationInWindow, from: nil))
            guard !items.isEmpty else { NSSound.beep(); return }
            let session = beginDraggingSession(with: items, event: next, source: self)
            session.draggingFormation = .stack
            onDrag?()
            session.animatesToStartingPositionsOnCancelOrFail = true
            return
        }
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
}

/// The upper half stages local files. The lower half and all drags from the shelf
/// use the website's original drop handlers, including its attachment picker.
final class ShelfWebView: WKWebView {
    weak var shelf: FileShelf?
    private var staging = false
    private var hint: NSView?

    /// Send a real paste to WebKit. A site that consumes the event or inserts
    /// content keeps ownership. If it does neither, offer the same item locally.
    func pasteAttachment(from board: NSPasteboard) -> Bool {
        guard let shelf else { return false }
        let revision = board.changeCount
        let pageURL = url
        if board.availableType(from: [.fileURL]) != nil,
           FileShelf.read(board).contains(where: { $0.hasDirectoryPath }) {
            return shelf.pasteAttachment(board)
        }
        callAsyncJavaScript("""
            return await new Promise(resolve => {
                let inserted = false;
                const input = event => { if (event.isTrusted) inserted = true; };
                const finish = accepted => {
                    clearTimeout(timer);
                    window.removeEventListener('paste', paste, true);
                    window.removeEventListener('input', input, true);
                    resolve(accepted);
                };
                const paste = event => {
                    if (!event.isTrusted) return;
                    setTimeout(() => finish(event.defaultPrevented || inserted), 0);
                };
                const timer = setTimeout(() => finish(inserted), 600);
                window.addEventListener('paste', paste, true);
                window.addEventListener('input', input, true);
            });
            """, arguments: [:], in: nil, in: .defaultClient) { [weak self, weak shelf] result in
                guard let self, let shelf, self.url == pageURL, self.window?.isVisible == true,
                      board.changeCount == revision, case .success(let accepted) = result,
                      accepted as? Bool == false else { return }
                shelf.pasteAttachment(board)
            }
        return tryToPerform(#selector(NSText.paste(_:)), with: self)
    }

    func targetsShelf(_ point: NSPoint) -> Bool {
        bounds.contains(point) && (isFlipped ? point.y < bounds.midY : point.y >= bounds.midY)
    }

    func showShelfHint(_ show: Bool) {
        guard show != (hint != nil) else { return }
        hint?.removeFromSuperview()
        hint = nil
        guard show, let root = window?.contentView else { return }
        let label = NSTextField(labelWithString: AppText.t("Drop to keep on shelf"))
        label.font = .systemFont(ofSize: 15, weight: .semibold)
        let icon = NSImageView(image: NSImage(systemSymbolName: "tray.and.arrow.down.fill", accessibilityDescription: nil)!)
        icon.contentTintColor = .controlAccentColor
        let row = NSStackView(views: [icon, label])
        row.edgeInsets = .init(top: 14, left: 20, bottom: 14, right: 20)
        let badge = floatingControlMaterial(content: row, radius: 23)
        let host = DropHint(frame: .init(origin: .zero, size: row.fittingSize))
        host.wantsLayer = true
        badge.frame = host.bounds
        host.addSubview(badge)
        let center = convert(NSPoint(x: bounds.midX, y: bounds.midY + (isFlipped ? -1 : 1) * bounds.height / 4), to: root)
        host.setFrameOrigin(NSPoint(x: center.x - host.bounds.midX, y: center.y - host.bounds.midY))
        root.addSubview(host)
        hint = host
        host.animateReveal(from: 0.9, bounce: 0.22, duration: 0.19)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil {
            staging = false
            showShelfHint(false)
        }
        super.viewWillMove(toWindow: newWindow)
    }

    private func accepts(_ sender: NSDraggingInfo) -> Bool {
        shelf != nil && !(sender.draggingSource is ShelfFileButton)
            && sender.draggingSourceOperationMask.contains(.copy)
            && sender.draggingPasteboard.availableType(from: [.fileURL]) != nil
            && targetsShelf(convert(sender.draggingLocation, from: nil))
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        staging = accepts(sender)
        showShelfHint(staging)
        return staging ? .copy : super.draggingEntered(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        if staging != accepts(sender) {
            if !staging { super.draggingExited(sender) }
            return draggingEntered(sender)
        }
        return staging ? .copy : super.draggingUpdated(sender)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        if !staging { super.draggingExited(sender) }
        staging = false
        showShelfHint(false)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        staging || super.prepareForDragOperation(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard staging else { return super.performDragOperation(sender) }
        showShelfHint(false)
        return shelf?.stage(FileShelf.read(sender.draggingPasteboard)) ?? false
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        if !staging { super.concludeDragOperation(sender) }
        staging = false
        showShelfHint(false)
    }
}

private final class DropHint: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
