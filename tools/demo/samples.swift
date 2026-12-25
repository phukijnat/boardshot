// Drawing helpers, and the made-up screenshots that fill the panel in the demo.
import AppKit
import ImageIO
import UniformTypeIdentifiers

// MARK: - Helpers (top-left origin, points)

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

func fill(_ r: CGRect, _ c: NSColor, radius: CGFloat = 0) {
    c.setFill()
    NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).fill()
}

func stroke(_ r: CGRect, _ c: NSColor, radius: CGFloat = 0, width: CGFloat = 1) {
    c.setStroke()
    let p = NSBezierPath(roundedRect: r.insetBy(dx: width / 2, dy: width / 2), xRadius: radius, yRadius: radius)
    p.lineWidth = width
    p.stroke()
}

func circle(_ c: CGPoint, _ d: CGFloat, _ color: NSColor) {
    color.setFill()
    NSBezierPath(ovalIn: CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d)).fill()
}

func textWidth(_ s: String, _ size: CGFloat, weight: NSFont.Weight = .regular, mono: Bool = false) -> CGFloat {
    let f = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
    return (s as NSString).size(withAttributes: [.font: f]).width
}

/// Draws one line and returns its width.
@discardableResult
func text(_ s: String, _ p: CGPoint, _ size: CGFloat, _ color: NSColor,
          weight: NSFont.Weight = .regular, mono: Bool = false) -> CGFloat {
    let f = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
    (s as NSString).draw(at: p, withAttributes: [.font: f, .foregroundColor: color])
    return textWidth(s, size, weight: weight, mono: mono)
}

func grouped(_ body: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    body()
    NSGraphicsContext.restoreGraphicsState()
}

func clipped(_ r: CGRect, radius: CGFloat, _ body: () -> Void) {
    grouped {
        NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).addClip()
        body()
    }
}

func withShadow(_ blur: CGFloat, _ alpha: CGFloat, dy: CGFloat = 8, _ body: () -> Void) {
    grouped {
        let sh = NSShadow()
        sh.shadowBlurRadius = blur * (NSGraphicsContext.current?.cgContext.ctm.a ?? 1)   // blur ignores the scale
        sh.shadowOffset = NSSize(width: 0, height: -dy * (NSGraphicsContext.current?.cgContext.ctm.a ?? 1))
        sh.shadowColor = NSColor.black.withAlphaComponent(alpha)
        sh.set()
        body()
    }
}

/// Draws into a flipped bitmap of `size` points at `scale`.
func render(_ size: CGSize, scale: CGFloat, _ body: () -> Void) -> CGImage {
    let w = Int(size.width * scale), h = Int(size.height * scale)
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.translateBy(x: 0, y: CGFloat(h))
    ctx.scaleBy(x: scale, y: -scale)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    body()
    NSGraphicsContext.restoreGraphicsState()
    return ctx.makeImage()!
}

func draw(_ img: CGImage, in r: CGRect, alpha: CGFloat = 1) {
    NSImage(cgImage: img, size: r.size)
        .draw(in: r, from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: nil)
}

/// Fills `r` with the image, cropping what doesn't fit. `focus` picks the part to keep (0...1).
func drawCover(_ img: CGImage, in r: CGRect, focus: CGPoint = CGPoint(x: 0.5, y: 0.5), zoom: CGFloat = 1) {
    let s = max(r.width / CGFloat(img.width), r.height / CGFloat(img.height)) * zoom
    let sz = CGSize(width: CGFloat(img.width) * s, height: CGFloat(img.height) * s)
    grouped {
        NSBezierPath(rect: r).addClip()
        draw(img, in: CGRect(x: r.minX - (sz.width - r.width) * focus.x, y: r.minY - (sz.height - r.height) * focus.y,
                             width: sz.width, height: sz.height))
    }
}

func symbol(_ name: String, center: CGPoint, _ size: CGFloat, _ color: NSColor, weight: NSFont.Weight = .regular) {
    guard let s = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: size, weight: weight)) else { fatalError("no symbol \(name)") }
    // Tinted by hand: a palette colour would also fill the holes in symbols like arrow.up.circle.fill.
    NSImage(size: s.size, flipped: false) { r in s.draw(in: r); color.set(); r.fill(using: .sourceIn); return true }
        .draw(in: CGRect(x: center.x - s.size.width / 2, y: center.y - s.size.height / 2, width: s.size.width, height: s.size.height),
           from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
}

