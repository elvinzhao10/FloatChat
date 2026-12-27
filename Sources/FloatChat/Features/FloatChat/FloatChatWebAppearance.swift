import AppKit
import WebKit

extension FloatChatController {
    func observePageColor(_ view: WKWebView) {
        pageURLObservation = view.observe(\.url, options: [.new]) { [weak self] view, _ in
            MainActor.assumeIsolated {
                guard let self, self.webView === view else { return }
                self.applySurfaceAppearance()
                self.dictationPreview.checkAddress(in: view)
                self.rememberPinnedPage()
                self.updateWebsiteIdentity()
                self.requestPageAppearance(for: view)
            }
        }
        pageTitleObservation = view.observe(\.title, options: [.new]) { [weak self] view, _ in
            MainActor.assumeIsolated { if self?.webView === view { self?.rememberPinnedPage(); self?.updateTabPreviews() } }
        }
        pageColorObservation = view.observe(\.underPageBackgroundColor, options: [.initial, .new]) { [weak self] view, _ in
            MainActor.assumeIsolated { self?.syncPageChrome(view) }
        }
    }

    /// WebKit reports the page canvas color as it changes, including website theme switches.
    /// Match the native controls to that canvas without changing the site's layout or DOM.
    private func syncPageChrome(_ webView: WKWebView) {
        if let color = webView.underPageBackgroundColor,
           effectivePanelTranslucency == 0 || color.alphaComponent == 1 {
            setSurfaceColor(color)
        }
        requestPageAppearance(for: webView)
    }

