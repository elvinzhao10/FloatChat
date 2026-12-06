import AppKit

/// A single material behind the controls, with AppKit managing highlights and reflection.
@MainActor
func floatingControlMaterial(content: NSView, radius: CGFloat,
                             fallback: NSVisualEffectView.Material = .popover,
                             blending: NSVisualEffectView.BlendingMode = .withinWindow) -> NSView {
    if #available(macOS 26, *) {
        let glass = NSGlassEffectView()
        glass.style = .regular
        glass.cornerRadius = radius
        glass.contentView = content
        return glass
    }
    let blur = NSVisualEffectView()
    blur.material = fallback
    blur.blendingMode = blending
    blur.state = .active
    blur.wantsLayer = true
    blur.layer?.cornerRadius = radius
    blur.layer?.masksToBounds = true
    content.frame = blur.bounds
    content.autoresizingMask = [.width, .height]
    blur.addSubview(content)
    return blur
}