func loadImage(_ url: URL) -> CGImage {
    CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(url as CFURL, nil)!, 0, nil)!
}

func savePNG(_ img: CGImage, _ url: URL) {
    let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, img, nil)
    CGImageDestinationFinalize(d)
}

// MARK: - Sample screenshots

let ink = rgb(0x1D1D1F), grey = rgb(0x86868B), hair = rgb(0xE5E5EA)

private func shot(_ w: CGFloat, _ h: CGFloat, _ body: @escaping (CGRect) -> Void) -> CGImage {
    render(CGSize(width: w, height: h), scale: 2) { body(CGRect(x: 0, y: 0, width: w, height: h)) }
}

private func code(_ lines: [String], dark: Bool) -> CGImage {
    let words: Set<String> = ["import", "func", "let", "var", "return", "guard", "else", "if", "for", "in", "struct", "const", "export", "async", "await", "from", "default"]
    return shot(600, 390) { r in
        fill(r, dark ? rgb(0x1F2028) : .white)
        for (i, l) in lines.enumerated() {
            let y = 18 + CGFloat(i) * 21
            text("\(i + 1)", CGPoint(x: i < 9 ? 24 : 16, y: y), 13, dark ? rgb(0x5C5F70) : rgb(0xB0B0B8), mono: true)
            var x: CGFloat = 52, inString = false
            // Split into words and punctuation, keeping everything, and colour each piece.
            var piece = "", pieces: [String] = []
            for c in l {
                if c.isLetter || c.isNumber { piece.append(c) } else { pieces += [piece, String(c)]; piece = "" }
            }
            for p in pieces + [piece] where !p.isEmpty {
                let quote = p == "\""
                let color: NSColor =
                    l.trimmingCharacters(in: .whitespaces).hasPrefix("//") ? rgb(0x7F8C98)
                    : quote || inString ? (dark ? rgb(0xFC8D7C) : rgb(0xC41A16))
                    : words.contains(p) ? (dark ? rgb(0xFF7AB2) : rgb(0xAD3DA4))
                    : p.first!.isNumber ? (dark ? rgb(0xD9C97C) : rgb(0x272AD8))
                    : p.first!.isUppercase ? (dark ? rgb(0x7FD6C2) : rgb(0x3E8087))
                    : dark ? rgb(0xDFDFE4) : ink
                if quote { inString.toggle() }
                x += text(p, CGPoint(x: x, y: y), 13, color, mono: true)
            }
        }
    }
}

private func terminal() -> CGImage {
    shot(600, 360) { r in
        fill(r, rgb(0x17181C))
        let rows: [(String, UInt32)] = [
            ("~/projects/shop  main", 0x6BB8FF), ("$ npm test", 0xF2F2F4), ("", 0),
            (" PASS  src/cart.test.ts (14 tests)", 0x5FD38D), (" PASS  src/checkout.test.ts (22 tests)", 0x5FD38D),
            (" FAIL  src/coupon.test.ts (1 of 9 failed)", 0xFF7B72), ("", 0),
            ("   x applies one coupon per order", 0xFF7B72), ("     expected 45.00, received 40.50", 0xC9C9CF), ("", 0),
            ("Tests:  1 failed, 44 passed", 0xF2F2F4), ("Time:   3.41 s", 0xA0A0A8), ("$ ", 0xF2F2F4)]
        for (i, l) in rows.enumerated() { text(l.0, CGPoint(x: 22, y: 20 + CGFloat(i) * 25), 14, rgb(l.1), mono: true) }
        fill(CGRect(x: 41, y: 321, width: 9, height: 18), rgb(0xC9C9CF))
    }
}

