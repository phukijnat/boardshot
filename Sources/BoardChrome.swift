import AppKit

/// Measurements shared by the board and its settings page, in points.
enum BoardMetrics {
    static let radius: CGFloat = 28
    static let toolbarHeight: CGFloat = 64
    static let sideInset: CGFloat = 22
    /// The gear's centre, from the board's top-right corner.
    static let gear = CGPoint(x: 37, y: 32)
}

/// Running text. Secondary label is too faint on the glass and its boxes.
let bodyColor = NSColor(name: nil) { _ in .labelColor.withAlphaComponent(0.75) }

/// The app's window surface: Liquid Glass on macOS 26 and later, the usual blurred
/// panel material before that. macOS makes both solid under Reduce Transparency.
func boardSurface(holding content: NSView, radius: CGFloat = BoardMetrics.radius) -> NSView {
    func round(_ v: NSView) {
        v.wantsLayer = true
        v.layer?.cornerRadius = radius
        v.layer?.cornerCurve = .continuous
        v.layer?.masksToBounds = true
    }
    round(content)
    #if compiler(>=6.2)
    if #available(macOS 26.0, *) {
        let glass = NSGlassEffectView()
        glass.cornerRadius = radius
        glass.contentView = content
        // Cuts off the glass's own shadow, which the window's edges would clip
        // to a square. The window's shadow follows the rounded shape instead.
        let clip = NSView(frame: content.frame)
        round(clip)
        glass.frame = clip.bounds
        glass.autoresizingMask = [.width, .height]
        clip.addSubview(glass)
        return clip
    }
    #endif
    let blur = NSVisualEffectView(frame: content.frame)
    blur.material = .hudWindow
    blur.blendingMode = .behindWindow
    blur.state = .active
    round(blur)
    content.setFrameOrigin(.zero)
    content.autoresizingMask = [.width, .height]
    blur.addSubview(content)
    return blur
}

extension NSButton {
    /// A toolbar button: a circle around `symbol`, or a capsule when it has a title.
    /// `bare` leaves the shape out, for buttons that share a capsule.
    static func tool(_ symbol: String, title: String = "", bare: Bool = false, target: AnyObject, action: Selector) -> NSButton {
        let b = NSButton(title: title, target: target, action: action)
        b.setToolSymbol(symbol)
        b.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        b.imageHugsTitle = true
        b.controlSize = .large
        b.font = .systemFont(ofSize: 14, weight: .medium)
        b.bezelStyle = title.isEmpty ? .circular : .push
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            b.bezelStyle = .glass
            b.borderShape = title.isEmpty ? .circle : .capsule
        }
        #endif
        if bare {
            b.isBordered = false
            b.contentTintColor = .labelColor
        }
        if title.isEmpty {
            b.widthAnchor.constraint(equalToConstant: 32).isActive = true
            b.heightAnchor.constraint(equalToConstant: 32).isActive = true
        }
        return b
    }

    func setToolSymbol(_ name: String) {
        image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .medium))
    }

    /// The tooltip doubles as the name VoiceOver reads for an icon-only button.
    func setHint(_ s: String) {
        toolTip = s
        setAccessibilityLabel(s)
    }
}

/// Bare toolbar buttons sharing one capsule (plain, side by side, before macOS 26).
func toolCapsule(_ views: [NSView]) -> NSView {
    let row = NSStackView(views: views)
    row.spacing = 2
    row.edgeInsets = NSEdgeInsets(top: 0, left: 5, bottom: 0, right: 5)
    #if compiler(>=6.2)
    if #available(macOS 26.0, *) {
        let glass = NSGlassEffectView()
        glass.cornerRadius = 16
        glass.contentView = row
        return glass
    }
    #endif
    return row
}

/// Thin vertical line between groups of toolbar buttons.
final class ToolDivider: NSView {
    override var intrinsicContentSize: NSSize { NSSize(width: 1, height: 18) }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.separatorColor.setFill()
        bounds.fill()
    }
}

/// The outline around the settings page. Its top edge rises into a cap around
/// the gear, so the gear and the page read as one surface.
final class SettingsRim: NSView {
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func setFrameSize(_ newSize: NSSize) { super.setFrameSize(newSize); needsDisplay = true }

