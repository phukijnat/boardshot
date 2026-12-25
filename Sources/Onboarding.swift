import AppKit
import ServiceManagement

/// First-launch window. Asks before changing any macOS setting, lets the user
/// pick the thumbnail, has them take one screenshot, and shows how to open
/// Boardshot again. Four steps in one window; closing it early changes nothing
/// that wasn't agreed to, and it comes back on the next launch.
/// After a big update the same window shows one page of what's new instead.
final class OnboardingController: NSObject, NSWindowDelegate {
    enum Step: Int { case welcome, thumbnail, tryIt, done, whatsNew }

    /// The release `whatsNewStep` describes. Anyone updating from an older one
    /// sees it once. Change both together.
    static let newsVersion = "0.5.0"

    // Hooks into the app. A preview (screenshots of each step for docs) sets none.
    var onKeep: (() -> Void)?           // "Keep screenshots in Boardshot" on, applied
    var onDecline: (() -> Void)?        // leave the screenshot folder where it is
    var onThumbChanged: (() -> Void)?   // Prefs.thumbStyle changed, apply it
    var onShowSettings: (() -> Void)?
    var onOpenBoard: (() -> Void)?      // from What's New
    var onFinish: ((_ openPanel: Bool, _ autoUpdate: Bool) -> Void)?
    var shortcutWorks = true
    var autoUpdateOn = true

    private let preview: Bool
    private var window: NSWindow?
    private var step: Step = .welcome
    private var confirmingDecline = false
    private var declined = false
    private var captured: NSImage?
    private var loginOn: Bool
    private var loginNeedsApproval = false
    /// Screenshots macOS left in the old folder (usually the Desktop), offered
    /// on the last step so the window isn't empty the first time.
    private var importable: [URL] = []
    private var importScanned = false
    private var importOn = true

    private let width: CGFloat = 600
    private let height: CGFloat = 500
    private static let bodyWidth: CGFloat = 524

