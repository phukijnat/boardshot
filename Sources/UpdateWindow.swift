import AppKit
import Sparkle

/// The update window. Sparkle still checks, downloads, verifies and installs;
/// this only shows what it is doing and passes the user's choice back.
final class UpdateWindow: NSObject, SPUUserDriver {
    private enum Badge { case none, update, done, problem }

    private let width: CGFloat = 400
    private var window: NSWindow?
    private var ring = UpdateRing()
    private var subtitle = NSTextField(labelWithString: "")
    private var newVersion = ""
    private var notes = ""
    private var expected: UInt64 = 0
    private var received: UInt64 = 0
    private var actions: [() -> Void] = []
    private var closing: Timer?

    var windowNumber: Int { window?.windowNumber ?? 0 }

    /// Shown once after an update. Leaves the keyboard with the app in use and
    /// closes by itself, but not under the pointer or while VoiceOver is on.
    func showUpdated() {
        newVersion = ""
        notes = ""
        present(tr("Updated to version \(AppInfo.version). \(AppInfo.name) is running in the menu bar."), badge: .done,
                primary: (tr("OK"), { [weak self] in self?.dismissUpdateInstallation() }),
                whatsNew: #selector(openReleasePage))
        window?.orderFrontRegardless()
        guard !NSWorkspace.shared.isVoiceOverEnabled else { return }
        closeSoon(after: 8)
    }

    private func closeSoon(after seconds: TimeInterval) {
        closing = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            guard let self, let window = self.window else { return }
            if window.frame.contains(NSEvent.mouseLocation) { self.closeSoon(after: 2) } else { self.dismissUpdateInstallation() }
        }
    }

    @objc private func openReleasePage() {
        if let url = URL(string: "https://github.com/phukijnat/boardshot/releases/tag/v\(AppInfo.version)") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: SPUUserDriver

    /// Only for someone who never saw the welcome window, which asks the same.
    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        SPUStandardUserDriver(hostBundle: .main, delegate: nil).show(request, reply: reply)
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        newVersion = ""
        notes = ""
        present(tr("Checking for updates…"), spinning: true, links: [(tr("Cancel"), cancellation)])
        focus()
    }