private func orders() -> CGImage {
    shot(640, 400) { r in
        fill(r, .white)
        text("Orders", CGPoint(x: 28, y: 22), 24, ink, weight: .bold)
        let cols: [CGFloat] = [28, 120, 300, 430, 530]
        for (c, h) in zip(cols, ["Order", "Customer", "Date", "Total", "Status"]) { text(h, CGPoint(x: c, y: 70), 12, grey, weight: .medium) }
        let rows = [("#2051", "Ploy Srisuk", "17 Nov", "$84.00", 0), ("#2050", "Daniel Reyes", "17 Nov", "$129.50", 0), ("#2049", "Aiko Mori", "16 Nov", "$42.00", 1),
                    ("#2048", "Sam Whitaker", "16 Nov", "$310.20", 0), ("#2047", "Lena Vogt", "15 Nov", "$18.90", 2), ("#2046", "Omar Haddad", "15 Nov", "$67.00", 0),
                    ("#2045", "Grace Lin", "14 Nov", "$95.75", 1)]
        for (i, o) in rows.enumerated() {
            let y = 94 + CGFloat(i) * 42
            fill(CGRect(x: 28, y: y, width: 584, height: 1), hair)
            text(o.0, CGPoint(x: cols[0], y: y + 12), 14, ink, weight: .medium)
            text(o.1, CGPoint(x: cols[1], y: y + 12), 14, ink)
            text(o.2, CGPoint(x: cols[2], y: y + 12), 14, grey)
            text(o.3, CGPoint(x: cols[3], y: y + 12), 14, ink)
            let (label, c): (String, UInt32) = [("Paid", 0x248A3D), ("Pending", 0xB25000), ("Refunded", 0xC4302B)][o.4]
            fill(CGRect(x: cols[4], y: y + 10, width: textWidth(label, 12, weight: .medium) + 18, height: 22), rgb(c, 0.12), radius: 11)
            text(label, CGPoint(x: cols[4] + 9, y: y + 13), 12, rgb(c), weight: .medium)
        }
    }
}

private func signIn() -> CGImage {
    shot(420, 440) { r in
        fill(r, rgb(0xF4F2EE))
        let c = r.insetBy(dx: 40, dy: 34)
        withShadow(20, 0.12) { fill(c, .white, radius: 16) }
        text("Welcome back", CGPoint(x: c.minX + 28, y: c.minY + 28), 24, ink, weight: .bold)
        text("Sign in to your account", CGPoint(x: c.minX + 28, y: c.minY + 62), 14, grey)
        for (i, f) in [("Email", "mai@example.com"), ("Password", "••••••••••")].enumerated() {
            let y = c.minY + 104 + CGFloat(i) * 78
            text(f.0, CGPoint(x: c.minX + 28, y: y), 13, ink, weight: .medium)
            let b = CGRect(x: c.minX + 28, y: y + 22, width: c.width - 56, height: 38)
            stroke(b, i == 1 ? rgb(0xD93025) : rgb(0xD2D2D7), radius: 8)
            text(f.1, CGPoint(x: b.minX + 12, y: b.minY + 10), 14, ink)
        }
        text("Wrong password. Try again.", CGPoint(x: c.minX + 28, y: c.minY + 248), 12, rgb(0xD93025))
        let b = CGRect(x: c.minX + 28, y: c.minY + 282, width: c.width - 56, height: 42)
        fill(b, rgb(0x2B5D4F), radius: 10)
        text("Sign in", CGPoint(x: b.midX - textWidth("Sign in", 15, weight: .semibold) / 2, y: b.minY + 11), 15, .white, weight: .semibold)
    }
}

private func phone() -> CGImage {
    shot(300, 600) { r in
        fill(r, rgb(0xF2F2F7))
        text("9:41", CGPoint(x: 34, y: 16), 15, ink, weight: .semibold)
        symbol("wifi", center: CGPoint(x: 236, y: 26), 13, ink)
        symbol("battery.100percent", center: CGPoint(x: 264, y: 26), 15, ink)
        text("Today", CGPoint(x: 20, y: 58), 30, ink, weight: .bold)
        let items: [(String, String, String, UInt32)] = [("figure.walk", "Steps", "8,214", 0xFF6B35), ("bed.double.fill", "Sleep", "7 h 12 min", 0x5E5CE6),
            ("drop.fill", "Water", "1.4 L", 0x32ADE6), ("heart.fill", "Heart rate", "64 bpm", 0xFF2D55), ("flame.fill", "Energy", "412 kcal", 0xFF9500)]
        for (i, it) in items.enumerated() {
            let c = CGRect(x: 16, y: 112 + CGFloat(i) * 92, width: 268, height: 80)
            fill(c, .white, radius: 14)
            symbol(it.0, center: CGPoint(x: c.minX + 32, y: c.midY), 20, rgb(it.3))
            text(it.1, CGPoint(x: c.minX + 62, y: c.minY + 16), 13, grey)
            text(it.2, CGPoint(x: c.minX + 62, y: c.minY + 35), 20, ink, weight: .semibold)
        }
    }
}

