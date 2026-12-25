import AppKit
import ServiceManagement

/// Button that records a new shortcut when clicked.
final class ShortcutRecorder: NSButton {
    var onRecord: ((Shortcut) -> Bool)?   // return false if it couldn't be used
    var onCancel: (() -> Void)?
    var onStart: (() -> Void)?
    private(set) var recording = false

    override var acceptsFirstResponder: Bool { true }

    func start() {
        recording = true
        title = tr("Press keys…")
        window?.makeFirstResponder(self)
        onStart?()
    }

    func stop(showing s: Shortcut) {
        recording = false
        title = s.display
    }

    override func mouseDown(with event: NSEvent) {
        if recording { return }
        highlight(true)
        super.mouseDown(with: event)
        highlight(false)
        start()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard recording, event.type == .keyDown else { return super.performKeyEquivalent(with: event) }
        handle(event)
        return true
    }

    override func keyDown(with event: NSEvent) {
        guard recording else { return super.keyDown(with: event) }
        handle(event)
    }

    private func handle(_ event: NSEvent) {
        let plain = event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty
        if event.keyCode == 53 && plain { recording = false; onCancel?(); return } // Esc
        guard let s = Shortcut(event: event) else { NSSound.beep(); return }
        if onRecord?(s) == true { recording = false } else { NSSound.beep() }
    }

    override func resignFirstResponder() -> Bool {
        if recording { recording = false; onCancel?() }
        return super.resignFirstResponder()
    }
}

/// The settings, shown on the board in place of the gallery.
final class SettingsPage: BoardPage {
    private let recorder = ShortcutRecorder()
    private let resetBtn = NSButton(title: "", target: nil, action: nil)
    private let errorLabel = SettingsPage.note("")
    private let tapPopup = NSPopUpButton()
    private let tapNote = SettingsPage.note("")
    private let langPopup = NSPopUpButton()
    private let manage = NSSwitch(), hoverPreview = NSSwitch(), login = NSSwitch(), menuBar = NSSwitch(), autoUpdate = NSSwitch()
    private let menuBarNote = SettingsPage.note("")
    private let thumbPicker = NSSegmentedControl()
    private let thumbPicture = ThumbPicture()
    private let thumbNote = SettingsPage.note("")
    private let checkBtn = NSButton(title: "", target: nil, action: nil)
    private let scroll = NSScrollView()
    private var builtLang: String?
    var onManageChanged: (() -> Void)?
    var onQuit: (() -> Void)?
    var onShowWelcome: (() -> Void)?