    func showUpdateFound(with item: SUAppcastItem, state: SPUUserUpdateState,
                         reply: @escaping (SPUUserUpdateChoice) -> Void) {
        newVersion = item.displayVersionString
        notes = Self.plainNotes(item.itemDescription ?? "")
        let update = {
            if item.isInformationOnlyUpdate {   // nothing to install, only a page to read
                if let url = item.infoURL { NSWorkspace.shared.open(url) }
                reply(.dismiss)
            } else {
                reply(.install)
            }
        }
        present(tr("Version \(newVersion) is available. You have \(AppInfo.version)."), badge: .update,
                primary: (tr("Update"), update),
                links: [(tr("Later"), { reply(.dismiss) }), (tr("Skip This Version"), { reply(.skip) })])
        // A scheduled check shows the window without taking the keyboard from the app in use.
        if state.userInitiated { focus() } else { window?.orderFrontRegardless() }
    }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}   // ours are inside the appcast
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}

    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        let e = error as NSError
        let reason = (e.userInfo[SPUNoUpdateFoundReasonKey] as? NSNumber)
            .flatMap { SPUNoUpdateFoundReason(rawValue: OSStatus($0.intValue)) }
        let latest = reason == .onLatestVersion || reason == .onNewerThanLatestVersion
        present(latest ? tr("You're up to date. Version \(AppInfo.version) is the newest.") : Self.message(e),
                badge: latest ? .done : .problem, primary: (tr("OK"), acknowledgement))
        focus()
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        present(Self.message(error as NSError), badge: .problem, primary: (tr("OK"), acknowledgement))
        focus()
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        expected = 0
        received = 0
        present(tr("Downloading version \(newVersion)…"), spinning: true, links: [(tr("Cancel"), cancellation)])
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        expected = expectedContentLength
    }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        received += length
        guard expected > 0 else { return }
        let done = min(1, Double(received) / Double(expected))
        ring.progress = done
        subtitle.stringValue = tr("Downloading version \(newVersion)… \("\(Int(done * 100))%")")
    }

    func showDownloadDidStartExtractingUpdate() {
        present(tr("Getting version \(newVersion) ready…"), spinning: true)
    }

    func showExtractionReceivedProgress(_ progress: Double) { ring.progress = progress }

    /// Update was already chosen, so go straight on.
    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) { reply(.install) }

    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool,
                              retryTerminatingApplication: @escaping () -> Void) {
        present(tr("Installing. \(AppInfo.name) will restart."), badge: .done)
        ring.finish()
    }

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
        acknowledgement()
    }

    func showUpdateInFocus() { focus() }

    func dismissUpdateInstallation() {
        closing?.invalidate()
        actions = []
        window?.close()
        window = nil
    }

    // MARK: Layout

    private func present(_ message: String, spinning: Bool = false, badge: Badge = .none,
                         primary: (String, () -> Void)? = nil, links: [(String, () -> Void)] = [],
                         whatsNew: Selector? = nil) {
        closing?.invalidate()
        let icon = NSImageView(image: NSApp.applicationIconImage ?? NSImage())
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.setAccessibilityElement(false)
        ring = UpdateRing()
        if spinning { ring.spin() }
        let badgeView = Self.badgeView(badge)

        let art = NSView()
        for v in [ring, icon, badgeView] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            art.addSubview(v)
        }
        NSLayoutConstraint.activate([
            art.widthAnchor.constraint(equalToConstant: UpdateRing.size),
            art.heightAnchor.constraint(equalToConstant: UpdateRing.size),
            ring.leadingAnchor.constraint(equalTo: art.leadingAnchor),
            ring.trailingAnchor.constraint(equalTo: art.trailingAnchor),
            ring.topAnchor.constraint(equalTo: art.topAnchor),
            ring.bottomAnchor.constraint(equalTo: art.bottomAnchor),
            icon.centerXAnchor.constraint(equalTo: art.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: art.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 88),
            icon.heightAnchor.constraint(equalToConstant: 88),
            badgeView.centerXAnchor.constraint(equalTo: art.centerXAnchor, constant: 40),
            badgeView.centerYAnchor.constraint(equalTo: art.centerYAnchor, constant: 40),
        ])

        let name = NSTextField(labelWithString: AppInfo.name)
        name.font = .systemFont(ofSize: 24, weight: .bold)
        subtitle = NSTextField(wrappingLabelWithString: message)
        subtitle.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
        subtitle.textColor = bodyColor
        subtitle.alignment = .center
        subtitle.isSelectable = false
        subtitle.preferredMaxLayoutWidth = width - 64

        let column = NSStackView(views: [art, name, subtitle])
        column.orientation = .vertical
        column.spacing = 14
        column.setCustomSpacing(4, after: name)
        if !newVersion.isEmpty { column.addArrangedSubview(versions()) }

        actions = []
        if let primary {
            let b = button(primary.0, primary.1)
            b.bezelStyle = .rounded
            b.controlSize = .large
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) { b.controlSize = .extraLarge; b.borderShape = .capsule }
            #endif
            b.font = .systemFont(ofSize: 14, weight: .semibold)
            b.bezelColor = .controlAccentColor
            b.keyEquivalent = "\r"
            b.widthAnchor.constraint(equalToConstant: width - 64).isActive = true
            column.addArrangedSubview(b)
        }
        if !links.isEmpty {
            let row = NSStackView(views: links.enumerated().map { i, link in
                let b = button(link.0, link.1)
                b.isBordered = false
                b.font = .systemFont(ofSize: 13, weight: .medium)
                b.contentTintColor = bodyColor
                if i == 0 { b.keyEquivalent = "\u{1b}" }   // Esc: Later or Cancel
                return b
            })
            row.spacing = 22
            column.addArrangedSubview(row)
        }

        let root = NSView(frame: NSRect(x: 0, y: 0, width: width, height: 100))
        column.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: root.topAnchor, constant: 34),
            column.centerXAnchor.constraint(equalTo: root.centerXAnchor),
        ])
        if let whatsNew = whatsNew ?? (notes.isEmpty ? nil : #selector(showNotes(_:))) {
            let log = NSButton.tool("list.bullet.rectangle", title: tr("What's New"),
                                    target: self, action: whatsNew)
            log.controlSize = .regular
            log.font = .systemFont(ofSize: 12, weight: .medium)
            log.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(log)
            NSLayoutConstraint.activate([
                log.topAnchor.constraint(equalTo: root.topAnchor, constant: 16),
                log.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
            ])
        }
        root.frame.size.height = column.fittingSize.height + 34 + 26
        show(root)
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: message, .priority: NSAccessibilityPriorityLevel.medium.rawValue,
        ])
    }

    /// Keeps the window's top edge and centre in place while its height changes.
    private func show(_ root: NSView) {
        let size = root.frame.size
        let w: NSWindow
        if let window {
            w = window
        } else {
            w = KeyWindow(contentRect: root.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            w.title = tr("\(AppInfo.name) Update")
            w.isOpaque = false
            w.backgroundColor = .clear
            w.hasShadow = true
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.collectionBehavior = [.moveToActiveSpace]
            if let area = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame {
                w.setFrameOrigin(NSPoint(x: area.midX - size.width / 2, y: area.midY - size.height / 2 + 60))
            }
            window = w
        }
        let top = w.frame.maxY
        w.contentView = boardSurface(holding: root)
        w.setFrame(NSRect(x: w.frame.minX, y: top - size.height, width: size.width, height: size.height), display: true)
        w.invalidateShadow()
    }

    private func focus() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func button(_ title: String, _ action: @escaping () -> Void) -> NSButton {
        let b = NSButton(title: title, target: self, action: #selector(pressed(_:)))
        b.tag = actions.count
        actions.append(action)
        return b
    }

    /// Sparkle's replies may be used once, so the first press takes them all.
    @objc private func pressed(_ sender: NSButton) {
        guard actions.indices.contains(sender.tag) else { return }
        let action = actions[sender.tag]
        actions = []
        action()
    }

    private func versions() -> NSView {
        let old = NSTextField(labelWithString: AppInfo.version)
        old.textColor = bodyColor
        let arrow = NSImageView(image: NSImage(systemSymbolName: "arrow.right", accessibilityDescription: nil) ?? NSImage())
        arrow.contentTintColor = .controlAccentColor
        let new = NSTextField(labelWithString: newVersion)
        for l in [old, new] { l.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold) }
        let row = Pill(views: [old, arrow, new])
        row.spacing = 10
        row.edgeInsets = NSEdgeInsets(top: 7, left: 16, bottom: 7, right: 16)
        return row
    }

    private static func badgeView(_ badge: Badge) -> NSImageView {
        let (symbol, color): (String, NSColor)
        switch badge {
        case .none: return NSImageView()
        case .update: (symbol, color) = ("arrow.down.circle.fill", .controlAccentColor)
        case .done: (symbol, color) = ("checkmark.circle.fill", .systemGreen)
        case .problem: (symbol, color) = ("exclamationmark.circle.fill", .systemOrange)
        }
        let config = NSImage.SymbolConfiguration(pointSize: 26, weight: .semibold)
            .applying(.init(paletteColors: [.white, color]))
        let v = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) ?? NSImage())
        v.setAccessibilityElement(false)
        return v
    }

    // MARK: What's new

    @objc private func showNotes(_ sender: NSButton) {
        let style = NSMutableParagraphStyle()
        style.headIndent = 14
        style.tabStops = [NSTextTab(textAlignment: .left, location: 14)]
        style.paragraphSpacing = 8
        let scroll = NSTextView.scrollableTextView()
        scroll.frame = NSRect(x: 0, y: 0, width: 380, height: 300)
        scroll.drawsBackground = false
        if let text = scroll.documentView as? NSTextView {
            text.isEditable = false
            text.drawsBackground = false
            text.textContainerInset = NSSize(width: 12, height: 14)
            text.textStorage?.setAttributedString(NSAttributedString(string: notes, attributes: [
                .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.labelColor, .paragraphStyle: style,
            ]))
        }
        let page = NSViewController()
        page.view = scroll
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = page
        popover.contentSize = scroll.frame.size
        popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .maxY)
    }

    /// release.sh writes the notes as a plain <ul> list, so no web view is needed.
    static func plainNotes(_ html: String) -> String {
        html.replacingOccurrences(of: "<li>", with: "•\t")
            .replacingOccurrences(of: "</?[a-z]+>", with: "", options: .regularExpression)
            .split(separator: "\n").joined(separator: "\n")
    }

    // MARK: Text

    private static func message(_ e: NSError) -> String {
        [e.localizedDescription, e.localizedRecoverySuggestion].compactMap { $0 }.joined(separator: " ")
    }
}