private func calendar() -> CGImage {
    shot(620, 410) { r in
        fill(r, .white)
        text("November 2026", CGPoint(x: 24, y: 18), 22, ink, weight: .bold)
        let w = (r.width - 2) / 7, h: CGFloat = 66
        for (i, d) in ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"].enumerated() { text(d, CGPoint(x: CGFloat(i) * w + 10, y: 56), 12, grey) }
        let events: [Int: (String, UInt32)] = [3: ("Design sync", 0x0A84FF), 5: ("Dentist", 0xFF9500), 10: ("1:1 Ken", 0x34C759), 12: ("Sprint demo", 0x0A84FF),
                                               17: ("Launch prep", 0xAF52DE), 18: ("Team update", 0x0A84FF), 20: ("Lunch", 0xFF9500), 26: ("Retro", 0x34C759)]
        for day in 1...30 {   // 1 November 2026 is a Sunday
            let i = day + 5
            let c = CGRect(x: CGFloat(i % 7) * w, y: 78 + CGFloat(i / 7) * h, width: w, height: h)
            stroke(c, hair)
            if day == 18 { circle(CGPoint(x: c.minX + 18, y: c.minY + 16), 24, rgb(0xFF3B30)) }
            text("\(day)", CGPoint(x: c.minX + 18 - textWidth("\(day)", 13) / 2, y: c.minY + 8), 13, day == 18 ? .white : ink)
            if let e = events[day] {
                fill(CGRect(x: c.minX + 4, y: c.minY + 32, width: w - 8, height: 20), rgb(e.1, 0.16), radius: 4)
                text(e.0, CGPoint(x: c.minX + 8, y: c.minY + 35), 11, rgb(e.1), weight: .medium)
            }
        }
    }
}

private func document() -> CGImage {
    shot(560, 420) { r in
        fill(r, .white)
        text("Launch plan", CGPoint(x: 40, y: 30), 28, ink, weight: .bold)
        text("Last edited by Ken, yesterday", CGPoint(x: 40, y: 70), 13, grey)
        var y: CGFloat = 108
        for l in ["We open sign-ups on Tuesday and invite the waiting list in", "three groups, so support can keep up with questions."] {
            text(l, CGPoint(x: 40, y: y), 16, ink); y += 25
        }
        y += 16
        text("Before Tuesday", CGPoint(x: 40, y: y), 19, ink, weight: .semibold); y += 36
        for (done, l) in [(true, "Final copy for the welcome email"), (true, "Pricing page reviewed"), (false, "Record the two-minute demo"), (false, "Test sign-up on a slow connection"), (false, "Schedule the announcement")] {
            symbol(done ? "checkmark.square.fill" : "square", center: CGPoint(x: 50, y: y + 9), 15, done ? rgb(0x0A84FF) : rgb(0xAEAEB2))
            text(l, CGPoint(x: 72, y: y), 16, done ? grey : ink); y += 32
        }
    }
}

private func palette() -> CGImage {
    shot(600, 360) { r in
        fill(r, rgb(0xFBFAF7))
        text("Colours", CGPoint(x: 32, y: 26), 24, ink, weight: .bold)
        for (i, c) in [(0x2B5D4F, "Pine"), (0x7BA38B, "Sage"), (0xE9D8B4, "Sand"), (0xE08D5B, "Clay"), (0x33302C, "Ink")].enumerated() as EnumeratedSequence<[(UInt32, String)]> {
            let s = CGRect(x: 32 + CGFloat(i) * 109, y: 78, width: 100, height: 190)
            fill(s, rgb(c.0), radius: 12)
            text(c.1, CGPoint(x: s.minX + 2, y: s.maxY + 12), 15, ink, weight: .medium)
            text(String(format: "#%06X", c.0), CGPoint(x: s.minX + 2, y: s.maxY + 33), 13, grey, mono: true)
        }
    }
}

