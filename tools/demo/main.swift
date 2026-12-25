// Draws the README demo clip. The panel is Boardshot's real PanelController
// (compiled from Sources/) in a real window parked outside the screen, so macOS
// draws its glass; the desktop, windows, cursor and chat around it are drawn
// here. Raw 2x RGBA frames go to stdout for ffmpeg.
//
//   boarddemo <assets dir> <work dir> | ffmpeg …     (see make_demo.sh)
import AppKit

let assets = URL(fileURLWithPath: CommandLine.arguments[1])
let work = URL(fileURLWithPath: CommandLine.arguments[2])
let shotsDir = work.appendingPathComponent("shots")

// The same settings on every Mac. This domain wins over saved ones and is never written to disk.
UserDefaults.standard.setVolatileDomain(
    ["lang": "en", "boardColumns": 4, "oldestFirst": false, "AppleAccentColor": 4], forName: UserDefaults.argumentDomain)

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.appearance = NSAppearance(named: .aqua)

let W: CGFloat = 1280, H: CGFloat = 800, scale: CGFloat = 2, fps = 25.0
let full = CGRect(x: 0, y: 0, width: W, height: H)
/// The part of the screen without menu bar and Dock, like NSScreen.visibleFrame.
let visible = CGRect(x: 0, y: 25, width: W, height: 703)

let blue = rgb(0x0A84FF)
let wallpaper = loadImage(assets.appendingPathComponent("wallpaper.jpg"))
let photos = ["photo1.jpg", "photo2.jpg"].map { loadImage(assets.appendingPathComponent($0)) }

// MARK: - Timeline (seconds)

// The story: someone needs this week's numbers for a meeting. Each number is on its own
// site, in its own tab, so it takes three screenshots to collect them.
struct Capture { let press, drag, done: Double }   // ⇧⌘4, drag starts, mouse up
let captures = [Capture(press: 1.0, drag: 1.5, done: 2.05),
                Capture(press: 2.9, drag: 3.35, done: 3.87),
                Capture(press: 4.75, drag: 5.2, done: 5.72)]
let clicks = [2.65, 4.45]   // the second and third tab
let thumbDelay = 0.12   // until Boardshot's corner thumbnail starts to fade in
let tPanel = 6.6        // ⇧⌘Space: the panel opens with the newest shot selected
let tRange = 7.6        // ⇧-click selects the other two
let tDrag = 8.1, tDrop = 9.2
let tSend = 9.9         // Return posts the pictures
let tReply = 10.9
let duration = 12.8

// MARK: - Desktop