    private var outline: CGPath {
        let x = bounds.maxX - BoardMetrics.gear.x, r = x + 21, l: CGFloat = 16
        let top: CGFloat = 54, bottom = bounds.maxY - 8, corner: CGFloat = 19
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        let path = CGMutablePath()
        path.move(to: p(l + corner, top))
        path.addLine(to: p(x - 42, top))
        path.addCurve(to: p(x - 20, 31), control1: p(x - 24, top), control2: p(x - 23, 43))
        path.addCurve(to: p(x, 12), control1: p(x - 18, 19), control2: p(x - 12, 12))
        path.addCurve(to: p(r, 33), control1: p(x + 12, 12), control2: p(r, 21))
        path.addLine(to: p(r, bottom - corner))
        path.addQuadCurve(to: p(r - corner, bottom), control: p(r, bottom))
        path.addLine(to: p(l + corner, bottom))
        path.addQuadCurve(to: p(l, bottom - corner), control: p(l, bottom))
        path.addLine(to: p(l, top + corner))
        path.addQuadCurve(to: p(l + corner, top), control: p(l, top))
        path.closeSubpath()
        return path
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else { return }
        let path = outline
        cg.addPath(path)
        cg.setFillColor(NSColor.white.withAlphaComponent(0.17).cgColor)
        cg.fillPath()

        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -0.75), blur: 3, color: NSColor.black.withAlphaComponent(0.12).cgColor)
        cg.beginTransparencyLayer(auxiliaryInfo: nil)
        cg.addPath(path)
        cg.setLineWidth(0.9)
        cg.replacePathWithStrokedPath()
        cg.clip()
        let colors = [NSColor(white: 1, alpha: 0.84).cgColor, NSColor(white: 1, alpha: 0.39).cgColor]
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)!
        cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 12), end: CGPoint(x: 0, y: bounds.maxY - 8), options: [])
        cg.endTransparencyLayer()
        cg.restoreGState()
    }
}

/// A page the gear reveals in place of the gallery.
class BoardPage: NSView {
    func willOpen() {}
    func didClose() {}
}

/// Swaps two views with a circle that grows from (or shrinks into) the gear.
/// `below` stays loaded, so it comes back with the same scroll position and selection.
final class GearReveal {
    private(set) var isOpen = false
    private let page: NSView, below: NSView
    private let pageMask = CAShapeLayer(), belowMask = CAShapeLayer()
    private var run = 0   // so an animation that was interrupted doesn't finish the job

    /// Both views share their bottom-left corner; `below` stops under the toolbar.
    init(page: NSView, below: NSView) {
        self.page = page
        self.below = below
        page.wantsLayer = true
        below.wantsLayer = true
        belowMask.fillRule = .evenOdd
        page.isHidden = true
    }

    func set(open: Bool, animated: Bool) {
        guard open != isOpen else { return }
        isOpen = open
        run += 1
        let current = run
        let size = page.bounds.size
        let gear = CGPoint(x: size.width - BoardMetrics.gear.x, y: size.height - BoardMetrics.gear.y)
        let far = hypot(gear.x, gear.y) + 1

        page.isHidden = false
        below.isHidden = false
        guard animated, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return finish() }

        func circle(_ radius: CGFloat) -> CGPath {
            CGPath(ellipseIn: CGRect(x: gear.x - radius, y: gear.y - radius, width: radius * 2, height: radius * 2), transform: nil)
        }
        func hole(_ radius: CGFloat) -> CGPath {
            let p = CGMutablePath()
            p.addRect(CGRect(origin: .zero, size: size))
            p.addPath(circle(radius))
            return p
        }
        let from: CGFloat = open ? 0.1 : far, to: CGFloat = open ? far : 0.1
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak self] in
            guard let self, self.run == current else { return }
            self.finish()
        }
        for (view, mask, path) in [(page, pageMask, circle), (below, belowMask, hole)] as [(NSView, CAShapeLayer, (CGFloat) -> CGPath)] {
            let a = CABasicAnimation(keyPath: "path")
            // Reversed midway: carry on from where the circle is now.
            a.fromValue = view.layer?.mask === mask ? mask.presentation()?.path ?? path(from) : path(from)
            a.toValue = path(to)
            a.duration = open ? 0.38 : 0.3
            a.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 0.76, 0.25, 1)
            mask.path = path(to)
            view.layer?.mask = mask
            mask.add(a, forKey: "reveal")
        }
        CATransaction.commit()
    }

    /// The covered view is hidden, which also keeps it from clicks, keys and VoiceOver.
    private func finish() {
        page.layer?.mask = nil
        below.layer?.mask = nil
        page.isHidden = !isOpen
        below.isHidden = isOpen
    }
}