    init(preview: Bool = false) {
        self.preview = preview
        // Ticked by default the first time; afterwards it shows the real state.
        loginOn = SMAppService.mainApp.status == .enabled || (Self.inApplications && !Prefs.onboardingDone)
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(rebuild),
                                               name: .prefsChanged, object: nil)
    }

    var isVisible: Bool { window?.isVisible == true }

    func show(at step: Step = .welcome) {
        self.step = step
        // A fresh run each time (Settings → Show Welcome Again reuses this window).
        confirmingDecline = false
        declined = false
        captured = nil
        loginNeedsApproval = false
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                             styleMask: [.titled, .closable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.toolbar = NSToolbar()   // empty: moves the close button in from the round corner
            w.toolbarStyle = .unifiedCompact
            w.backgroundColor = .clear
            w.isOpaque = false
            w.isReleasedWhenClosed = false
            w.delegate = self
            window = w
        }
        rebuild()
        window?.center()
        // Comes up by itself after an update, so it leaves the keyboard with the app in use.
        if step == .whatsNew { window?.orderFrontRegardless(); return }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    /// For previews: show a later state without going through the steps.
    func previewState(confirming: Bool = false, declined: Bool = false, captured: NSImage? = nil,
                      needsApproval: Bool = false) {
        confirmingDecline = confirming
        self.declined = declined
        self.captured = captured
        loginNeedsApproval = needsApproval
        rebuild()
    }

    /// A new screenshot reached Boardshot's folder.
    func shotArrived(_ image: NSImage) {
        guard isVisible, step == .tryIt, captured == nil else { return }
        captured = image
        rebuild()
    }

    var windowNumber: Int { window?.windowNumber ?? 0 }

    // MARK: Layout

    @objc private func rebuild() {
        guard let window else { return }
        window.title = step == .whatsNew ? tr("What's New in \(AppInfo.name)") : tr("Welcome to \(AppInfo.name)")

        let root = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        let body: NSView
        let buttons: [NSButton]
        switch step {
        case .welcome where confirmingDecline: (body, buttons) = confirmStep()
        case .welcome: (body, buttons) = welcomeStep()
        case .thumbnail: (body, buttons) = thumbnailStep()
        case .tryIt: (body, buttons) = tryStep()
        case .done: (body, buttons) = doneStep()
        case .whatsNew: (body, buttons) = whatsNewStep()
        }

        let lang = NSSegmentedControl(labels: Lang.available.map(Lang.label), trackingMode: .selectOne,
                                      target: self, action: #selector(langChanged(_:)))
        lang.selectedSegment = Lang.available.firstIndex(of: Prefs.lang) ?? 0
        lang.isHidden = Lang.available.count < 2
        lang.controlSize = .small

        let dots = NSStackView(views: (0..<4).map { i in Dot(on: i == step.rawValue) })
        dots.spacing = 6

        let buttonRow = NSStackView(views: buttons)
        buttonRow.spacing = 10
        let lead = step == .whatsNew
            ? LinkButton(title: tr("See all changes"), target: self, action: #selector(openReleasePage)) : dots
        let footer = NSStackView(views: [lead, NSView(), buttonRow])
        footer.orientation = .horizontal

        // Centred, and scrolls if a step is ever taller than the window.
        let page = FlippedView()
        page.addSubview(body)
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.automaticallyAdjustsContentInsets = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.verticalScrollElasticity = .none
        scroll.documentView = page
        let centred = body.centerYAnchor.constraint(equalTo: page.centerYAnchor, constant: -14)
        centred.priority = .init(200)   // under `snug`, so centring never makes the page taller
        let snug = page.heightAnchor.constraint(equalTo: scroll.contentView.heightAnchor)
        snug.priority = .defaultLow

        for v in [body, page] { v.translatesAutoresizingMaskIntoConstraints = false }
        for v in [scroll, lang, footer] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(v)
        }
        NSLayoutConstraint.activate([
            lang.topAnchor.constraint(equalTo: root.topAnchor, constant: 11),
            lang.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -18),
            scroll.topAnchor.constraint(equalTo: root.topAnchor, constant: 34),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -16),
            page.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            page.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            page.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            page.heightAnchor.constraint(greaterThanOrEqualTo: scroll.contentView.heightAnchor),
            snug,
            centred,
            body.centerXAnchor.constraint(equalTo: page.centerXAnchor),
            body.widthAnchor.constraint(equalToConstant: Self.bodyWidth),
            body.topAnchor.constraint(greaterThanOrEqualTo: page.topAnchor, constant: 6),
            body.bottomAnchor.constraint(lessThanOrEqualTo: page.bottomAnchor),
            footer.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 26),
            footer.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -22),
            footer.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -22),
        ])
        window.contentView = boardSurface(holding: root, radius: 26)
        window.setContentSize(NSSize(width: width, height: height))
        root.layoutSubtreeIfNeeded()
        page.scroll(.zero)
        // Return presses the primary button of this step ("Skip" is not one).
        let skipping = step == .tryIt && captured == nil
        window.defaultButtonCell = skipping ? nil : buttons.last?.cell as? NSButtonCell
    }

    private func welcomeStep() -> (NSView, [NSButton]) {
        let icon = NSImageView(image: NSApp.applicationIconImage ?? NSImage())
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.widthAnchor.constraint(equalToConstant: 108).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 108).isActive = true

        let question = NSStackView(views: [
            symbol("folder", size: 15, color: .controlAccentColor),
            heading(tr("Let \(AppInfo.name) keep your screenshots?"), size: 15),
        ])
        question.spacing = 10
        let box = Box(views: [
            question,
            text(tr("\(AppInfo.name) can only show screenshots in its own folder (~/Pictures/\(AppInfo.name)), so it saves your Mac's screenshots there, and turns off the Mac's thumbnail so they land at once. Turn it off in Settings, or quit the app, and your old settings return."),
                 width: Self.bodyWidth - 40),
        ])
        box.widthAnchor.constraint(equalToConstant: Self.bodyWidth).isActive = true
        let body = column([
            icon,
            title(tr("Welcome to \(AppInfo.name)")),
            intro(tr("All your recent screenshots, one shortcut away. Drag one or several into any app.")),
            box,
        ], spacing: 12, gap: (after: 2, size: 26))

        let later = button(tr("Keep My Current Folder"), #selector(askDecline))
        let keep = button(tr("Keep Screenshots in \(AppInfo.name)"), #selector(keep))
        return (body, [later, keep])
    }

    private func confirmStep() -> (NSView, [NSButton]) {
        let icon = symbol("exclamationmark.triangle.fill", size: 40, color: .systemOrange)
        let body = column([
            icon,
            title(tr("Keep your current folder?")),
            intro(tr("Then \(AppInfo.name) can't see new screenshots, and its window stays empty until you turn this on in Settings.")),
        ], spacing: 14)
        let stay = button(tr("Keep Current Folder"), #selector(decline))
        let keep = button(tr("Keep Screenshots in \(AppInfo.name)"), #selector(keep))
        return (body, [stay, keep])
    }

    private func thumbnailStep() -> (NSView, [NSButton]) {
        let current = Prefs.thumbStyle
        let ours = Card(style: .boardshot, symbol: "rectangle.inset.bottomright.filled",
                        badge: tr("Recommended"), selected: current == .boardshot) { [weak self] in
            self?.pick(.boardshot)
        }
        let mac = Card(style: .macOS, symbol: "pencil.tip.crop.circle",
                       badge: nil, selected: current == .macOS) { [weak self] in self?.pick(.macOS) }
        let cards = NSStackView(views: [ours, mac])
        cards.spacing = 14
        cards.distribution = .fillEqually
        cards.alignment = .top
        cards.widthAnchor.constraint(equalToConstant: Self.bodyWidth).isActive = true

        let noneTitle = current == .none
            ? tr("✓ No thumbnail")
            : tr("No thumbnail at all")
        let none = LinkButton(title: noneTitle, target: self, action: #selector(pickNone))

        let body = column([
            title(tr("Choose the thumbnail after a capture")),
            intro(tr("The small preview that pops up in the corner after ⇧⌘4.")),
            cards,
            none,
            note(tr("You can change this later in Settings.")),
        ], spacing: 12, gap: (after: 1, size: 18))
        let back = button(tr("Back"), #selector(goBack))
        let next = button(tr("Next"), #selector(goNext))
        return (body, [back, next])
    }

    private func tryStep() -> (NSView, [NSButton]) {
        let keys = NSStackView(views: ["⇧", "⌘", "4"].map { KeyCap($0, size: 30) })
        keys.spacing = 8
        keys.setHuggingPriority(.required, for: .horizontal)

        var items: [NSView] = [
            title(tr("Try taking a screenshot")),
            keys,
            intro(tr("Press them together, then drag over any part of the screen.")),
        ]
        if let captured {
            let img = NSImageView(image: captured)
            img.imageScaling = .scaleProportionallyDown
            img.wantsLayer = true
            img.layer?.cornerRadius = 8
            img.layer?.masksToBounds = true
            img.widthAnchor.constraint(lessThanOrEqualToConstant: 260).isActive = true
            img.heightAnchor.constraint(equalToConstant: 130).isActive = true
            let ok = NSStackView(views: [
                symbol("checkmark.circle.fill", size: 18, color: .systemGreen),
                heading(tr("Got it! This one is in \(AppInfo.name) now."), size: 15),
            ])
            ok.spacing = 6
            items += [img, ok]
        } else {
            let spin = NSProgressIndicator()
            spin.style = .spinning
            spin.controlSize = .small
            spin.startAnimation(nil)
            let wait = NSStackView(views: [spin, text(tr("Waiting for a screenshot…"), width: 300)])
            wait.spacing = 8
            items.append(wait)
            if Prefs.thumbStyle == .macOS {
                items.append(note(tr("With the Mac's thumbnail, it arrives about 5 seconds later. Swipe the thumbnail away to save it now.")))
            }
        }
        let body = column(items, spacing: 14, gap: (after: 0, size: 18))
        let back = button(tr("Back"), #selector(goBack))
        let next = captured == nil
            ? button(tr("Skip"), #selector(goNext))
            : button(tr("Next"), #selector(goNext))
        return (body, [back, next])
    }

    private func doneStep() -> (NSView, [NSButton]) {
        var rows: [NSView] = []

        let keyCap = KeyCap(Prefs.shortcut.display, size: 20)
        if shortcutWorks {
            // Declined: the window is empty, so there is nothing to drag yet.
            let line = declined ? tr("Opens the \(AppInfo.name) window any time. Try it now.")
                                : tr("Opens \(AppInfo.name) any time. Try it now: drag a screenshot into any app.")
            rows.append(row(keyCap, text(line, width: 330)))
        } else {
            let warn = NSStackView(views: [
                symbol("exclamationmark.triangle.fill", size: 14, color: .systemOrange),
                text(tr("Another app uses this shortcut, so it can't open \(AppInfo.name)."), width: 300),
            ])
            warn.spacing = 6
            let change = NSButton(title: tr("Change Shortcut…"), target: self, action: #selector(showSettings))
            change.bezelStyle = .rounded
            change.controlSize = .small
            let col = NSStackView(views: [warn, change])
            col.orientation = .vertical
            col.alignment = .leading
            col.spacing = 6
            rows.append(row(keyCap, col))
        }

        let icon = NSImageView(image: MenuBarIcon.make())
        icon.contentTintColor = .labelColor
        let iconCap = KeyCap(nil, size: 20)
        iconCap.addCentered(icon)
        rows.append(row(iconCap, text(tr("Or click this icon in the menu bar at the top right of the screen."), width: 330)))

        if declined {
            let warn = row(symbol("exclamationmark.triangle.fill", size: 18, color: .systemOrange),
                           text(tr("\(AppInfo.name) isn't keeping screenshots yet. Turn it on in Settings or from the \(AppInfo.name) window."),
                                width: 330))
            rows.append(warn)
        }

        let login = NSButton(checkboxWithTitle: tr("Open \(AppInfo.name) automatically at login"),
                             target: self, action: #selector(loginChanged(_:)))
        login.state = loginOn ? .on : .off
        var loginItems: [NSView] = [login]
        if !Self.inApplications {
            login.isEnabled = false
            login.state = .off
            loginItems.append(note(tr("Move the app to the Applications folder first to open it at login."), center: false))
        } else if loginNeedsApproval {
            loginItems.append(note(tr("macOS needs your OK first: turn on \(AppInfo.name) in System Settings → General → Login Items."), center: false))
            let open = NSButton(title: tr("Open System Settings"), target: self, action: #selector(openLoginItems))
            open.bezelStyle = .rounded
            open.controlSize = .small
            loginItems.append(open)
        }
        let updates = NSButton(checkboxWithTitle: tr("Check for updates automatically"),
                               target: self, action: #selector(updatesChanged(_:)))
        updates.state = autoUpdateOn ? .on : .off
        loginItems.append(updates)
        if !declined, !importable.isEmpty {
            let names = ScreencaptureSettings.userFolders(excluding: AppDelegate.folder)
                .map { FileManager.default.displayName(atPath: $0.path) }.joined(separator: tr(" and "))
            let imp = NSButton(checkboxWithTitle: tr("Import the \(importable.count) screenshots already in \(names)"),
                               target: self, action: #selector(importChanged(_:)))
            imp.state = importOn ? .on : .off
            loginItems.insert(imp, at: 0)
        }
        scanForImportsOnce()
        let loginCol = NSStackView(views: loginItems)
        loginCol.orientation = .vertical
        loginCol.alignment = .leading
        loginCol.spacing = 6

        let list = NSStackView(views: rows + [row(NSView(), loginCol)])
        list.orientation = .vertical
        list.alignment = .leading
        list.spacing = 16
        list.setCustomSpacing(24, after: rows.last!)

        let body = column([
            symbol("checkmark.seal.fill", size: 40, color: .controlAccentColor),
            title(tr("You're all set")),
            list,
        ], spacing: 14, gap: (after: 1, size: 22))
        let back = button(tr("Back"), #selector(goBack))
        let start = button(tr("Start Using \(AppInfo.name)"), #selector(finish))
        return (body, [back, start])
    }

    private func whatsNewStep() -> (NSView, [NSButton]) {
        let icon = NSImageView(image: NSApp.applicationIconImage ?? NSImage())
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.widthAnchor.constraint(equalToConstant: 72).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 72).isActive = true

        let turnOn = NSButton(title: tr("Turn On…"), target: self, action: #selector(turnOnTap))
        turnOn.bezelStyle = .rounded
        let box = Box(views: [
            news("sparkles", tr("A new look"), tr("Larger pictures, and Settings inside the window.")),
            news("hand.tap", tr("Four-finger tap"), tr("Take a screenshot from the trackpad."), turnOn),
            news("photo", tr("Click the corner thumbnail"), tr("It opens in Preview. Right-click it for Markup.")),
            news("square.grid.2x2", tr("New buttons"), tr("Copy, resize, sort, or delete only what you selected.")),
        ], spacing: 14)
        box.widthAnchor.constraint(equalToConstant: Self.bodyWidth).isActive = true
        let body = column([
            icon,
            title(tr("What's New in \(AppInfo.name)")),
            text(tr("Updated to version \(AppInfo.version). \(AppInfo.name) is running in the menu bar."),
                 width: Self.bodyWidth, center: true),
            box,
        ], spacing: 8, gap: (after: 2, size: 18))
        return (body, [button(tr("Open \(AppInfo.name)"), #selector(openBoard))])
    }

    private func news(_ name: String, _ head: String, _ detail: String, _ action: NSButton? = nil) -> NSView {
        let icon = symbol(name, size: 20, color: .controlAccentColor)
        icon.widthAnchor.constraint(equalToConstant: 30).isActive = true
        let words = NSStackView(views: [heading(head, size: 14), text(detail, width: action == nil ? 430 : 330)])
        words.orientation = .vertical
        words.alignment = .leading
        words.spacing = 1
        let row = NSStackView(views: [icon, words])
        row.spacing = 12
        if let action {
            row.addView(action, in: .trailing)
            row.widthAnchor.constraint(equalToConstant: Self.bodyWidth - 40).isActive = true
        }
        return row
    }

    // MARK: Actions

    @objc private func openReleasePage() { NSWorkspace.shared.open(AppInfo.releasePage) }

    @objc private func turnOnTap() {
        window?.close()
        onShowSettings?()
    }

    @objc private func openBoard() {
        window?.close()
        onOpenBoard?()
    }

    @objc private func langChanged(_ sender: NSSegmentedControl) {
        let l = Lang.available[sender.selectedSegment]
        if preview { Prefs.langOverride = l; rebuild() } else { Prefs.lang = l }   // posts prefsChanged
    }

    @objc private func askDecline() { confirmingDecline = true; rebuild() }

    @objc private func keep() {
        declined = false
        confirmingDecline = false
        onKeep?()
        step = .thumbnail
        rebuild()
    }

    @objc private func decline() {
        declined = true
        confirmingDecline = false
        onDecline?()
        step = .done
        rebuild()
    }

    private func pick(_ s: ThumbStyle) {
        if preview { return }
        Prefs.thumbStyle = s   // posts prefsChanged, which rebuilds
        onThumbChanged?()
    }

    @objc private func pickNone() { pick(.none) }

    @objc private func goBack() {
        switch step {
        case .welcome: break
        case .thumbnail: step = .welcome
        case .tryIt: step = .thumbnail
        case .done: step = declined ? .welcome : .tryIt
        case .whatsNew: break
        }
        rebuild()
    }

    @objc private func goNext() {
        if let next = Step(rawValue: step.rawValue + 1) { step = next }
        rebuild()
    }

    @objc private func showSettings() { onShowSettings?() }

    @objc private func loginChanged(_ sender: NSButton) {
        loginOn = sender.state == .on
        loginNeedsApproval = false
    }

    @objc private func updatesChanged(_ sender: NSButton) { autoUpdateOn = sender.state == .on }
    @objc private func importChanged(_ sender: NSButton) { importOn = sender.state == .on }

    /// Looks once, when the last step first shows, then shows the checkbox if
    /// anything turned up. Not for a preview or when the user said no.
    private func scanForImportsOnce() {
        guard !preview, !declined, !importScanned else { return }
        importScanned = true
        let folders = ScreencaptureSettings.userFolders(excluding: AppDelegate.folder)
        Task { @MainActor [weak self] in
            let found = await Sweep.find(in: folders)
            guard let self else { return }
            // Reading the Desktop may ask for permission first. macOS then
            // gives focus back to the app before Boardshot, leaving this
            // window behind it, so bring it forward again.
            if self.isVisible {
                NSApp.activate(ignoringOtherApps: true)
                self.window?.makeKeyAndOrderFront(nil)
            }
            guard !found.isEmpty else { return }
            self.importable = found
            if self.step == .done { self.rebuild() }
        }
    }

    @objc private func openLoginItems() { SMAppService.openSystemSettingsLoginItems() }

    @objc private func finish() {
        if !preview, Self.inApplications {
            let svc = SMAppService.mainApp
            if loginOn, svc.status != .enabled {
                try? svc.register()
                // First press: say what macOS still needs. A second press goes on.
                if svc.status == .requiresApproval, !loginNeedsApproval {
                    loginNeedsApproval = true
                    rebuild()
                    return
                }
            } else if !loginOn, svc.status == .enabled || svc.status == .requiresApproval {
                try? svc.unregister()
            }
        }
        if !preview, !declined, importOn, !importable.isEmpty {
            _ = Sweep.move(importable.filter { FileManager.default.fileExists(atPath: $0.path) },
                           to: AppDelegate.folder)
        }
        if !preview { Prefs.onboardingDone = true }
        window?.close()
        onFinish?(!declined, autoUpdateOn)
    }

    // MARK: Helpers

    private static var inApplications: Bool {
        let path = Bundle.main.bundlePath
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return path.hasPrefix("/Applications/") || path.hasPrefix(home + "/Applications/")
    }

    /// Centered column; `gap` adds extra room after the view at `after`.
    private func column(_ views: [NSView], spacing: CGFloat, gap: (after: Int, size: CGFloat)? = nil) -> NSStackView {
        let s = NSStackView(views: views)
        s.orientation = .vertical
        s.alignment = .centerX
        s.spacing = spacing
        if let gap, views.indices.contains(gap.after) { s.setCustomSpacing(gap.size, after: views[gap.after]) }
        return s
    }

    private func row(_ lead: NSView, _ trail: NSView) -> NSStackView {
        // Fixed-width slot so the texts line up; the key keeps its own width, right-aligned.
        let lw = NSView()
        lead.translatesAutoresizingMaskIntoConstraints = false
        lw.addSubview(lead)
        NSLayoutConstraint.activate([
            lw.widthAnchor.constraint(equalToConstant: 140),
            lead.trailingAnchor.constraint(equalTo: lw.trailingAnchor),
            lead.topAnchor.constraint(equalTo: lw.topAnchor),
            lead.bottomAnchor.constraint(equalTo: lw.bottomAnchor),
            lead.leadingAnchor.constraint(greaterThanOrEqualTo: lw.leadingAnchor),
        ])
        let r = NSStackView(views: [lw, trail])
        r.spacing = 14
        r.alignment = .centerY
        return r
    }

    private func heading(_ s: String, size: CGFloat) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: s)
        l.font = .systemFont(ofSize: size, weight: size >= 20 ? .bold : .semibold)
        l.alignment = .center
        l.isSelectable = false
        return l
    }

    private func title(_ s: String) -> NSTextField { heading(s, size: 27) }

    /// The line under a step's title.
    private func intro(_ s: String) -> NSTextField {
        let l = text(s, width: 420, center: true)
        l.font = .systemFont(ofSize: 15)
        return l
    }

    private func text(_ s: String, width: CGFloat, center: Bool = false) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: s)
        l.font = .systemFont(ofSize: 13.5)
        l.textColor = bodyColor
        l.alignment = center ? .center : .natural
        l.preferredMaxLayoutWidth = width
        l.isSelectable = false
        return l
    }

    private func note(_ s: String, center: Bool = true) -> NSTextField {
        let l = text(s, width: center ? width - 140 : 330, center: center)
        l.font = .systemFont(ofSize: 11.5)
        return l
    }

    private func symbol(_ name: String, size: CGFloat, color: NSColor) -> NSImageView {
        let cfg = NSImage.SymbolConfiguration(pointSize: size, weight: .regular)
        let v = NSImageView(image: NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg) ?? NSImage())
        v.contentTintColor = color
        return v
    }

    private func button(_ title: String, _ action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.bezelStyle = .rounded
        b.controlSize = .large
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            b.controlSize = .extraLarge
            b.borderShape = .capsule
        }
        #endif
        b.font = .systemFont(ofSize: 13, weight: .medium)
        return b
    }

    func windowWillClose(_ notification: Notification) {
        Prefs.langOverride = nil
    }
}

// MARK: - Small views

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// Fill for the boxes on the glass, the same as the groups in Settings.
private let boxFill = NSColor(name: nil) { look in
    let dark = look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    let solid = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    return dark ? NSColor(srgbRed: 0x34 / 255, green: 0x35 / 255, blue: 0x39 / 255, alpha: solid ? 1 : 0.78)
                : NSColor(white: 1, alpha: solid ? 1 : 0.72)
}

/// Text button that reads as a link: underlined, pointing-hand cursor.
private final class LinkButton: NSButton {
    convenience init(title: String, target: AnyObject, action: Selector) {
        self.init(frame: .zero)
        self.target = target
        self.action = action
        isBordered = false
        setButtonType(.momentaryChange)
        attributedTitle = NSAttributedString(string: title, attributes: [
            .foregroundColor: NSColor.labelColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .font: NSFont.systemFont(ofSize: 12),
        ])
        setAccessibilityRole(.link)
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
}

/// Step indicator dot.
private final class Dot: NSView {
    private let on: Bool
    init(on: Bool) {
        self.on = on
        super.init(frame: .zero)
        wantsLayer = true
        widthAnchor.constraint(equalToConstant: 7).isActive = true
        heightAnchor.constraint(equalToConstant: 7).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        layer?.cornerRadius = 3.5
        layer?.backgroundColor = (on ? NSColor.controlAccentColor : NSColor.labelColor.withAlphaComponent(0.25)).cgColor
    }
}

/// Rounded panel behind a group of views.
private final class Box: NSView {
    init(views: [NSView], spacing: CGFloat = 8) {
        super.init(frame: .zero)
        wantsLayer = true
        let s = NSStackView(views: views)
        s.orientation = .vertical
        s.alignment = .leading
        s.spacing = spacing
        s.translatesAutoresizingMaskIntoConstraints = false
        addSubview(s)
        NSLayoutConstraint.activate([
            s.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            s.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -18),
            s.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            s.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        layer?.cornerRadius = 16
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = boxFill.cgColor
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.cgColor
    }
}

/// A key drawn like a keyboard key.
private final class KeyCap: NSView {
    init(_ label: String?, size: CGFloat) {
        super.init(frame: .zero)
        wantsLayer = true
        heightAnchor.constraint(equalToConstant: size * 1.9).isActive = true
        widthAnchor.constraint(greaterThanOrEqualToConstant: size * 1.9).isActive = true
        // As narrow as its label allows; never stretched by the row around it.
        setContentHuggingPriority(.required, for: .horizontal)
        let tight = widthAnchor.constraint(equalToConstant: size * 1.9)
        tight.priority = .defaultLow
        tight.isActive = true
        if let label {
            let l = NSTextField(labelWithString: label)
            l.font = .systemFont(ofSize: size, weight: .medium)
            l.alignment = .center
            addCentered(l, padding: size * 0.6)
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    func addCentered(_ v: NSView, padding: CGFloat = 0) {
        v.translatesAutoresizingMaskIntoConstraints = false
        addSubview(v)
        NSLayoutConstraint.activate([
            v.centerXAnchor.constraint(equalTo: centerXAnchor),
            v.centerYAnchor.constraint(equalTo: centerYAnchor),
            v.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: padding),
            v.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -padding),
        ])
    }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        layer?.cornerRadius = 8
        layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.shadowOpacity = 0.12
        layer?.shadowRadius = 1
        layer?.shadowOffset = CGSize(width: 0, height: -1)
    }
}

/// A clickable choice: icon, title, optional badge, one line for and one against.
private final class Card: NSView {
    private let selected: Bool
    private let onClick: () -> Void

    init(style: ThumbStyle, symbol: String, badge: String?, selected: Bool, onClick: @escaping () -> Void) {
        self.selected = selected
        self.onClick = onClick
        super.init(frame: .zero)
        wantsLayer = true

        let cfg = NSImage.SymbolConfiguration(pointSize: 30, weight: .regular)
        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg) ?? NSImage())
        icon.contentTintColor = selected ? .controlAccentColor : .secondaryLabelColor

        let title = NSTextField(labelWithString: style.title)
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        var head: [NSView] = [title]
        if let badge {
            let b = NSTextField(labelWithString: " \(badge) ")
            b.font = .systemFont(ofSize: 10, weight: .semibold)
            b.textColor = .white
            b.wantsLayer = true
            b.drawsBackground = true
            b.backgroundColor = .controlAccentColor
            b.layer?.cornerRadius = 4
            b.layer?.masksToBounds = true
            head.append(b)
        }
        let headRow = NSStackView(views: head)
        headRow.spacing = 6

        func line(_ mark: String, _ s: String, _ color: NSColor) -> NSView {
            let m = NSTextField(labelWithString: mark)
            m.font = .systemFont(ofSize: 12, weight: .bold)
            m.textColor = color
            let t = NSTextField(wrappingLabelWithString: s)
            t.font = .systemFont(ofSize: 12)
            t.textColor = bodyColor
            t.isSelectable = false
            t.preferredMaxLayoutWidth = 200
            let r = NSStackView(views: [m, t])
            r.alignment = .firstBaseline
            r.spacing = 6
            return r
        }

        var lines = [icon, headRow, line("✓", style.pro, .systemGreen)]
        if let con = style.con { lines.append(line("–", con, .secondaryLabelColor)) }
        let s = NSStackView(views: lines)
        s.orientation = .vertical
        s.alignment = .leading
        s.spacing = 8
        s.setCustomSpacing(12, after: headRow)
        s.translatesAutoresizingMaskIntoConstraints = false
        addSubview(s)
        NSLayoutConstraint.activate([
            s.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            s.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -16),
            s.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            s.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 170),
        ])
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel(style.title)
        setAccessibilityValue(selected)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func mouseDown(with event: NSEvent) { onClick() }
    override func accessibilityPerformPress() -> Bool { onClick(); return true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        layer?.cornerRadius = 16
        layer?.cornerCurve = .continuous
        layer?.borderWidth = selected ? 2 : 1
        layer?.borderColor = (selected ? NSColor.controlAccentColor : NSColor.separatorColor).cgColor
        layer?.backgroundColor = boxFill.cgColor
    }
}

// MARK: - Preview

/// Opens the first-launch window in one state, for screenshots in docs and
/// reviews: `BOARDSHOT_ONBOARDING_PREVIEW=<state>`, where state is welcome,
/// confirm, thumbnail, try, try-done, done, done-declined or done-approval.
/// Optional: `BOARDSHOT_PREVIEW_LANG=<code>`, `BOARDSHOT_PREVIEW_DARK=1`.
/// Prints `window <number>` for `screencapture -l`. Changes no setting.
enum OnboardingPreview {
    private static var controller: OnboardingController?

    static func show(_ state: String) {
        let env = ProcessInfo.processInfo.environment
        if let raw = env["BOARDSHOT_PREVIEW_LANG"], Lang.available.contains(raw) { Prefs.langOverride = raw }
        if env["BOARDSHOT_PREVIEW_DARK"] == "1" { NSApp.appearance = NSAppearance(named: .darkAqua) }
        let c = OnboardingController(preview: true)
        controller = c
        let step: OnboardingController.Step
        switch state {
        case "thumbnail": step = .thumbnail
        case "try", "try-done": step = .tryIt
        case "done", "done-declined", "done-approval": step = .done
        case "whats-new": step = .whatsNew
        default: step = .welcome
        }
        c.show(at: step)
        c.previewState(confirming: state == "confirm",
                       declined: state == "done-declined",
                       captured: state == "try-done" ? NSApp.applicationIconImage : nil,
                       needsApproval: state == "done-approval")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            FileHandle.standardOutput.write("window \(c.windowNumber)\n".data(using: .utf8)!)
        }
    }
}