    init() {
        super.init(frame: .zero)
        recorder.bezelStyle = .rounded
        recorder.widthAnchor.constraint(greaterThanOrEqualToConstant: 86).isActive = true
        recorder.onStart = { [weak self] in
            self?.showError("")
            self?.resetBtn.isEnabled = true
            HotKey.shared.unregister()   // so pressing the current combo doesn't open the panel
        }
        recorder.onCancel = { [weak self] in self?.stopRecording() }
        recorder.onRecord = { [weak self] s in
            guard let self else { return false }
            if HotKey.shared.register(s) {
                self.recorder.stop(showing: s)
                self.showError("")
                Prefs.shortcut = s
                return true
            }
            self.showError(tr("\(s.display) is already in use. Try another."))
            return false
        }
        errorLabel.textColor = .systemRed
        for (control, action) in [(resetBtn, #selector(resetShortcut)), (tapPopup, #selector(tapCaptureChanged)),
                                  (langPopup, #selector(langChanged)), (manage, #selector(manageChanged)),
                                  (hoverPreview, #selector(hoverPreviewChanged)), (login, #selector(loginChanged)),
                                  (menuBar, #selector(menuBarChanged)), (autoUpdate, #selector(autoUpdateChanged)),
                                  (thumbPicker, #selector(thumbStyleChanged))] as [(NSControl, Selector)] {
            control.target = self
            control.action = action
        }
        for b in [resetBtn, checkBtn] { b.bezelStyle = .rounded }
        checkBtn.target = Updater.shared
        checkBtn.action = #selector(Updater.checkForUpdates)
        thumbPicker.segmentCount = ThumbStyle.allCases.count
        thumbPicker.trackingMode = .selectOne

        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.verticalScrollElasticity = .none
        scroll.frame = bounds
        scroll.autoresizingMask = [.width, .height]
        addSubview(scroll)
        NotificationCenter.default.addObserver(self, selector: #selector(prefsChanged),
                                               name: .prefsChanged, object: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func willOpen() {
        showError("")
        prefsChanged()
        scroll.documentView?.scroll(.zero)
    }

    override func didClose() {
        if recorder.recording { stopRecording() }
    }

    @objc private func prefsChanged() {
        if builtLang != Prefs.lang { build(); builtLang = Prefs.lang }
        refresh()
    }

    // MARK: Building

    /// Lays everything out. Only again when the language changes, so switches can finish their animation.
    private func build() {
        resetBtn.title = tr("Default")
        tapPopup.removeAllItems()
        tapPopup.addItems(withTitles: TapCapture.allCases.map(\.title))
        langPopup.removeAllItems()
        langPopup.addItems(withTitles: Lang.available.map(Lang.label))
        for (i, s) in ThumbStyle.allCases.enumerated() { thumbPicker.setLabel(s.title, forSegment: i) }
        checkBtn.title = tr("Check Now")
        tapNote.stringValue = tr("Needs Screen Recording permission in System Settings. You may have to allow it again after \(AppInfo.name) updates.")
        menuBarNote.stringValue = tr("If hidden, open Settings from the gear button in the \(AppInfo.name) window, or press ⌘,")
        let manageNote = Self.note(tr("Screenshots go to ~/Pictures/\(AppInfo.name).\nTurn this off, or quit the app, to restore the Mac's original settings."))
        let version = Self.note(tr("Version \(AppInfo.version)"))

        let langRow = row(tr("Language"), [langPopup])
        let boardGroup = SettingsGroup(tr("Board"), symbol: "square.grid.2x2", sections: [
            [row(tr("Open shortcut"), [recorder, resetBtn]), errorLabel],
            Lang.available.count > 1 ? [langRow] : [],
            [row(tr("Show a larger preview when hovering a shot"), [hoverPreview])],
        ])
        let captureGroup = SettingsGroup(tr("Capture"), symbol: "viewfinder", sections: [
            [row(tr("Four-finger tap"), [tapPopup]), tapNote],
            [row(tr("Keep screenshots in \(AppInfo.name)"), [manage]), manageNote],
        ])
        let systemGroup = SettingsGroup(tr("System"), symbol: "macwindow", sections: [
            [row(tr("Open at login"), [login])],
            [row(tr("Show icon in the menu bar"), [menuBar]), menuBarNote],
            [row(tr("Check for updates automatically"), [autoUpdate]), row(nil, [version, NSView(), checkBtn])],
        ])
        let picker = NSStackView(views: [thumbPicker])
        picker.orientation = .vertical
        let picture = NSStackView(views: [thumbPicture, thumbNote])
        picture.spacing = 14
        let thumbGroup = SettingsGroup(tr("Thumbnail after capture"), symbol: "rectangle.inset.bottomright.filled",
                                       sections: [[picker, picture]], spacing: 12)
        thumbPicker.setAccessibilityLabel(tr("Thumbnail after capture"))

        let welcomeBtn = NSButton(title: tr("Show Welcome Again"), target: self, action: #selector(welcomeClicked))
        let quitBtn = NSButton(title: tr("Quit \(AppInfo.name)"), target: self, action: #selector(quitClicked))
        for b in [welcomeBtn, quitBtn] { b.bezelStyle = .rounded }
        let bottom = NSStackView(views: [welcomeBtn, NSView(), quitBtn])

        func pair(_ a: NSView, _ b: NSView) -> NSStackView {
            let s = NSStackView(views: [a, b])
            s.distribution = .fillEqually
            s.alignment = .top
            s.spacing = 20
            a.heightAnchor.constraint(equalTo: b.heightAnchor).isActive = true
            return s
        }
        let column = NSStackView(views: [pair(boardGroup, captureGroup), pair(systemGroup, thumbGroup), bottom])
        column.orientation = .vertical
        column.spacing = 14
        column.edgeInsets = NSEdgeInsets(top: 14, left: 7, bottom: 12, right: 7)
        let page = FlippedView()
        for v in [column, page] { v.translatesAutoresizingMaskIntoConstraints = false }
        page.addSubview(column)
        scroll.documentView = page
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: page.topAnchor),
            column.bottomAnchor.constraint(equalTo: page.bottomAnchor),
            column.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            column.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            page.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            page.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            page.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
        ])
        for v in column.arrangedSubviews { v.widthAnchor.constraint(equalTo: column.widthAnchor, constant: -14).isActive = true }
    }

    /// Shows the current settings in the controls.
    private func refresh() {
        if !recorder.recording {
            recorder.title = Prefs.shortcut.display
            resetBtn.isEnabled = Prefs.shortcut != .standard
        }
        tapPopup.selectItem(at: TapCapture.allCases.firstIndex(of: Prefs.tapCapture) ?? 0)
        tapPopup.isEnabled = TapTrigger.shared.isAvailable
        tapNote.isHidden = !Prefs.tapCapture.needsPermission
        langPopup.selectItem(at: Lang.available.firstIndex(of: Prefs.lang) ?? 0)
        manage.state = Prefs.manageScreenshots ? .on : .off
        hoverPreview.state = Prefs.showHoverPreview ? .on : .off
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menuBar.state = Prefs.showMenuBarIcon ? .on : .off
        menuBarNote.isHidden = Prefs.showMenuBarIcon
        autoUpdate.state = Updater.shared.automaticallyChecks ? .on : .off
        autoUpdate.isEnabled = Updater.shared.isConfigured
        checkBtn.isEnabled = Updater.shared.isConfigured
        thumbPicker.selectedSegment = ThumbStyle.allCases.firstIndex(of: Prefs.thumbStyle) ?? 0
        thumbPicker.isEnabled = Prefs.manageScreenshots
        thumbPicture.style = Prefs.thumbStyle
        thumbPicture.alphaValue = Prefs.manageScreenshots ? 1 : 0.45
        thumbNote.stringValue = Prefs.thumbStyle.note
    }

    private static func note(_ s: String) -> NSTextField {
        let l = WrappingNote(wrappingLabelWithString: s)
        l.font = .systemFont(ofSize: 11.5)
        l.textColor = .secondaryLabelColor
        l.isSelectable = false
        l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return l
    }

    /// A label on the left with its controls on the right. The label names the first control for VoiceOver.
    private func row(_ label: String?, _ controls: [NSView]) -> NSStackView {
        var views = controls
        if let label {
            let l = NSTextField(labelWithString: label)
            l.font = .systemFont(ofSize: 13)
            l.lineBreakMode = .byTruncatingTail
            l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            controls.first?.setAccessibilityLabel(label)
            views = [l, NSView()] + controls
        }
        let s = NSStackView(views: views)
        s.spacing = 8
        s.heightAnchor.constraint(greaterThanOrEqualToConstant: 32).isActive = true
        return s
    }

    // MARK: Actions

    private func showError(_ s: String) {
        errorLabel.stringValue = s
        errorLabel.isHidden = s.isEmpty
    }

    private func stopRecording() {
        recorder.stop(showing: Prefs.shortcut)
        HotKey.shared.register(Prefs.shortcut)
        resetBtn.isEnabled = Prefs.shortcut != .standard
    }

    @objc private func resetShortcut() {
        recorder.stop(showing: .standard)
        if HotKey.shared.register(.standard) {
            showError("")
            Prefs.shortcut = .standard
        } else {
            showError(tr("⇧⌘Space is already in use."))
            stopRecording()
        }
    }

    @objc private func langChanged() { Prefs.lang = Lang.available[langPopup.indexOfSelectedItem] }

    @objc private func manageChanged() {
        Prefs.manageScreenshots = manage.state == .on
        onManageChanged?()
    }

    @objc private func thumbStyleChanged() {
        Prefs.thumbStyle = ThumbStyle.allCases[thumbPicker.selectedSegment]
        onManageChanged?()   // writes the system `show-thumbnail` setting
    }

    @objc private func tapCaptureChanged() {
        Prefs.tapCapture = TapCapture.allCases[tapPopup.indexOfSelectedItem]
        if Prefs.tapCapture.needsPermission { CGRequestScreenCaptureAccess() }   // asks only if not decided yet
    }

    @objc private func hoverPreviewChanged() { Prefs.showHoverPreview = hoverPreview.state == .on }
    @objc private func menuBarChanged() { Prefs.showMenuBarIcon = menuBar.state == .on }
    @objc private func autoUpdateChanged() { Updater.shared.automaticallyChecks = autoUpdate.state == .on }
    @objc private func quitClicked() { onQuit?() }
    @objc private func welcomeClicked() { onShowWelcome?() }

    @objc private func loginChanged() {
        let svc = SMAppService.mainApp
        do {
            if login.state == .on { try svc.register() } else { try svc.unregister() }
        } catch {
            login.state = svc.status == .enabled ? .on : .off
            NSAlert(error: error).runModal()
        }
    }
}

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// Wraps to whatever width it's given.
private final class WrappingNote: NSTextField {
    override func layout() {
        super.layout()
        if preferredMaxLayoutWidth != bounds.width {
            preferredMaxLayoutWidth = bounds.width
            invalidateIntrinsicContentSize()
        }
    }
}

/// A heading over a rounded box. Each section in the box is set off by a line.
private final class SettingsGroup: NSStackView {
    init(_ title: String, symbol: String, sections: [[NSView]], spacing: CGFloat = 3) {
        super.init(frame: .zero)
        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        icon.symbolConfiguration = .init(pointSize: 13, weight: .semibold)
        icon.contentTintColor = .controlAccentColor
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        let heading = NSStackView(views: [icon, label])
        heading.spacing = 7
        heading.edgeInsets = NSEdgeInsets(top: 0, left: 5, bottom: 0, right: 0)
        heading.setContentHuggingPriority(.required, for: .vertical)

        let rows = NSStackView()
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = spacing
        for (i, section) in sections.filter({ !$0.isEmpty }).enumerated() {
            if i > 0 {
                let line = NSBox()
                line.boxType = .separator
                rows.addArrangedSubview(line)
                rows.setCustomSpacing(5, after: line)
            }
            section.forEach(rows.addArrangedSubview)
            rows.setCustomSpacing(5, after: section.last!)
        }
        for v in rows.arrangedSubviews { v.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true }

        let box = GroupBox()
        rows.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(rows)
        NSLayoutConstraint.activate([
            rows.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 15),
            rows.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -15),
            rows.centerYAnchor.constraint(equalTo: box.centerYAnchor),
            rows.topAnchor.constraint(greaterThanOrEqualTo: box.topAnchor, constant: 10),
        ])
        orientation = .vertical
        alignment = .leading
        self.spacing = 6
        addArrangedSubview(heading)
        addArrangedSubview(box)
        box.widthAnchor.constraint(equalTo: widthAnchor).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
}

private final class GroupBox: NSView {
    private static let fill = NSColor(name: nil) { look in
        let dark = look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let solid = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        return dark ? NSColor(srgbRed: 0x34 / 255, green: 0x35 / 255, blue: 0x39 / 255, alpha: solid ? 1 : 0.78)
                    : NSColor(white: 1, alpha: solid ? 1 : 0.72)
    }
    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 14, yRadius: 14)
        Self.fill.setFill()
        path.fill()
        NSColor.labelColor.withAlphaComponent(0.08).setStroke()
        path.stroke()
    }
}

/// A tiny desktop showing where the thumbnail pops up.
private final class ThumbPicture: NSView {
    var style = ThumbStyle.boardshot { didSet { needsDisplay = true } }
    override var intrinsicContentSize: NSSize { NSSize(width: 112, height: 76) }
    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        for axis in [NSLayoutConstraint.Orientation.horizontal, .vertical] {
            setContentHuggingPriority(.required, for: axis)
            setContentCompressionResistancePriority(.required, for: axis)
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8).addClip()
        func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor { NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: 1) }
        NSGradient(colors: [rgb(77, 140, 181), rgb(141, 180, 199), rgb(242, 178, 148), rgb(63, 105, 136), rgb(30, 68, 96)],
                   atLocations: [0, 0.35, 0.58, 0.64, 1], colorSpace: .sRGB)?.draw(in: bounds, angle: 90)
        guard style != .none else { return }
        // The Mac's has a thicker white edge.
        let edge: CGFloat = style == .macOS ? 2 : 1
        let r = NSRect(x: bounds.maxX - 44, y: bounds.maxY - 31, width: 38, height: 25)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowBlurRadius = 3
        shadow.shadowColor = .black.withAlphaComponent(0.35)
        shadow.set()
        NSColor.white.setFill()
        NSBezierPath(roundedRect: r, xRadius: 3, yRadius: 3).fill()
        NSGraphicsContext.restoreGraphicsState()
        let inner = r.insetBy(dx: edge, dy: edge)
        NSBezierPath(roundedRect: inner, xRadius: 2, yRadius: 2).addClip()
        NSGradient(starting: rgb(0x35, 0xC8, 0xF6), ending: rgb(0x12, 0x69, 0xFE))?.draw(in: inner, angle: 60)
    }
}