private func lineChart() -> CGImage {
    shot(600, 370) { r in
        fill(r, rgb(0x15171E))
        text("Response time", CGPoint(x: 28, y: 22), 17, .white, weight: .semibold)
        text("p50", CGPoint(x: 470, y: 25), 13, rgb(0x4CC38A)); text("p95", CGPoint(x: 524, y: 25), 13, rgb(0xF5A524))
        for i in 0..<5 {
            let y = 80 + CGFloat(i) * 58
            fill(CGRect(x: 72, y: y, width: 500, height: 1), rgb(0x2A2D38))
            text("\(400 - i * 100) ms", CGPoint(x: 20, y: y - 8), 11, rgb(0x8A8F9E))
        }
        for (color, base, amp) in [(0x4CC38A, 0.30, 0.05), (0xF5A524, 0.55, 0.14)] as [(UInt32, Double, Double)] {
            let p = NSBezierPath()
            p.lineWidth = 2.5; p.lineJoinStyle = .round
            for i in 0...60 {
                let t = Double(i), spike = i > 38 && i < 44 ? 0.25 : 0
                let v = base + amp * (sin(t * 0.7) * 0.5 + sin(t * 1.9) * 0.3 + sin(t * 0.21)) + spike * (amp / 0.14)
                let q = CGPoint(x: 72 + CGFloat(i) * 500 / 60, y: 312 - CGFloat(v) * 232)
                i == 0 ? p.move(to: q) : p.line(to: q)
            }
            rgb(color).setStroke(); p.stroke()
        }
        for (i, h) in ["06:00", "09:00", "12:00", "15:00"].enumerated() { text(h, CGPoint(x: 72 + CGFloat(i) * 150, y: 328), 11, rgb(0x8A8F9E)) }
    }
}

private func alertBox() -> CGImage {
    shot(420, 250) { r in
        fill(r, rgb(0xECECEE))
        symbol("exclamationmark.triangle.fill", center: CGPoint(x: 52, y: 56), 40, rgb(0xFFB800))
        text("The file couldn’t be uploaded", CGPoint(x: 96, y: 34), 16, ink, weight: .bold)
        text("“report-final.pdf” is larger than 25 MB.", CGPoint(x: 96, y: 64), 13.5, ink)
        text("Compress it, or share a link instead.", CGPoint(x: 96, y: 84), 13.5, ink)
        for (i, b) in ["Cancel", "Share Link"].enumerated() {
            let q = CGRect(x: 160 + CGFloat(i) * 122, y: 190, width: 112, height: 32)
            fill(q, i == 1 ? rgb(0x0A84FF) : .white, radius: 8)
            text(b, CGPoint(x: q.midX - textWidth(b, 13.5, weight: .medium) / 2, y: q.minY + 7), 13.5, i == 1 ? .white : ink, weight: .medium)
        }
    }
}

/// Everything already in the panel when the clip starts, newest first.
func sampleShots(photos: [CGImage]) -> [CGImage] {
    func photo(_ i: Int, _ w: CGFloat, _ h: CGFloat, _ focus: CGPoint, _ zoom: CGFloat) -> CGImage {
        shot(w, h) { drawCover(photos[i], in: $0, focus: focus, zoom: zoom) }
    }
    let swift = code(["import SwiftUI", "", "struct CouponField: View {", "    @State private var code = \"\"", "    let apply: (String) -> Void", "",
                      "    var body: some View {", "        HStack {", "            TextField(\"Coupon\", text: $code)", "            Button(\"Apply\") {", "                guard !code.isEmpty else { return }",
                      "                apply(code)", "            }", "        }", "        // One coupon per order", "    }", "}"], dark: true)
    let js = code(["import { db } from \"./db\"", "", "export async function total(id) {", "  const order = await db.order(id)", "  let sum = 0", "  for (const item of order.items) {",
                   "    sum += item.price * item.count", "  }", "  // Coupons come off before tax", "  if (order.coupon) {", "    sum -= sum * order.coupon.rate", "  }", "  return sum * 1.07", "}"], dark: false)
    let mid = CGPoint(x: 0.5, y: 0.5)
    return [swift, photo(1, 600, 400, mid, 1), signIn(), orders(), terminal(), phone(), document(), photo(0, 600, 400, mid, 1), lineChart(),
            calendar(), alertBox(), js, palette(), photo(1, 600, 380, CGPoint(x: 1, y: 0.7), 1.9), photo(0, 420, 420, CGPoint(x: 0.1, y: 0.8), 1.6)]
}