    func requestPageAppearance(for view: WKWebView) {
        guard view === webView, pageAppearanceTimer == nil else { return }
        pageAppearanceTimer = Timer.scheduledTimer(withTimeInterval: 0.035, repeats: false) { [weak self, weak view] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.pageAppearanceTimer = nil
                if let view { self.matchPageEdge(view) }
            }
        }
    }

    func cancelPageAppearance() {
        pageAppearanceTimer?.invalidate()
        pageAppearanceTimer = nil
    }

    private func setSurfaceColor(_ color: NSColor) {
        guard surfaceColor != color else { return }
        surfaceColor = color
        applySurfaceAppearance()
    }
    // Keep the startup and live rules together so reloads and in-page navigation agree.
    static let canvasStylesheet = #"""
        const canvasStyleID = 'floatchat-canvas';
        const installCanvasStyle = (drawerTint = '32, 32, 32') => {
            const host = location.hostname;
            // Match app-owned markers with enough specificity to override provider theme utilities.
            const canvas = ':is(#floatchat-canvas, [data-floatchat-canvas])';
            const backdrop = ':is(#floatchat-canvas, [data-floatchat-composer-backdrop])';
            const drawer = ':is(#floatchat-canvas, [data-floatchat-drawer])';
            const before = ':is(#floatchat-canvas, [data-floatchat-clear-before])::before';
            const after = ':is(#floatchat-canvas, [data-floatchat-clear-after])::after';
            let rules = ':root { --floatchat-header-alpha:' + (globalThis.floatChatHeaderAlpha ?? .8) + '; }'
                + 'html:root, html:root body, ' + canvas + ' { background-color: transparent !important; background-image: none !important; }'
                + [backdrop, before, after].join(', ') + ' { background: none !important; -webkit-backdrop-filter: none !important; backdrop-filter: none !important; box-shadow: none !important; }'
                + drawer + ' { background-color: rgb(' + drawerTint + ') !important; }';
            if (host === 'chatgpt.com' || host === 'www.chatgpt.com') {
                // These monochrome controls can have a foreground intended for the
                // site's original canvas even after the header backing has changed.
                const ink = '[data-floatchat-header-ink]';
                const iconButton = ':is(button, [role="button"]):is([aria-label*="sidebar" i], [aria-label*="temporary" i], [aria-label*="侧边栏"], [aria-label*="临时"], [data-testid*="sidebar" i], [data-testid*="temporary" i])';
                const icon = ink + ' ' + iconButton + ' svg:not(:where(aside *, nav *, dialog *, [role="dialog"] *))';
                rules += ink + '[data-floatchat-header-ink="light"] { --floatchat-icon-ink:#f4f4f5; }'
                    + ink + '[data-floatchat-header-ink="dark"] { --floatchat-icon-ink:#222326; }'
                    + icon + ' { color:var(--floatchat-icon-ink) !important; }'
                    + icon + ':is([stroke]:not([stroke="none"])), ' + icon + ' [stroke]:not([stroke="none"]) { stroke:var(--floatchat-icon-ink) !important; }'
                    + icon + ':not([fill="none"], [fill="transparent"]), ' + icon + ' [fill]:not([fill="none"], [fill="transparent"]) { fill:var(--floatchat-icon-ink) !important; }';
                // Decorative footer layers can have pointer-events:none and paint via pseudo-elements.
                const footer = ':is(#thread-bottom, #thread-bottom-container, [data-thread-scroll-footer])';
                const paint = footer + ' :is(div, span):is([aria-hidden="true"], .pointer-events-none):empty';
                // ChatGPT paints the lower half of the card and the space below it on
                // an outer wrapper's pseudo-elements. The wrapper can span the viewport.
                // Override only their paint token; preserve the card and its controls.
                const dock = ':has([data-thread-composer-backdrop] [data-composer-body])';
                rules += dock + '::before, ' + dock + '::after { --color-surface: transparent !important; }';
                // On the start page the backdrop can paint its own full-width rectangle.
                // The separate rounded composer owns the input and its opaque fill.
                const composerShell = '[data-thread-composer-backdrop]:not([data-composer-body]):has([data-composer-body])';
                const edges = [composerShell, composerShell + '::before', composerShell + '::after', footer, footer + '::before', footer + '::after',
                    paint, paint + '::before', paint + '::after'];
                rules += edges.join(', ') + ' { background: none !important; backdrop-filter: none !important; box-shadow: none !important; }';
            }
            // Blur fine detail behind the toolbar, with an opaque fallback for older renderers.
            // Use the site's canvas tint only when it provides a clear contrast with the toolbar ink.
            const [red, green, blue] = drawerTint.split(',').map(Number);
            const luminance = red * .2126 + green * .7152 + blue * .0722;
            const darkTint = luminance < 85 ? drawerTint : '30,30,30';
            const lightTint = luminance > 190 ? drawerTint : '250,250,250';
            const bar = ':is(#floatchat-canvas, [data-floatchat-bar])';
            rules += bar + '[data-floatchat-bar="dark"] { background: rgb(38,38,38) !important; }'
                + bar + '[data-floatchat-bar="light"] { background: rgb(250,250,250) !important; }';
            // Applying a filter to the header itself makes it a containing block for
            // fixed descendants (including slide-out sidebars). Blur only a paint layer.
            rules += '@supports (backdrop-filter:blur(1px)) or (-webkit-backdrop-filter:blur(1px)) {'
                + bar + '[data-floatchat-frost] { background:transparent !important; }'
                + bar + '[data-floatchat-frost]::before { content:""; position:absolute; inset:0;'
                + 'z-index:-1; pointer-events:none; border-radius:inherit;'
                + 'backdrop-filter:blur(16px) saturate(85%); -webkit-backdrop-filter:blur(16px) saturate(85%); }'
                + bar + '[data-floatchat-frost="dark"]::before { background:rgba(' + darkTint + ',var(--floatchat-header-alpha)); }'
                + bar + '[data-floatchat-frost="light"]::before { background:rgba(' + lightTint + ',var(--floatchat-header-alpha)); }}';
            if (host === 'chatgpt.com' || host === 'www.chatgpt.com') {
                // Empty chats need no second sheet of tint above the native glass.
                // CSS follows the first turn immediately, even on in-page navigation.
                const header = 'header' + bar + '[data-floatchat-bar]';
                const empty = 'body:has(#prompt-textarea, [data-composer-body], form textarea, form [contenteditable="true"])'
                    + ':not(:has(article, [data-message-author-role], [data-testid^="conversation-turn-"])) ';
                const home = empty + header;
                rules += home + ' { background:transparent !important; }'
                    + home + '[data-floatchat-frost]::before { content:none !important; }'
                    + empty + 'header.shell-header-controls .bg-surface:has(> div > button[aria-label*="sidebar" i]) { background-color:transparent !important; }'
                    + header + '[data-floatchat-frost]::before { mask-image:linear-gradient(to bottom,black 0%,black 78%,transparent 100%); }';
            }
            let sheet = document.getElementById(canvasStyleID);
            if (!sheet) {
                sheet = document.createElement('style');
                sheet.id = canvasStyleID;
                document.documentElement.append(sheet);
            }
            if (sheet.textContent !== rules) sheet.textContent = rules;
            if (sheet.sheet) sheet.sheet.disabled = false;
        };
        """#

    static let canClearWebBackground = WKWebView.instancesRespond(to: NSSelectorFromString("_setDrawsBackground:"))

    @discardableResult
    func setWebBackground(_ view: WKWebView) -> Bool {
        // Gate WebKit's rendering-only option and keep the page opaque when unavailable.
        guard Self.canClearWebBackground else { return false }
        let translucent = effectivePanelTranslucency > 0
        if (view.value(forKey: "drawsBackground") as? Bool) != !translucent {
            view.setValue(!translucent, forKey: "drawsBackground")
        }
        return translucent
    }

    static func pageAppearanceScript(translucent: Bool) -> String {
        #"""
            (() => {
                const previous = globalThis.floatChatCanvas;
                if (\#(translucent) && previous?.root === document.documentElement && previous.refresh) return previous.refresh();
                previous?.stop();
                const marker = 'data-floatchat-canvas';
                const drawerMarker = 'data-floatchat-drawer';
                const composerMarker = 'data-floatchat-composer-backdrop';
                const pseudoMarkers = ['data-floatchat-clear-before', 'data-floatchat-clear-after'];
                const host = location.hostname.replace(/^www\./, '');
                const preferredComposer = host === 'chatgpt.com' ? '#prompt-textarea'
                    : host === 'claude.ai' ? '.ProseMirror[contenteditable="true"]' : null;
                const translucent = \#(translucent);
                \#(Self.canvasStylesheet)
                const root = document.documentElement;
                let bars = previous?.bars ?? new Set();
                let marked = previous?.surfaces ?? new Set();
                let drawers = previous?.drawers ?? new Set();
                let composerLayers = previous?.composerLayers ?? new Set();
                let pseudoLayers = previous?.pseudoLayers ?? [new Set(), new Set()];
                let drawerTint = previous?.tint ?? '32, 32, 32';
                let watched = new Set();
                let observedComposer = null;
                let pending = null;
                const schedule = () => {
                    if (pending !== null) return;
                    pending = setTimeout(() => {
                        pending = null;
                        update(false);
                    }, 40);
                };
                const observer = translucent ? new MutationObserver(schedule) : null;
                const composerResize = translucent ? new ResizeObserver(schedule) : null;
                const cornerRadii = ['TopLeft', 'TopRight', 'BottomLeft', 'BottomRight'];
                const isSquare = style => cornerRadii.every(
                    corner => Number.parseFloat(style['border' + corner + 'Radius']) <= 6);
                const editable = 'textarea, [contenteditable="true"], [contenteditable="plaintext-only"]';
                const floatingUI = 'dialog, [role="dialog"], [aria-modal="true"], [role="menu"], [role="listbox"], [popover]';
                const getComposer = () => {
                    const preferred = preferredComposer && document.querySelector(preferredComposer);
                    if (preferred && preferred.getBoundingClientRect().height > 0) return preferred;
                    // Look only at editors, including a replacement mounted after navigation.
                    // Prefer the lowest visible editor outside dialogs and message content.
                    let best = null, lowest = 0;
                    for (const node of document.querySelectorAll(editable)) {
                        if (node.closest(floatingUI + ', article, [data-message-author-role]')) continue;
                        const rect = node.getBoundingClientRect();
                        if (rect.width >= 80 && rect.height > 0 && rect.top < innerHeight && rect.bottom > lowest) {
                            lowest = rect.bottom;
                            best = node;
                        }
                    }
                    return best;
                };
                const protectedContent = 'button, input, textarea, [contenteditable], [role="button"], article, img, picture, video, iframe, canvas, svg, pre, [data-message-author-role]';
                const hasPaint = style => style.backgroundImage !== 'none' || style.boxShadow !== 'none'
                    || (style.backdropFilter && style.backdropFilter !== 'none')
                    || (style.backgroundColor !== 'transparent' && style.backgroundColor !== 'rgba(0, 0, 0, 0)');
                const reconcile = (before, after, attribute) => {
                    for (const node of before) if (!after.has(node)) node.removeAttribute(attribute);
                    for (const node of after) if (!before.has(node)) node.setAttribute(attribute, '');
                    return after;
                };

                const update = readColor => {
                    const sheet = document.getElementById(canvasStyleID);
                    if (readColor && sheet?.sheet) sheet.sheet.disabled = true;
                    const nextBars = new Set();
                    const surfaces = new Set();
                    const roots = new Set([root]);
                    if (document.body) roots.add(document.body);
                    const geometry = new Map();
                    const colors = new Map();
                    const insetBackdrops = new Map();
                    const edgeInset = 16;
                    const modalNavigation = new Map();
                    const navigation = 'aside, nav, [role="navigation"], [role="complementary"]';

                    const floatingPanes = new Set();
                    const edgePaint = new Set();
                    const nextPseudoLayers = [new Set(), new Set()];
                    const checkedPaint = new Map();
                    const checkGeneratedPaint = (node, width, minimum) => {
                        if ((checkedPaint.get(node) ?? Infinity) <= minimum) return;
                        checkedPaint.set(node, minimum);
                        for (let index = 0; index < pseudoMarkers.length; index++) {
                            const style = getComputedStyle(node, index === 0 ? '::before' : '::after');
                            if (style.content !== '""' && style.content !== "''") continue;
                            if ((style.position !== 'absolute' && style.position !== 'fixed') || !isSquare(style)) continue;
                            const explicitWidth = Number.parseFloat(style.width);
                            const fillsWidth = Number.isFinite(explicitWidth) ? explicitWidth >= minimum
                                : style.left !== 'auto' && style.right !== 'auto' && width >= minimum;
                            // Once marked, the stylesheet removes this paint. Recheck geometry
                            // on subsequent passes without repeatedly toggling the stylesheet.
                            if (fillsWidth && (hasPaint(style) || pseudoLayers[index].has(node))) {
                                nextPseudoLayers[index].add(node);
                            }
                        }
                    };
                    const sample = (y, sampleColor) => [0.08, 0.5, 0.92].map(position => {
                        const x = Math.floor(innerWidth * position);
                        const hits = translucent ? document.elementsFromPoint(x, y) : [document.elementFromPoint(x, y)];
                        const visited = new Set();
                        let sampled = null;
                        for (let node of hits) {
                            while (node && !visited.has(node)) {
                                visited.add(node);
                                if (!geometry.has(node)) geometry.set(node, node.getBoundingClientRect());
                                const size = geometry.get(node);
                                const leftEdge = size.left <= 2;
                                const rightEdge = size.right >= innerWidth - 2;
                                const fullWidth = leftEdge && rightEdge;
                                const canvas = size.width >= innerWidth * 0.9 && size.height >= innerHeight * 0.5;
                                // ChatGPT places its drawer beside a slim, separate navigation rail.
                                const besideRail = size.left >= 0 && size.left <= Math.min(90, innerWidth * 0.18);
                                const pane = translucent && size.height >= innerHeight * 0.65 && size.width < innerWidth * 0.9
                                    && (((leftEdge || rightEdge) && size.width >= innerWidth * 0.24)
                                        || ((besideRail || rightEdge) && size.width >= 30 && (node.matches(navigation)
                                            || (size.width >= innerWidth * 0.24 && !!node.querySelector(navigation)))));
                                const contentPane = translucent && size.width >= innerWidth * 0.36 && size.height >= innerHeight * 0.35
                                    && (node.matches('main, [role="main"], [role="log"], nav, aside, [role="navigation"]')
                                        || (size.height >= innerHeight * 0.55 && isSquare(getComputedStyle(node))
                                            && getComputedStyle(node).overflowY.match(/^(auto|scroll)$/)));
                                const top = size.width >= innerWidth * 0.55 && size.top <= edgeInset && size.bottom > 1
                                    && size.height <= Math.min(140, innerHeight * 0.25)
                                    && (fullWidth || node.matches('header, [role="banner"], [role="toolbar"], #page-header, #thread-header')
                                        || (['fixed','sticky'].includes(getComputedStyle(node).position)
                                            && !!node.querySelector('button, [role="button"]')));
                                const bottom = fullWidth && size.top < innerHeight - 2 && size.bottom >= innerHeight - 2;
                                const insetBottom = !fullWidth && size.left >= -2 && size.left <= edgeInset
                                    && size.right >= innerWidth - edgeInset && size.right <= innerWidth + 2
                                    && size.bottom >= innerHeight - edgeInset && size.bottom <= innerHeight + 2
                                    && size.height >= 24 && size.height <= innerHeight * 0.45;
                                if ((bottom || insetBottom) && !insetBackdrops.has(node)) {
                                    const style = getComputedStyle(node);
                                    // Keep rounded input cards distinct from the flush or inset backing strip.
                                    insetBackdrops.set(node, isSquare(style));
                                }
                                if ((canvas || pane || contentPane || top || ((bottom || insetBottom) && insetBackdrops.get(node))) && !node.closest(protectedContent)) {
                                    const modal = node.closest(floatingUI);
                                    if (modal) {
                                        if (!modalNavigation.has(modal)) modalNavigation.set(modal, !!modal.querySelector(navigation));
                                        if (!pane || !modalNavigation.get(modal)) {
                                            node = node.parentElement;
                                            continue;
                                        }
                                    }
                                    // Sticky bars can be nested inside a fixed wrapper. Paint
                                    // the wrapper once, leaving the controls in their original colors.
                                    if (translucent && top && (node.matches('header, [role="banner"], [role="toolbar"], #page-header, #thread-header')
                                        || (['sticky','fixed','absolute'].includes(getComputedStyle(node).position)
                                            && node.querySelector('button, a, [role="button"]')))) {
                                        nextBars.add(node);
                                        roots.add(node);
                                        node = node.parentElement;
                                        continue;
                                    }
                                    surfaces.add(node);
                                    if (!pane && (top || ((bottom || insetBottom) && insetBackdrops.get(node)))
                                        && isSquare(getComputedStyle(node))) {
                                        edgePaint.add(node);
                                        checkGeneratedPaint(node, size.width, size.width * 0.75);
                                    }
                                    if (pane || (sampleColor && !sampled)) {
                                        if (!colors.has(node)) {
                                            const style = getComputedStyle(node);
                                            const color = style.backgroundColor;
                                            colors.set(node, {
                                                rgb: /^rgb\(/.test(color) ? color.match(/[0-9.]+/g)?.map(Number) : null,
                                                floating: (style.position === 'fixed' || style.position === 'absolute')
                                                    && (node.matches(navigation) || !!node.querySelector(navigation))
                                            });
                                        }
                                        const { rgb, floating } = colors.get(node);
                                        if (pane && floating) floatingPanes.add(node);
                                        if (sampleColor && !sampled) sampled = rgb;
                                    }
                                }
                                node = node.parentElement;
                            }
                        }
                        return sampled;
                    });

                    const consensus = entries => entries.find(color =>
                        color && entries.filter(other => String(other) === String(color)).length > 1);
                    const top = sample(1, readColor);
                    const middle = translucent ? sample(Math.floor(innerHeight * 0.42), readColor) : [];
                    if (translucent) {
                        sample(Math.min(18, innerHeight - 1), false);
                        sample(Math.floor(innerHeight * 0.75), false);
                        sample(innerHeight - 2, false);
                        sample(Math.max(1, innerHeight - edgeInset), false);
                        const composer = getComposer();
                        if (composerResize && composer !== observedComposer) {
                            composerResize.disconnect();
                            if (composer) composerResize.observe(composer);
                            observedComposer = composer;
                        }
                        const nextComposerLayers = edgePaint;
                        if (composer && !composer.closest('dialog, [role="dialog"], [aria-modal="true"]')) {
                            const editor = composer.getBoundingClientRect();
                            // Docked composers can be narrower than the viewport beside a sidebar or artifact.
                            const spansEditor = bounds => bounds.width >= Math.max(editor.width, 160)
                                && bounds.right >= editor.right - 2 && bounds.left <= editor.left + 2;
                            const nearEditor = bounds => bounds.bottom >= editor.top - 24
                                && bounds.top <= editor.bottom + 96 && editor.bottom >= innerHeight * 0.55;
                            const observeAncestors = node => {
                                for (let parent = node; parent && !roots.has(parent); parent = parent.parentElement) {
                                    roots.add(parent);
                                }
                            };
                            if (editor.bottom >= innerHeight * 0.55) {
                                // The bottom paint can be a portal outside the dock, invisible to
                                // hit tests. Inspect a bounded set of peripheral branches only.
                                const queue = [...document.body.children].slice(-12);
                                for (let i = 0; i < queue.length && i < 36; i++) {
                                    const layer = queue[i];
                                    if (!layer.matches('div, span, footer') || layer.contains(composer)
                                        || layer.closest(protectedContent + ', dialog, [role="dialog"], [aria-modal="true"]')) continue;
                                    const bounds = geometry.get(layer) ?? layer.getBoundingClientRect();
                                    const positionedAtBottom = bounds.width >= Math.max(editor.width * 0.85, 120)
                                        && bounds.left < editor.left + 24 && bounds.right > editor.right - 24
                                        && bounds.top >= editor.top - 16 && bounds.bottom >= innerHeight - 8
                                        && bounds.height > 0 && bounds.height <= Math.min(180, innerHeight * 0.4);
                                    const inert = layer.getAttribute('aria-hidden') === 'true';
                                    if (positionedAtBottom && !layer.childElementCount && !layer.textContent.trim()) {
                                        const style = getComputedStyle(layer);
                                        if (isSquare(style) && (inert || style.pointerEvents === 'none'
                                            || style.position === 'fixed' || style.position === 'absolute')) {
                                            nextComposerLayers.add(layer);
                                            checkGeneratedPaint(layer, bounds.width, bounds.width * 0.75);
                                            observeAncestors(layer);
                                        }
                                    }
                                    if ((positionedAtBottom || inert || bounds.height === 0) && layer.childElementCount <= 5) {
                                        observeAncestors(layer);
                                        queue.push(...layer.children);
                                    }
                                }
                            }
                            for (let node = composer.parentElement, depth = 0; node && depth < 10; node = node.parentElement, depth++) {
                                if (node === document.body || node === root) break;
                                observeAncestors(node);
                                const bounds = geometry.get(node) ?? node.getBoundingClientRect();
                                // Restrict the walk to the dock. The message tree can be very large.
                                if (bounds.height > innerHeight * 0.45) break;
                                if (!nearEditor(bounds)) continue;
                                if (spansEditor(bounds)) {
                                    const style = getComputedStyle(node);
                                    if (bounds.height >= 24 && isSquare(style)) {
                                        nextComposerLayers.add(node);
                                        surfaces.add(node);
                                    }
                                    // A rounded card can own a separate square pseudo-element
                                    // behind it. Keep the card's actual background and controls.
                                    checkGeneratedPaint(node, bounds.width, editor.width * 0.85);
                                }
                                const parent = node.parentElement;
                                if (!parent || parent === root || parent === document.body || parent.childElementCount > 12) continue;
                                const queue = [...parent.children].filter(child => child !== node);
                                for (let i = 0; i < queue.length && i < 18; i++) {
                                    const layer = queue[i];
                                    if (!layer.matches('div, span') || layer.matches(protectedContent)) continue;
                                    const style = getComputedStyle(layer);
                                    const paint = layer.getBoundingClientRect();
                                    const paintedStrip = spansEditor(paint) && nearEditor(paint) && paint.height > 0
                                        && paint.height <= innerHeight * 0.45 && isSquare(style);
                                    if (paintedStrip && !layer.childElementCount && !layer.textContent.trim()
                                        && (style.pointerEvents === 'none' || layer.getAttribute('aria-hidden') === 'true'
                                            || style.position === 'absolute' || style.position === 'fixed')) {
                                        nextComposerLayers.add(layer);
                                        observeAncestors(layer);
                                        checkGeneratedPaint(layer, paint.width, editor.width * 0.85);
                                    } else if (layer.childElementCount <= 4) {
                                        queue.push(...layer.children);
                                    }
                                }
                            }
                        }
                        // ChatGPT splits the titlebar between two coincident layers. A
                        // second frosted backing paints over the first layer's controls.
                        if (host === 'chatgpt.com' && nextBars.size > 1) {
                            const shell = [...nextBars].find(node => node.matches('header.shell-header-controls'));
                            if (shell) {
                                const bounds = geometry.get(shell);
                                for (const node of nextBars) {
                                    const rect = geometry.get(node);
                                    if (node !== shell && getComputedStyle(node).pointerEvents === 'none'
                                        && Math.abs(bounds.left - rect.left) < 1 && Math.abs(bounds.right - rect.right) < 1
                                        && Math.abs(bounds.top - rect.top) < 1 && Math.abs(bounds.bottom - rect.bottom) < 1) {
                                        nextBars.delete(node);
                                    }
                                }
                            }
                        }
                        // Preserve a website's own filtered header, including its tint.
                        for (const node of nextBars) {
                            const style = getComputedStyle(node);
                            if ((style.backdropFilter || style.webkitBackdropFilter || 'none') !== 'none') nextBars.delete(node);
                        }
                        for (const node of bars) if (!nextBars.has(node)) { node.removeAttribute('data-floatchat-bar'); node.removeAttribute('data-floatchat-frost'); node.removeAttribute('data-floatchat-header-ink'); }
                        for (const node of nextBars) {
                            const style = getComputedStyle(node);
                            const rgb = style.color.match(/[0-9.]+/g)?.map(Number);
                            const brightness = color => color[0]*0.2126 + color[1]*0.7152 + color[2]*0.0722;
                            const dark = rgb && brightness(rgb) > 128;
                            const tone = dark ? 'dark' : 'light';
                            const originalBacking = !node.hasAttribute('data-floatchat-bar') && /^rgb\(/.test(style.backgroundColor);
                            if (host === 'chatgpt.com') {
                                const darkBacking = originalBacking ? brightness(style.backgroundColor.match(/[0-9.]+/g).map(Number)) < 128 : dark;
                                node.setAttribute('data-floatchat-header-ink', darkBacking ? 'light' : 'dark');
                            }
                            if (originalBacking) continue;
                            node.setAttribute('data-floatchat-bar', tone);
                            if (['sticky','fixed'].includes(style.position)
                                && (node.hasAttribute('data-floatchat-frost') || getComputedStyle(node,'::before').content === 'none')) {
                                node.setAttribute('data-floatchat-frost', tone);
                            } else { node.removeAttribute('data-floatchat-frost'); }
                        }
                        bars = nextBars;
                        composerLayers = reconcile(composerLayers, nextComposerLayers, composerMarker);
                        pseudoLayers = pseudoLayers.map((nodes, index) => reconcile(nodes, nextPseudoLayers[index], pseudoMarkers[index]));
                        for (const node of marked) {
                            if (!surfaces.has(node)) node.removeAttribute(marker);
                        }
                        for (const node of surfaces) {
                            if (!marked.has(node)) node.setAttribute(marker, '');
                            for (let parent = node; parent && !roots.has(parent); parent = parent.parentElement) roots.add(parent);
                        }
                        marked = surfaces;
                        const nextDrawers = new Set([...floatingPanes].filter(node => {
                            for (let parent = node.parentElement; parent; parent = parent.parentElement) {
                                if (floatingPanes.has(parent)) return false;
                            }
                            return true;
                        }));
                        for (const node of drawers) {
                            if (!nextDrawers.has(node)) node.removeAttribute(drawerMarker);
                        }
                        for (const node of nextDrawers) {
                            if (!drawers.has(node)) node.setAttribute(drawerMarker, '');
                        }
                        drawers = nextDrawers;
                        if (readColor) {
                            const color = consensus(middle) ?? consensus(top);
                            if (color) drawerTint = color.join(', ');
                        }
                        if (readColor || !sheet?.isConnected) installCanvasStyle(drawerTint);
                        if (roots.size !== watched.size || [...roots].some(node => !watched.has(node))) {
                            observer.disconnect();
                            for (const node of roots) {
                                if (node) observer.observe(node, {
                                    childList: true, attributes: true, attributeFilter: ['class', 'style', 'hidden', 'data-state', 'aria-hidden']
                                });
                            }
                            watched = roots;
                        }
                    } else {
                        for (const node of bars) { node.removeAttribute('data-floatchat-bar'); node.removeAttribute('data-floatchat-frost'); node.removeAttribute('data-floatchat-header-ink'); }
                        for (const node of marked) node.removeAttribute(marker);
                        for (const node of drawers) node.removeAttribute(drawerMarker);
                        for (const node of composerLayers) node.removeAttribute(composerMarker);
                        for (let index = 0; index < pseudoMarkers.length; index++) {
                            for (const node of pseudoLayers[index]) node.removeAttribute(pseudoMarkers[index]);
                        }
                        sheet?.remove();
                    }
                    return consensus(middle) ?? consensus(top) ?? null;
                };

                const color = update(true);
                if (translucent) {
                    const onTransition = event => {
                        if (watched.has(event.target) && /^(transform|translate|width|left|right|opacity)$/.test(event.propertyName)) schedule();
                    };
                    const onComposerAction = event => {
                        const composer = observedComposer;
                        if (composer && event.target instanceof Element
                            && (composer.contains(event.target) || event.target.contains(composer)
                                || event.target.closest('[data-testid="send-button"], [data-testid="stop-button"]'))) schedule();
                    };
                    // SPA hydration can mount an entire chat below an initially empty
                    // wrapper, beyond any of the sampled ancestors. Observe structure,
                    // ignoring token/text updates and activity inside chat messages.
                    const landmarks = 'main, nav, aside, header, footer, [role="main"], [role="log"], '
                        + '[role="navigation"], form, ' + editable;
                    const hydration = new MutationObserver(records => {
                        if (pending !== null) return;
                        for (const record of records) {
                            if (watched.has(record.target) || record.target.closest?.(protectedContent)) continue;
                            for (const node of record.addedNodes) {
                                if (node.nodeType === 1 && (node.matches(landmarks) || node.querySelector(landmarks))) {
                                    schedule();
                                    return;
                                }
                            }
                        }
                    });
                    hydration.observe(root, {childList:true, subtree:true});
                    window.addEventListener('resize', schedule);
                    document.addEventListener('scrollend', schedule, true);
                    document.addEventListener('transitionend', onTransition);
                    document.addEventListener('focusin', onComposerAction, true);
                    document.addEventListener('submit', onComposerAction, true);
                    document.addEventListener('click', onComposerAction, true);
                    globalThis.floatChatCanvas = {
                        root,
                        refresh() { return update(true); },
                        get bars() { return bars; },
                        get surfaces() { return marked; },
                        get drawers() { return drawers; },
                        get composerLayers() { return composerLayers; },
                        get pseudoLayers() { return pseudoLayers; },
                        get tint() { return drawerTint; },
                        stop() {
                            this.refresh = null;
                            hydration.disconnect();
                            observer.disconnect();
                            composerResize?.disconnect();
                            document.removeEventListener('focusin', onComposerAction, true);
                            document.removeEventListener('submit', onComposerAction, true);
                            document.removeEventListener('click', onComposerAction, true);
                            window.removeEventListener('resize', schedule);
                            document.removeEventListener('scrollend', schedule, true);
                            document.removeEventListener('transitionend', onTransition);
                            if (pending !== null) clearTimeout(pending);
                        }
                    };
                } else {
                    delete globalThis.floatChatCanvas;
                }
                return color;
            })()
            """#
    }

    // Keep enough tint on scrolling website headers to conceal text passing underneath.
    var webHeaderAlphaScript: String {
        let alpha = 1 - 0.3 * effectivePanelTranslucency / 40
        return "globalThis.floatChatHeaderAlpha = \(alpha); document.getElementById('floatchat-canvas')?.sheet?.cssRules[0]?.style.setProperty('--floatchat-header-alpha', String(globalThis.floatChatHeaderAlpha));"
    }

    func matchPageEdge(_ view: WKWebView) {
        guard view === webView, let url = view.url else { return }
        let translucent = setWebBackground(view)
        let script = (translucent ? webHeaderAlphaScript : "") + Self.pageAppearanceScript(translucent: translucent)
        view.evaluateJavaScript(script, in: nil, in: .defaultClient) { [weak self, weak view] result in
            guard let self, let view, self.webView === view, view.url == url,
                  case .success(let value) = result, let rgb = value as? [Double], rgb.count == 3 else { return }
            self.setSurfaceColor(NSColor(srgbRed: rgb[0] / 255, green: rgb[1] / 255, blue: rgb[2] / 255, alpha: 1))
        }
    }
}