func makeDesktop(_ menus: [String]) -> CGImage { render(full.size, scale: scale) {
    drawCover(wallpaper, in: full)
    // Menu bar: transparent since macOS 26
    symbol("apple.logo", center: CGPoint(x: 24, y: 12), 14, .white, weight: .medium)
    var x: CGFloat = 46
    for (i, s) in menus.enumerated() {
        x += text(s, CGPoint(x: x, y: 4), 13, .white, weight: i == 0 ? .bold : .medium) + 20
    }
    let clock = "Wed 18 Nov  10:42"
    x = W - 16 - textWidth(clock, 13, weight: .medium)
    text(clock, CGPoint(x: x, y: 4), 13, .white, weight: .medium)
    for s in ["switch.2", "magnifyingglass", "wifi", "battery.75percent"] {
        x -= 32
        symbol(s, center: CGPoint(x: x + 8, y: 12.5), 13, .white, weight: .medium)
    }
    x -= 32
    let icon = MenuBarIcon.make()
    NSImage(size: icon.size, flipped: false) { r in
        icon.draw(in: r); NSColor.white.set(); r.fill(using: .sourceAtop); return true
    }.draw(in: CGRect(x: x, y: 3.5, width: 18, height: 18), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)

    // Dock
    // The Mac's own app icons, read from this Mac. "Chat" is the made-up app in the clip.
    let icons: [(String, Bool)] = [
        ("/System/Library/CoreServices/Finder.app", true), ("/System/Applications/Apps.app", false), ("/Applications/Safari.app", true), ("Chat", true),
        ("/System/Applications/Mail.app", false), ("/System/Applications/Calendar.app", false), ("/System/Applications/Notes.app", false),
        ("/System/Applications/Music.app", true), ("/System/Applications/Photos.app", false),
        ("/System/Applications/Utilities/Terminal.app", true), ("/System/Applications/System Settings.app", false)]
        .filter { $0.0 == "Chat" || FileManager.default.fileExists(atPath: $0.0) }
    let size: CGFloat = 46, gap: CGFloat = 8, pad: CGFloat = 8
    let w = CGFloat(icons.count + 1) * (size + gap) - gap + 2 * pad + 14
    let dock = CGRect(x: (W - w) / 2, y: H - 6 - size - 2 * pad, width: w, height: size + 2 * pad)
    withShadow(14, 0.18, dy: 4) { fill(dock, rgb(0xFFFFFF, 0.28), radius: 22) }
    fill(dock, rgb(0xDDE8EE, 0.18), radius: 22)
    stroke(dock, rgb(0xFFFFFF, 0.35), radius: 22, width: 0.75)
    var dx = dock.minX + pad
    func tile(running: Bool, _ drawIcon: (CGRect) -> Void) {
        drawIcon(CGRect(x: dx, y: dock.minY + pad, width: size, height: size))
        if running { circle(CGPoint(x: dx + size / 2, y: dock.maxY - 3.5), 3.5, rgb(0x000000, 0.55)) }
        dx += size + gap
    }
    func system(_ icon: NSImage, in r: CGRect) {   // these have an empty margin around the shape
        icon.draw(in: r.insetBy(dx: -size * 0.11, dy: -size * 0.11), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
    for (path, running) in icons {
        tile(running: running) { r in
            guard path == "Chat" else {
                // Safari in /Applications is a link, which would add an alias arrow.
                return system(NSWorkspace.shared.icon(forFile: (path as NSString).resolvingSymlinksInPath), in: r)
            }
            withShadow(4, 0.22, dy: 1.5) { fill(r, rgb(0x4B3BC9), radius: 11) }
            clipped(r, radius: 11) { NSGradient(starting: rgb(0x7B6CF6), ending: rgb(0x4B3BC9))!.draw(in: r, angle: 90) }
            symbol("bubble.left.and.bubble.right.fill", center: CGPoint(x: r.midX, y: r.midY), 21, .white, weight: .medium)
        }
    }
    fill(CGRect(x: dx + 2, y: dock.minY + 12, width: 1, height: size - 8), rgb(0xFFFFFF, 0.4))
    dx += 14 - gap / 2
    tile(running: false) { system(NSImage(named: NSImage.trashEmptyName)!, in: $0) }
} }
let browserDesktop = makeDesktop(["Safari", "File", "Edit", "View", "History", "Bookmarks", "Window", "Help"])
let chatDesktop = makeDesktop(["Chat", "File", "Edit", "View", "Channel", "Window", "Help"])

// MARK: - Windows

let browser = CGRect(x: 44, y: 52, width: 690, height: 632)
let chatWin = CGRect(x: 770, y: 74, width: 466, height: 624)
let card = CGRect(x: browser.midX - 280, y: browser.minY + 170, width: 560, height: 384)
let selection = card.insetBy(dx: -10, dy: -10)
let tabs: [CGRect] = (0..<3).map { CGRect(x: browser.minX + CGFloat($0) * browser.width / 3, y: browser.minY + 52, width: browser.width / 3, height: 36) }

func window(_ r: CGRect, active: Bool, _ content: () -> Void) {
    withShadow(active ? 34 : 20, active ? 0.38 : 0.22, dy: active ? 14 : 7) { fill(r, .white, radius: 16) }
    clipped(r, radius: 16, content)
    stroke(r.insetBy(dx: -0.5, dy: -0.5), rgb(0x000000, 0.16), radius: 16.5, width: 0.5)
    for (i, c) in ([0xFF5F57, 0xFEBC2E, 0x28C840] as [UInt32]).enumerated() {
        circle(CGPoint(x: r.minX + 24 + CGFloat(i) * 21, y: r.minY + 26), 13, active ? rgb(c) : rgb(0xCFCFD3))
    }
}

let sites: [(tab: String, url: String, icon: String, color: UInt32, title: String, value: String, note: String)] = [
    ("Sales", "sales.example.com", "cart.fill", 0x2F6FED, "Sales this week", "$48,200", "Up 12% from last week"),
    ("Visitors", "visitors.example.com", "person.2.fill", 0x1E9E62, "Visitors this week", "12,640", "Up 8% from last week"),
    ("Reviews", "reviews.example.com", "star.fill", 0xF08A00, "Customer reviews", "4.8 out of 5", "316 new reviews this week"),
]

/// `step`: which tab is open.
func browserWindow(step: Int, active: Bool) {
    let r = browser, site = sites[step], color = rgb(site.color)
    window(r, active: active) {
        // Browser toolbar
        fill(CGRect(x: r.minX, y: r.minY, width: r.width, height: 52), rgb(0xF6F6F8))
        symbol("chevron.left", center: CGPoint(x: r.minX + 112, y: r.minY + 26), 14, rgb(0x6E6E73), weight: .medium)
        symbol("chevron.right", center: CGPoint(x: r.minX + 140, y: r.minY + 26), 14, rgb(0xC4C4C9), weight: .medium)
        let bar = CGRect(x: r.midX - 150, y: r.minY + 11, width: 320, height: 30)
        fill(bar, rgb(0xE9E9EC), radius: 15)
        let uw = textWidth(site.url, 13)
        symbol("lock.fill", center: CGPoint(x: bar.midX - uw / 2 - 8, y: bar.midY), 9.5, grey)
        text(site.url, CGPoint(x: bar.midX - uw / 2 + 2, y: bar.minY + 7), 13, rgb(0x3A3A3C))
        symbol("square.and.arrow.up", center: CGPoint(x: r.maxX - 60, y: r.minY + 25), 14, rgb(0x6E6E73))
        symbol("plus", center: CGPoint(x: r.maxX - 28, y: r.minY + 26), 14, rgb(0x6E6E73))
        // Tabs
        for (i, t) in tabs.enumerated() {
            let on = i == step, w = textWidth(sites[i].tab, 13.5, weight: .medium)
            fill(t, on ? .white : rgb(0xE6E6EA))
            fill(CGRect(x: t.maxX - 1, y: t.minY, width: 1, height: t.height), rgb(0xD2D2D7))
            symbol(sites[i].icon, center: CGPoint(x: t.midX - w / 2 - 6, y: t.midY), 13, rgb(sites[i].color))
            text(sites[i].tab, CGPoint(x: t.midX - w / 2 + 10, y: t.minY + 9), 13.5, on ? ink : rgb(0x6E6E73), weight: .medium)
        }
        // Page, in the site's own colour
        let page = CGRect(x: r.minX, y: tabs[0].maxY, width: r.width, height: r.maxY - tabs[0].maxY)
        fill(page, color.blended(withFraction: 0.9, of: .white)!)
        fill(CGRect(x: page.minX, y: page.minY, width: page.width, height: 50), color)
        symbol(site.icon, center: CGPoint(x: page.minX + 42, y: page.minY + 25), 17, .white)
        text(site.tab, CGPoint(x: page.minX + 64, y: page.minY + 14), 17, .white, weight: .bold)
        // The card that gets captured
        let c = card, left = c.minX + 30, right = c.maxX - 30
        withShadow(14, 0.07, dy: 4) { fill(c, .white, radius: 16) }
        text(site.title, CGPoint(x: left, y: c.minY + 22), 20, rgb(0x6E6E73), weight: .semibold)
        text(site.value, CGPoint(x: left, y: c.minY + 48), 46, ink, weight: .bold)
        text(site.note, CGPoint(x: left, y: c.minY + 108), 17, step == 2 ? grey : rgb(0x1F8A4C), weight: .semibold)
        let plot = CGRect(x: left, y: c.minY + 156, width: right - left, height: 176)
        let days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"], column = plot.width / 7
        if step < 2 {
            for (i, d) in days.enumerated() {
                text(d, CGPoint(x: plot.minX + (CGFloat(i) + 0.5) * column - textWidth(d, 14) / 2, y: plot.maxY + 10), 14, grey)
            }
        }
        switch step {
        case 0:
            for (i, v) in [0.45, 0.52, 0.48, 0.63, 0.78, 1.0, 0.86].enumerated() {
                let h = plot.height * CGFloat(v)
                fill(CGRect(x: plot.minX + CGFloat(i) * column + 12, y: plot.maxY - h, width: column - 24, height: h), color, radius: 7)
            }
        case 1:
            let points = [0.30, 0.42, 0.38, 0.58, 0.66, 0.92, 0.80].enumerated().map {
                CGPoint(x: plot.minX + (CGFloat($0.offset) + 0.5) * column, y: plot.maxY - plot.height * CGFloat($0.element))
            }
            let line = NSBezierPath()
            line.move(to: points[0])
            points.dropFirst().forEach { line.line(to: $0) }
            let area = line.copy() as! NSBezierPath
            area.line(to: CGPoint(x: points[6].x, y: plot.maxY)); area.line(to: CGPoint(x: points[0].x, y: plot.maxY)); area.close()
            color.withAlphaComponent(0.18).setFill(); area.fill()
            line.lineWidth = 5; line.lineJoinStyle = .round; line.lineCapStyle = .round
            color.setStroke(); line.stroke()
            points.forEach { circle($0, 13, color) }
        default:
            for (i, v) in [0.86, 0.10, 0.03, 0.01, 0.0].enumerated() {   // share of 5, 4, 3, 2, 1 stars
                let y = plot.minY + CGFloat(i) * 40
                text("\(5 - i)", CGPoint(x: plot.minX, y: y), 18, ink, weight: .semibold)
                symbol("star.fill", center: CGPoint(x: plot.minX + 25, y: y + 11), 15, color)
                let track = CGRect(x: plot.minX + 48, y: y + 3, width: plot.width - 48, height: 16)
                fill(track, rgb(0xEEEEF1), radius: 8)
                if v > 0 { fill(CGRect(x: track.minX, y: track.minY, width: max(16, track.width * CGFloat(v)), height: 16), color, radius: 8) }
            }
        }
    }
}

// The screenshots taken in the clip: exactly what the selection covers at each step.
let newShots: [CGImage] = (0..<3).map { step in
    render(selection.size, scale: 2) {
        NSGraphicsContext.current?.cgContext.translateBy(x: -selection.minX, y: -selection.minY)
        browserWindow(step: step, active: true)
    }
}

struct Message { let who: String, color: UInt32, time: String, text: String }
let history = [
    Message(who: "Ken", color: 0x2E9BB5, time: "09:41", text: "Coffee machine is working again."),
    Message(who: "Mai", color: 0xE8833A, time: "09:47", text: "Morning, everyone!"),
    Message(who: "You", color: 0x0A84FF, time: "09:52", text: "Morning!"),
    Message(who: "Ken", color: 0x2E9BB5, time: "10:03", text: "New product photos are live."),
    Message(who: "You", color: 0x0A84FF, time: "10:15", text: "They look great."),
    Message(who: "Ken", color: 0x2E9BB5, time: "10:16", text: "Thanks!"),
    Message(who: "Mai", color: 0xE8833A, time: "10:40", text: "I have a meeting at 11:00."),
    Message(who: "Mai", color: 0xE8833A, time: "10:41", text: "Can you send me sales, visitors and reviews?"),
    Message(who: "You", color: 0x0A84FF, time: "10:41", text: "Sure, one minute."),
]
let picture = CGSize(width: 184, height: 184 * selection.height / selection.width)

/// `attached`: the pictures wait in the composer. `sent`, `replied`: 0...1 as the message scrolls in.
func chat(active: Bool, target: Bool = false, attached: Bool = false, sent: CGFloat = 0, replied: CGFloat = 0) {
    let r = chatWin
    window(r, active: active) {
        let composer = CGRect(x: r.minX + 14, y: r.maxY - (attached ? 136 : 58), width: r.width - 28, height: attached ? 122 : 44)
        let list = CGRect(x: r.minX, y: r.minY + 53, width: r.width, height: composer.minY - 12 - r.minY - 53)
        let row: CGFloat = 54, pictureRow = 2 * (picture.height + 6) + 34
        clipped(list, radius: 0) {
            var y = list.maxY - row * CGFloat(history.count) - pictureRow * sent - row * replied
            func header(_ m: Message) {
                circle(CGPoint(x: r.minX + 34, y: y + 18), 32, rgb(m.color))
                let i = String(m.who.prefix(1))
                text(i, CGPoint(x: r.minX + 34 - textWidth(i, 14, weight: .semibold) / 2, y: y + 9), 14, .white, weight: .semibold)
                let w = text(m.who, CGPoint(x: r.minX + 60, y: y), 13.5, ink, weight: .semibold)
                text(m.time, CGPoint(x: r.minX + 67 + w, y: y + 2), 11, grey)
                text(m.text, CGPoint(x: r.minX + 60, y: y + 19), 13.5, rgb(0x2C2C2E))
            }
            for m in history { header(m); y += row }
            if sent > 0 {
                header(Message(who: "You", color: 0x0A84FF, time: "10:42", text: ""))
                for (i, img) in newShots.enumerated() {   // two in a row
                    let p = CGRect(x: r.minX + 60 + CGFloat(i % 2) * (picture.width + 6), y: y + 22 + CGFloat(i / 2) * (picture.height + 6),
                                   width: picture.width, height: picture.height)
                    clipped(p, radius: 9) { draw(img, in: p) }
                    stroke(p, rgb(0xD8D8DC), radius: 9)
                }
                y += pictureRow
            }
            if replied > 0 { header(Message(who: "Mai", color: 0xE8833A, time: "10:42", text: "Perfect, that’s all I need. Thank you!")) }
        }
        fill(CGRect(x: r.minX, y: r.minY, width: r.width, height: 52), rgb(0xFBFBFC))
        fill(CGRect(x: r.minX, y: r.minY + 52, width: r.width, height: 1), hair)
        text("# weekly-numbers", CGPoint(x: r.minX + 96, y: r.minY + 10), 14, ink, weight: .semibold)
        text("8 members", CGPoint(x: r.minX + 96, y: r.minY + 28), 11, grey)
        symbol("magnifyingglass", center: CGPoint(x: r.maxX - 58, y: r.minY + 26), 14, rgb(0x6E6E73))
        symbol("sidebar.right", center: CGPoint(x: r.maxX - 28, y: r.minY + 26), 14, rgb(0x6E6E73))

        fill(composer, .white, radius: 14)
        stroke(composer, target ? blue : rgb(0xD2D2D7), radius: 14, width: target ? 2 : 1)
        let line = composer.maxY - 22
        symbol("plus.circle", center: CGPoint(x: composer.minX + 22, y: line), 16, grey)
        text("Message #weekly-numbers", CGPoint(x: composer.minX + 42, y: line - 8), 13.5, rgb(0xAEAEB2))
        symbol("face.smiling", center: CGPoint(x: composer.maxX - 52, y: line), 15, grey)
        symbol("arrow.up.circle.fill", center: CGPoint(x: composer.maxX - 22, y: line), 20, attached ? blue : rgb(0xD2D2D7))
        if attached {
            for (i, img) in newShots.enumerated() {
                let p = CGRect(x: composer.minX + 14 + CGFloat(i) * 104, y: composer.minY + 12, width: 92, height: 62)
                clipped(p, radius: 8) { drawCover(img, in: p) }
                stroke(p, rgb(0xD2D2D7), radius: 8)
                symbol("xmark.circle.fill", center: CGPoint(x: p.maxX - 1, y: p.minY + 2), 14, rgb(0x48484A))
            }
        }
    }
}

// MARK: - Boardshot's real panel, in a window outside the screen

try? FileManager.default.removeItem(at: shotsDir)
try! FileManager.default.createDirectory(at: shotsDir, withIntermediateDirectories: true)
let now = Date()
for (i, img) in (newShots.reversed() + sampleShots(photos: photos)).enumerated() {
    let url = shotsDir.appendingPathComponent(String(format: "Screenshot %02d.png", i))
    savePNG(img, url)
    try! FileManager.default.setAttributes([.creationDate: now.addingTimeInterval(-Double(i) * 900)], ofItemAtPath: url.path)
}

func child<T>(_ o: Any, _ name: String) -> T {
    Mirror(reflecting: o).children.first { $0.label == name }!.value as! T
}

let outside = CGPoint(x: -9000, y: -9000)
/// The clip's desktop, behind the windows being captured, for their glass to pick up.
let backdrop = NSWindow(contentRect: CGRect(origin: outside, size: full.size), styleMask: .borderless, backing: .buffered, defer: false)
backdrop.contentView = NSImageView(image: NSImage(cgImage: render(full.size, scale: scale) {
    draw(browserDesktop, in: full); browserWindow(step: 2, active: false); chat(active: false)
}, size: full.size))

/// Parks a window over the backdrop, `r` being its place in the clip.
func park(_ w: NSWindow, at r: CGRect) {
    w.setFrame(CGRect(x: outside.x + r.minX, y: outside.y + H - r.maxY, width: r.width, height: r.height), display: true)
    w.orderFrontRegardless()
}

/// The backdrop with `w` on it, as macOS composites them. CALayer.render(in:) leaves glass out.
/// The call is gone from the Swift SDK but still works, and needs no permission for our own windows.
func capture(_ w: NSWindow) -> CGImage {
    typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?
    RunLoop.main.run(until: Date().addingTimeInterval(1))
    var ids = [w, backdrop].map { UnsafeRawPointer(bitPattern: UInt($0.windowNumber)) }
    guard let f = dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImageFromArray"),
          let img = unsafeBitCast(f, to: Capture.self)(.null, CFArrayCreate(nil, &ids, 2, nil), 0)?.takeRetainedValue()
              // The corner thumbnail's shadow reaches past the right edge.
              .cropping(to: CGRect(x: 0, y: 0, width: W * scale, height: H * scale)),
          img.width == Int(W * scale), img.height == Int(H * scale) else {
        FileHandle.standardError.write(Data("Couldn't capture the panel at 2x. Is a Retina display on?\n".utf8))
        exit(1)
    }
    return render(full.size, scale: scale) { draw(img, in: full) }   // to sRGB
}

// The panel has keyboard focus in the app; look that way without taking it from the user.
let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
for name in ["isKeyWindow", "hasKeyAppearance"] {
    class_replaceMethod(ClipPanel.self, NSSelectorFromString(name), imp_implementationWithBlock(yes), "B@:")
}
let controller = PanelController(store: ShotStore(folder: shotsDir))
let panel: ClipPanel = child(controller, "panel")
let grid: GridView = child(controller, "grid")
// Same placement as PanelController.positionOnActiveScreen, flipped.
let panelRect: CGRect = {
    let s = panel.frame.size
    return CGRect(x: (visible.midX - s.width / 2).rounded(), y: (visible.midY - visible.height * 0.08 - s.height / 2).rounded(),
                  width: s.width, height: s.height)
}()
backdrop.orderFrontRegardless()
park(panel, at: panelRect)
RunLoop.main.run(until: Date().addingTimeInterval(2))   // thumbnails load

/// The screen with the panel's first `count` shots selected.
func panelImage(selected count: Int) -> CGImage {
    grid.selectionIndexPaths = Set((0..<count).map { IndexPath(item: $0, section: 0) })
    return capture(panel)
}
let panelOne = panelImage(selected: 1), panelAll = panelImage(selected: 3)
/// The first three cells (newest shot first).
let cells: [CGRect] = (0..<3).map {
    let v = grid.item(at: IndexPath(item: $0, section: 0))!.view
    let f = v.convert(v.bounds, to: nil)
    return CGRect(x: panelRect.minX + f.minX, y: panelRect.maxY - f.maxY, width: f.width, height: f.height)
}
panel.orderOut(nil)

// Same size, place and look as CornerThumb: glass showing 5 points around the picture.
let thumb: CGRect = {
    let s = min(210 / selection.width, 140 / selection.height)
    let sz = CGSize(width: (selection.width * s + 10).rounded(), height: (selection.height * s + 10).rounded())
    return CGRect(x: visible.maxX - sz.width - 20, y: visible.maxY - sz.height - 20, width: sz.width, height: sz.height)
}()
/// What the thumbnail and its shadow cover: only the chat and the wallpaper, which stay the same meanwhile.
let thumbArea = thumb.insetBy(dx: -40, dy: -40).intersection(full)
let thumbImages: [CGImage] = newShots.map { shot in
    let content = NSView(frame: CGRect(origin: .zero, size: thumb.size))
    let picture = NSImageView(image: NSImage(cgImage: shot, size: selection.size))
    picture.imageScaling = .scaleProportionallyUpOrDown
    picture.wantsLayer = true
    picture.layer?.cornerRadius = 10
    picture.layer?.cornerCurve = .continuous
    picture.layer?.masksToBounds = true
    picture.frame = content.bounds.insetBy(dx: 5, dy: 5)
    content.addSubview(picture)
    let w = NSPanel(contentRect: content.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    w.backgroundColor = .clear
    w.isOpaque = false
    w.hasShadow = true
    w.contentView = boardSurface(holding: content, radius: 14)
    park(w, at: thumb)
    defer { w.orderOut(nil) }
    return capture(w).cropping(to: thumbArea.applying(CGAffineTransform(scaleX: scale, y: scale)))!
}
backdrop.orderOut(nil)

// MARK: - Pointer

struct Move { let from: CGPoint, to: CGPoint, start: Double, end: Double, bend: CGFloat }
let grab = CGPoint(x: cells[2].midX + 12, y: cells[2].midY + 10)
let dropAt = CGPoint(x: chatWin.minX + 190, y: chatWin.maxY - 42)
let corner = CGPoint(x: selection.maxX, y: selection.maxY)
let rest = CGPoint(x: corner.x + 14, y: corner.y - 50)
let tabPoints = [1, 2].map { CGPoint(x: tabs[$0].midX + 14, y: tabs[$0].midY + 5) }
let moves: [Move] = {
    var m: [Move] = []
    for (i, c) in captures.enumerated() {
        let from = [CGPoint(x: 700, y: 640), tabPoints[0], tabPoints[1]][i]
        m.append(Move(from: from, to: selection.origin, start: c.press - (i == 0 ? 0.3 : 0.12), end: c.drag - 0.05, bend: 30))
        m.append(Move(from: selection.origin, to: corner, start: c.drag, end: c.done - 0.07, bend: -12))
        if i < 2 { m.append(Move(from: corner, to: tabPoints[i], start: c.done + 0.06, end: clicks[i] - 0.08, bend: 12)) }
    }
    return m + [
        Move(from: corner, to: rest, start: 6.0, end: 6.35, bend: 6),
        Move(from: rest, to: grab, start: 6.85, end: 7.5, bend: -34),
        Move(from: grab, to: dropAt, start: tDrag, end: 9.02, bend: -40),
        Move(from: dropAt, to: CGPoint(x: dropAt.x + 96, y: dropAt.y + 66), start: 10.2, end: 10.7, bend: 10),
    ]
}()

/// Quick start, slow arrival, slightly off a straight line: how a hand moves a mouse.
func pointer(_ t: Double) -> CGPoint {
    guard let m = moves.last(where: { t >= $0.start }) else { return moves[0].from }
    let x = min(1, (t - m.start) / (m.end - m.start))
    let e = CGFloat(x * x * x * (x * (x * 6 - 15) + 10)) * 0.55 + CGFloat(1 - pow(1 - x, 3)) * 0.45
    let dx = m.to.x - m.from.x, dy = m.to.y - m.from.y, len = max(1, hypot(dx, dy))
    let side = 4 * e * (1 - e) * m.bend
    return CGPoint(x: m.from.x + dx * e - dy / len * side, y: m.from.y + dy * e + dx / len * side)
}

func arrow(_ p: CGPoint, _ c: NSCursor = .arrow) {
    c.image.draw(in: CGRect(x: p.x - c.hotSpot.x, y: p.y - c.hotSpot.y, width: c.image.size.width, height: c.image.size.height),
                 from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
}

/// The ⇧⌘4 crosshair with its two numbers: position before the drag, size during it.
func crosshair(_ p: CGPoint, _ a: CGFloat, _ b: CGFloat) {
    for (w, c) in [(3.0, rgb(0xFFFFFF, 0.75)), (1.0, rgb(0x000000, 0.9))] as [(CGFloat, NSColor)] {
        fill(CGRect(x: p.x - 11, y: p.y - w / 2, width: 22, height: w), c)
        fill(CGRect(x: p.x - w / 2, y: p.y - 11, width: w, height: 22), c)
    }
    grouped {
        let halo = NSShadow()
        halo.shadowBlurRadius = 4; halo.shadowColor = .white; halo.set()
        for (i, v) in [a, b].enumerated() { text("\(Int(v))", CGPoint(x: p.x + 9, y: p.y + 7 + CGFloat(i) * 12), 10.5, .black, weight: .medium) }
    }
}

func keycap(_ label: String, _ t: Double, from: Double, to: Double) {
    guard t >= from, t < to else { return }
    let a = min(1, (t - from) / 0.12, (to - t) / 0.2)
    let w = textWidth(label, 19, weight: .semibold) + 36
    let r = CGRect(x: (W - w) / 2, y: visible.maxY - 58, width: w, height: 42)
    grouped {
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.setAlpha(CGFloat(a))
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        fill(r, rgb(0x000000, 0.74), radius: 12)
        text(label, CGPoint(x: r.minX + 18, y: r.minY + 9), 19, .white, weight: .semibold)
        ctx.endTransparencyLayer()
    }
}

// MARK: - Frames

var cache: [String: CGImage] = [:]
/// The desktop and windows in one state; kept, since most frames only move the pointer.
func scene(_ key: String, desktop: CGImage, _ windows: () -> Void) -> CGImage {
    if let c = cache[key] { return c }
    let img = render(full.size, scale: scale) { draw(desktop, in: full); windows() }
    cache[key] = img
    return img
}

func progress(_ t: Double, _ start: Double, _ length: Double) -> CGFloat {
    let x = max(0, min(1, (t - start) / length))
    return CGFloat(1 - pow(1 - x, 3))
}

func frame(_ t: Double) {
    let p = pointer(t)
    let overChat = t >= tDrag && t < tDrop && chatWin.contains(p)
    let sent = progress(t, tSend, 0.24), replied = progress(t, tReply, 0.24)
    let step = clicks.filter { t >= $0 }.count
    // The browser is in front until the panel opens; after the drop, the chat is.
    let browsing = t < tPanel, chatting = t >= tDrop, attached = t >= tDrop && t < tSend
    let base = scene("\(step) \(browsing) \(chatting) \(overChat) \(attached) \(sent) \(replied)", desktop: chatting ? chatDesktop : browserDesktop) {
        browserWindow(step: step, active: browsing)
        chat(active: chatting, target: overChat, attached: attached, sent: sent, replied: replied)
    }
    draw(base, in: full)

    let capture = captures.firstIndex { t >= $0.press && t < $0.done }
    if let i = capture, t >= captures[i].drag {
        let a = selection.origin
        let r = CGRect(x: a.x, y: a.y, width: max(1, p.x - a.x), height: max(1, p.y - a.y))
        fill(r, rgb(0x000000, 0.13))
        stroke(r, rgb(0xFFFFFF, 0.95), width: 1)
    }
    // Each new shot replaces the last one's thumbnail, as in the app.
    if t < tPanel, let i = captures.lastIndex(where: { t >= $0.done + thumbDelay }) {
        draw(thumbImages[i], in: thumbArea, alpha: CGFloat(min(1, (t - captures[i].done - thumbDelay) / 0.18)))
    }
    let dragging = t >= tDrag + 0.08 && t < tDrop
    if t >= tPanel && !dragging && t < tDrop { draw(t < tRange ? panelOne : panelAll, in: full) }

    for c in captures { keycap("⇧ ⌘ 4", t, from: c.press - 0.08, to: c.press + 0.85) }
    keycap("⇧ ⌘ Space", t, from: tPanel - 0.12, to: tPanel + 0.7)
    keycap("⇧ click", t, from: tRange - 0.15, to: tRange + 0.55)
    keycap("return ↩", t, from: tSend - 0.12, to: tSend + 0.75)

    if dragging {   // the pictures lift out of their cells and gather under the pointer
        let gather = progress(t, tDrag + 0.08, 0.35)
        for i in 0..<3 {   // the one under the pointer goes on top
            let img = newShots[2 - i], cell = cells[i], size = selection.size
            let s = min(cell.width / size.width, cell.height / size.height)
            let back = CGFloat(2 - i)
            let x = cell.midX + (cells[2].midX - back * 9 - cell.midX) * gather, y = cell.midY - back * 9 * gather
            let r = CGRect(x: x - size.width * s / 2 + p.x - grab.x, y: y - size.height * s / 2 + p.y - grab.y, width: size.width * s, height: size.height * s)
            withShadow(5, 0.2, dy: 1) { fill(r, .white, radius: 2) }
            draw(img, in: r)
        }
    }
    if let i = capture {
        let a = selection.origin
        t < captures[i].drag ? crosshair(p, p.x, p.y) : crosshair(p, max(0, p.x - a.x), max(0, p.y - a.y))
    } else {
        arrow(p, overChat ? .dragCopy : .arrow)
    }
    if dragging {   // macOS counts dragged items in a red badge
        let b = CGPoint(x: p.x + 24, y: p.y - 4)
        circle(b, 20, rgb(0xFF3B30))
        text("3", CGPoint(x: b.x - textWidth("3", 12, weight: .semibold) / 2, y: b.y - 7.5), 12, .white, weight: .semibold)
    }
}

let stills = [1.8, 2.6, 3.64, 4.4, 5.52, 6.2, 7.2, 7.8, 8.2, 8.6, 9.6, 12.4].map { ($0 * fps).rounded() }
for i in 0..<Int(duration * fps) {
    autoreleasepool {
        let img = render(full.size, scale: scale) { frame(Double(i) / fps) }
        if stills.contains(Double(i)) { savePNG(img, work.appendingPathComponent("still-\(Double(i) / fps).png")) }
        FileHandle.standardOutput.write(img.dataProvider!.data! as Data)
    }
}