private final class KeyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Rounded grey backing for the version numbers.
private final class Pill: NSStackView {
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        layer?.cornerRadius = bounds.height / 2
        layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.09).cgColor
    }
}

/// The circle around the icon: hidden, turning, or filling up.
final class UpdateRing: NSView {
    static let size: CGFloat = 144
    private let track = CAShapeLayer(), arc = CAShapeLayer()
    private var color = NSColor.controlAccentColor

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: Self.size, height: Self.size))
        wantsLayer = true
        // Clockwise from the top.
        let path = CGMutablePath()
        path.addArc(center: .zero, radius: Self.size / 2 - 3, startAngle: .pi / 2, endAngle: -1.5 * .pi, clockwise: true)
        for l in [track, arc] {
            l.path = path
            l.position = CGPoint(x: Self.size / 2, y: Self.size / 2)
            l.fillColor = nil
            l.lineWidth = 4.5
            l.lineCap = .round
            l.isHidden = true
            layer?.addSublayer(l)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.progressIndicator)
        setAccessibilityHidden(true)
    }
    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        track.strokeColor = NSColor.labelColor.withAlphaComponent(0.12).cgColor
        arc.strokeColor = color.cgColor
    }

    var progress: Double = 0 {
        didSet {
            arc.removeAnimation(forKey: "spin")
            track.isHidden = false
            arc.isHidden = false
            arc.strokeEnd = progress
            setAccessibilityHidden(false)
            setAccessibilityValue(progress)
        }
    }

    func spin() {
        arc.isHidden = false
        arc.strokeEnd = 0.22
        let turn = CABasicAnimation(keyPath: "transform.rotation.z")
        turn.byValue = -2 * Double.pi
        turn.duration = 1.1
        turn.repeatCount = .infinity
        turn.isRemovedOnCompletion = false
        arc.add(turn, forKey: "spin")
    }

    func finish() {
        color = .systemGreen
        progress = 1
        needsDisplay = true
    }
}
