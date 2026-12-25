import AppKit
import AVFoundation
import UniformTypeIdentifiers

// MARK: - Window

/// Borderless floating panel that can take keyboard focus.
final class ClipPanel: NSPanel {
    var onCancel: (() -> Void)?
    var onShowSettings: (() -> Void)?
    var onQuit: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { onCancel?() }

    // No main menu in a menu-bar app, so handle ⌘, and ⌘Q here. The views go
    // first: the shortcut recorder may be waiting for these very keys.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if super.performKeyEquivalent(with: event) { return true }
        guard event.type == .keyDown,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else { return false }
        switch event.keyCode {
        case 43: onShowSettings?(); return true // ,
        case 12: onQuit?(); return true         // Q
        default: return false
        }
    }
}

/// Header bar that moves the window when dragged.
final class DragHeader: NSStackView {
    override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
}

// MARK: - Grid item

final class ThumbView: NSView {
    static let radius: CGFloat = 11
    let imageView = NSImageView()
    var onHover: ((Bool) -> Void)?
    var onMouseDown: (() -> Void)?
    var isSelected = false { didSet { updateLook() } }
    private var isHovered = false { didSet { updateLook() } }
    /// Clips the picture. The selection ring sits outside it, so selecting moves nothing.
    private let card = NSView()
    private let ring = CAShapeLayer()
    private let check = NSImageView()
    private var tracking: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.shadowColor = NSColor.black.cgColor
        card.wantsLayer = true
        card.layer?.cornerRadius = Self.radius
        card.layer?.cornerCurve = .continuous
        card.layer?.masksToBounds = true
        card.layer?.borderWidth = 0.75
        imageView.imageScaling = .scaleProportionallyUpOrDown
        ring.fillColor = nil
        ring.lineWidth = 2.5
        layer?.addSublayer(ring)
        check.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)
        check.symbolConfiguration = .init(pointSize: 19, weight: .semibold)
            .applying(.init(paletteColors: [.white, .controlAccentColor]))
        // Autoresizing, so a picture's own size can't resize the cell.
        card.frame = bounds
        card.autoresizingMask = [.width, .height]
        imageView.frame = card.bounds
        imageView.autoresizingMask = [.width, .height]
        addSubview(card)
        card.addSubview(imageView)
        check.translatesAutoresizingMaskIntoConstraints = false
        addSubview(check)
        NSLayoutConstraint.activate([
            check.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            check.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
        ])
        updateLook()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        ring.path = CGPath(roundedRect: bounds.insetBy(dx: -3, dy: -3), cornerWidth: Self.radius + 3,
                           cornerHeight: Self.radius + 3, transform: nil)
        layer?.shadowPath = CGPath(roundedRect: bounds, cornerWidth: Self.radius, cornerHeight: Self.radius, transform: nil)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let t = NSTrackingArea(rect: bounds,
                               options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }
    override func mouseEntered(with event: NSEvent) { isHovered = true; onHover?(true) }
    override func mouseExited(with event: NSEvent) { isHovered = false; onHover?(false) }
    override func mouseDown(with event: NSEvent) {
        onMouseDown?()
        super.mouseDown(with: event) // let the collection view handle select / drag
    }

    func reset() {
        imageView.image = nil
        onHover = nil
        onMouseDown = nil
        isHovered = false
    }

    override func viewDidChangeEffectiveAppearance() { updateLook() }

    private func updateLook() {
        check.isHidden = !isSelected
        effectiveAppearance.performAsCurrentDrawingAppearance {
            card.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.06).cgColor
            card.layer?.borderColor = NSColor.labelColor.withAlphaComponent(isHovered ? 0.22 : 0.1).cgColor
            ring.strokeColor = isSelected ? NSColor.controlAccentColor.cgColor : nil
        }
        layer?.shadowOpacity = isHovered ? 0.19 : 0.09
        layer?.shadowRadius = isHovered ? 5 : 2
        layer?.shadowOffset = CGSize(width: 0, height: isHovered ? -3 : -1)
        // Grow a little around the middle (a view's layer is anchored at its corner).
        let grow = isHovered && !isSelected && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let k: CGFloat = grow ? 1.016 : 1
        let anchor = card.layer?.anchorPoint ?? .zero
        let dx = (0.5 - anchor.x) * bounds.width * (1 - k), dy = (0.5 - anchor.y) * bounds.height * (1 - k)
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.12)
        card.layer?.transform = CATransform3DConcat(CATransform3DMakeScale(k, k, 1), CATransform3DMakeTranslation(dx, dy, 0))
        CATransaction.commit()
    }
}

final class ThumbItem: NSCollectionViewItem {
    static let id = NSUserInterfaceItemIdentifier("ThumbItem")
    var thumb: ThumbView { view as! ThumbView }
    var url: URL?

    override func loadView() { view = ThumbView(frame: .zero) }
    override var isSelected: Bool { didSet { updateHighlight() } }
    // During box selection, AppKit sets highlightState live and only commits
    // isSelected on mouse up, so show the border from highlightState too.
    override var highlightState: NSCollectionViewItem.HighlightState { didSet { updateHighlight() } }

    private func updateHighlight() {
        switch highlightState {
        case .forSelection: thumb.isSelected = true
        case .forDeselection: thumb.isSelected = false
        default: thumb.isSelected = isSelected
        }
    }
    override func prepareForReuse() {
        super.prepareForReuse()
        thumb.reset()
        url = nil
    }
}

/// Fits a set number of columns to the board's width.
final class GalleryLayout: NSCollectionViewFlowLayout {
    static let gap: CGFloat = 14
    var columns = Prefs.boardColumns { didSet { invalidateLayout() } }

    override init() {
        super.init()
        minimumInteritemSpacing = Self.gap
        minimumLineSpacing = Self.gap
        sectionInset = NSEdgeInsets(top: 6, left: 20, bottom: 20, right: 20)
    }
    required init?(coder: NSCoder) { fatalError() }

    func fit(width: CGFloat) {
        let free = width - sectionInset.left - sectionInset.right - CGFloat(columns - 1) * Self.gap
        let w = max(60, (free / CGFloat(columns)).rounded(.down))
        let size = NSSize(width: w, height: (w / 1.58).rounded())
        if size != itemSize { itemSize = size }
    }

    override func prepare() {
        if let width = collectionView?.enclosingScrollView?.contentSize.width, width > 0 { fit(width: width) }
        super.prepare()
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: NSRect) -> Bool {
        newBounds.width != collectionView?.bounds.width || super.shouldInvalidateLayout(forBoundsChange: newBounds)
    }
}

/// Collection view with keyboard shortcuts.
final class GridView: NSCollectionView {
    var onDelete: (() -> Void)?
    var onOpen: (() -> Void)?
    var onCopy: (() -> Void)?
    /// The selection changed from code, a click, a key or a drag box.
    var onSelect: (() -> Void)?

    // AppKit reports clicks to the delegate, but not these.
    override var selectionIndexPaths: Set<IndexPath> { didSet { onSelect?() } }
    override func selectAll(_ sender: Any?) { super.selectAll(sender); onSelect?() }
    override func deselectAll(_ sender: Any?) { super.deselectAll(sender); onSelect?() }

    // No main menu in a menu-bar app, so handle ⌘A / ⌘C here (not while settings cover the grid).
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard !isHiddenOrHasHiddenAncestor, event.type == .keyDown,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else {
            return super.performKeyEquivalent(with: event)
        }
        switch event.keyCode {
        case 0: selectAll(nil); return true     // A
        case 8: onCopy?(); return true          // C
        default: return super.performKeyEquivalent(with: event)
        }
    }

    /// Item a plain or ⌘-click last landed on; ⇧-click selects from here.
    private var anchor: IndexPath?

    override func mouseDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let hit = indexPathForItem(at: convert(event.locationInWindow, from: nil))
        // NSCollectionView treats ⇧-click like ⌘-click (toggle one item),
        // so select the whole run from the anchor to the clicked item instead.
        if flags.contains(.shift), !flags.contains(.command), let hit {
            let count = numberOfSections > 0 ? numberOfItems(inSection: 0) : 0
            let from = anchor.flatMap { $0.item < count ? $0.item : nil }
                ?? selectionIndexPaths.min()?.item ?? hit.item
            let range = min(from, hit.item)...max(from, hit.item)
            selectionIndexPaths = Set(range.map { IndexPath(item: $0, section: 0) })
            window?.makeFirstResponder(self)
            return
        }
        super.mouseDown(with: event)
        if let hit { anchor = hit }
        if event.clickCount == 2 { onOpen?() }
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 51, 117: onDelete?()            // delete / forward delete
        case 36, 76: onOpen?()               // return / enter
        default:
            if event.modifierFlags.contains(.command),
               event.charactersIgnoringModifiers == "c" { onCopy?(); return }
            super.keyDown(with: event)
        }
    }
}

// MARK: - Controller

final class PanelController: NSObject, NSCollectionViewDataSource, NSCollectionViewDelegate {
    private let store: ShotStore
    private let panel: ClipPanel
    private let grid = GridView()
    private let countLabel = NSTextField(labelWithString: "")
    private let emptyLabel = NSTextField(labelWithString: "")
    private let enableBtn = NSButton(title: "", target: nil, action: nil)
    private var emptyBox: NSStackView!
    private let hintLabel = NSTextField(labelWithString: "")
    private var copyBtn: NSButton!
    private var deselectBtn: NSButton!
    private let selectionDivider = ToolDivider()
    private var sortBtn: NSButton!
    private var smallerBtn: NSButton!
    private var largerBtn: NSButton!
    private var folderBtn: NSButton!
    private var settingsBtn: NSButton!
    private var clearBtn: NSButton!
    private var importBtn: NSButton!
    private let layout = GalleryLayout()
    /// What the grid shows: the store's shots in the chosen order.
    private var shots: [Shot] = []
    /// Everything under the toolbar except settings.
    private let board = NSView()
    private let settingsCover = NSView()
    private var reveal: GearReveal!
    /// What the gear shows in place of the gallery.
    var settingsPage: BoardPage? {
        didSet {
            oldValue?.removeFromSuperview()
            guard let page = settingsPage else { return }
            page.translatesAutoresizingMaskIntoConstraints = false
            settingsCover.addSubview(page)
            NSLayoutConstraint.activate([
                page.topAnchor.constraint(equalTo: settingsCover.topAnchor, constant: BoardMetrics.toolbarHeight),
                page.leadingAnchor.constraint(equalTo: settingsCover.leadingAnchor, constant: 17),
                page.trailingAnchor.constraint(equalTo: settingsCover.trailingAnchor, constant: -17),
                page.bottomAnchor.constraint(equalTo: settingsCover.bottomAnchor, constant: -9),
            ])
        }
    }
    /// Screenshots waiting in the old folder, found when the panel opens.
    private var importable: [URL] = []
    private var header: NSView!
    private let confirmBar = NSStackView()
    private let confirmLabel = NSTextField(labelWithString: "")
    private let confirmNo = NSButton(title: "", target: nil, action: nil)
    private let confirmYes = NSButton(title: "", target: nil, action: nil)
    /// What the confirm bar's Yes button does.
    private var confirmAction: (() -> Void)?
    var onQuit: (() -> Void)?
    /// Turns "Keep screenshots in Boardshot" on, from the empty panel.
    var onEnableManage: (() -> Void)?
    private let preview = PreviewWindow()
    private var hoverTimer: Timer?
    private var dragging = false

    init(store: ShotStore) {
        self.store = store
        panel = ClipPanel(contentRect: NSRect(x: 0, y: 0, width: 880, height: 520),
                          styleMask: [.borderless, .nonactivatingPanel, .resizable],
                          backing: .buffered, defer: false)
        super.init()
        buildUI()
        store.onChange = { [weak self] in self?.reload() }
        NotificationCenter.default.addObserver(self, selector: #selector(refreshTexts),
                                               name: .prefsChanged, object: nil)
        reload()
    }

    var isVisible: Bool { panel.isVisible && panel.alphaValue > 0 }

    func toggle() { isVisible ? hide() : show() }

    var onWillShow: (() -> Void)?

    func show(selecting url: URL? = nil) {
        onWillShow?()
        store.reload()
        scanForImports()
        if isVisible { showSettings(false) }
        if let url, let i = shots.firstIndex(where: { $0.url == url }) {
            grid.selectionIndexPaths = [IndexPath(item: i, section: 0)]
        }
        positionOnActiveScreen()
        panel.alphaValue = 1
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(grid)
        // Only touch an item that exists: scrolling to a missing one crashes AppKit.
        if grid.numberOfSections > 0, grid.numberOfItems(inSection: 0) == shots.count, !shots.isEmpty {
            if grid.selectionIndexPaths.isEmpty {
                let newest = Prefs.oldestFirst ? shots.count - 1 : 0
                grid.selectionIndexPaths = [IndexPath(item: newest, section: 0)]
            }
            grid.scrollToItems(at: [grid.selectionIndexPaths.min()!], scrollPosition: Prefs.oldestFirst ? .bottom : .top)
        }
    }

    /// Opens the board on its settings page, or turns to it if the board is showing.
    func openSettings() {
        let wasVisible = isVisible
        if !wasVisible { show() }
        showSettings(true, animated: wasVisible)
    }

    private func showSettings(_ open: Bool, animated: Bool = true) {
        guard let page = settingsPage, open != reveal.isOpen else { return }
        cancelHover()
        if isConfirming { closeConfirmBar() }
        if open { page.willOpen() }
        panel.contentView?.layoutSubtreeIfNeeded()
        reveal.set(open: open, animated: animated)
        if !open { page.didClose() }
        updateToolbar()
        panel.makeFirstResponder(open ? nil : grid)
        NSAccessibility.post(element: panel, notification: .layoutChanged)
    }

    func hide() {
        cancelHover()
        if isConfirming { closeConfirmBar() }
        panel.orderOut(nil)
        showSettings(false, animated: false)
        grid.deselectAll(nil)
    }

    // MARK: UI

    private func buildUI() {
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        // Window moves only by its header, so dragging empty grid space
        // draws a selection box instead of moving the window.
        panel.isMovableByWindowBackground = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.minSize = NSSize(width: 800, height: 420)
        panel.onCancel = { [weak self] in
            guard let self else { return }
            if self.isConfirming { self.closeConfirmBar() }
            else if self.reveal.isOpen { self.showSettings(false) }
            else { self.hide() } // Esc
        }
        panel.onShowSettings = { [weak self] in self?.toggleSettings() }
        panel.onQuit = { [weak self] in self?.onQuit?() }
        NotificationCenter.default.addObserver(self, selector: #selector(resigned),
                                               name: NSWindow.didResignKeyNotification, object: panel)

        let bg = NSView(frame: NSRect(origin: .zero, size: panel.frame.size))
        panel.contentView = boardSurface(holding: bg)

        let title = NSTextField(labelWithString: AppInfo.name)
        title.font = .systemFont(ofSize: 19, weight: .semibold)
        countLabel.textColor = .secondaryLabelColor
        countLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        let hint = hintLabel
        hint.textColor = .tertiaryLabelColor
        hint.font = .systemFont(ofSize: 11)
        hint.lineBreakMode = .byTruncatingTail
        hint.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        copyBtn = .tool("doc.on.doc", title: " ", target: self, action: #selector(copySelected))
        deselectBtn = .tool("xmark", target: self, action: #selector(clearSelection))
        sortBtn = .tool("arrow.down", target: self, action: #selector(flipOrder))
        clearBtn = .tool("trash", target: self, action: #selector(showTrashMenu))
        folderBtn = .tool("folder", target: self, action: #selector(openFolder))
        settingsBtn = .tool("gearshape", target: self, action: #selector(toggleSettings))
        smallerBtn = .tool("minus.magnifyingglass", bare: true, target: self, action: #selector(showSmaller))
        largerBtn = .tool("plus.magnifyingglass", bare: true, target: self, action: #selector(showLarger))
        let zoom = toolCapsule([smallerBtn, ToolDivider(), largerBtn])
        // Shown only while the old folder holds screenshots, saying how many.
        importBtn = .tool("square.and.arrow.down", title: " ", target: self, action: #selector(importOldShots))
        importBtn.lineBreakMode = .byTruncatingTail
        importBtn.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        importBtn.isHidden = true

        let header = DragHeader(views: [title, countLabel, NSView(), hint, importBtn, copyBtn, deselectBtn, selectionDivider,
                                         sortBtn, zoom, ToolDivider(), clearBtn, folderBtn, settingsBtn])
        header.orientation = .horizontal
        header.spacing = 9
        // The gear's centre stays put, whatever its button's size.
        header.edgeInsets = NSEdgeInsets(top: 0, left: BoardMetrics.sideInset, bottom: 0, right: BoardMetrics.gear.x - 16)

        layout.fit(width: panel.frame.width)
        grid.collectionViewLayout = layout
        grid.isSelectable = true
        grid.allowsMultipleSelection = true
        grid.backgroundColors = [.clear]
        grid.dataSource = self
        grid.delegate = self
        grid.register(ThumbItem.self, forItemWithIdentifier: ThumbItem.id)
        grid.setDraggingSourceOperationMask(.copy, forLocal: false)
        grid.setDraggingSourceOperationMask(.copy, forLocal: true)
        grid.onDelete = { [weak self] in self?.trashSelected() }
        grid.onOpen = { [weak self] in self?.openSelected() }
        grid.onCopy = { [weak self] in self?.copySelected() }
        grid.onSelect = { [weak self] in self?.updateToolbar() }

        let scroll = NSScrollView()
        scroll.documentView = grid
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true

        emptyLabel.alignment = .center
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.font = .systemFont(ofSize: 14)
        let emptyIcon = NSImageView(image: NSImage(systemSymbolName: "photo.on.rectangle.angled", accessibilityDescription: nil)!)
        emptyIcon.symbolConfiguration = .init(pointSize: 36, weight: .regular)
        emptyIcon.contentTintColor = .secondaryLabelColor
        // Shown when screenshots still go elsewhere, so Boardshot can't see them.
        enableBtn.target = self
        enableBtn.action = #selector(enableManage)
        enableBtn.bezelStyle = .rounded
        enableBtn.controlSize = .large
        emptyBox = NSStackView(views: [emptyIcon, emptyLabel, enableBtn])
        emptyBox.orientation = .vertical
        emptyBox.spacing = 12

        // Text-only "delete all?" bar that takes the header's place.
        confirmLabel.font = .systemFont(ofSize: 14, weight: .medium)
        confirmLabel.lineBreakMode = .byTruncatingTail
        confirmLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        confirmNo.target = self
        confirmNo.action = #selector(closeConfirmBar)
        confirmNo.bezelStyle = .rounded
        confirmNo.keyEquivalent = "\u{1b}"
        confirmYes.target = self
        confirmYes.action = #selector(confirmBarYes)
        confirmYes.bezelStyle = .rounded
        confirmYes.keyEquivalent = "\r"
        confirmBar.setViews([confirmLabel, NSView(), confirmNo, confirmYes], in: .leading)
        confirmBar.orientation = .horizontal
        confirmBar.spacing = 8
        confirmBar.edgeInsets = NSEdgeInsets(top: 0, left: BoardMetrics.sideInset, bottom: 0, right: BoardMetrics.sideInset)
        confirmBar.isHidden = true
        self.header = header

        let rim = SettingsRim()
        rim.autoresizingMask = [.width, .height]
        settingsCover.addSubview(rim)
        reveal = GearReveal(page: settingsCover, below: board)
        for v in [board, settingsCover, header, confirmBar] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            bg.addSubview(v)
        }
        for v in [scroll, emptyBox!] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            board.addSubview(v)
        }
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: bg.topAnchor),
            header.leadingAnchor.constraint(equalTo: bg.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: bg.trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: BoardMetrics.toolbarHeight),
            confirmBar.topAnchor.constraint(equalTo: header.topAnchor),
            confirmBar.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            confirmBar.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            confirmBar.bottomAnchor.constraint(equalTo: header.bottomAnchor),
            board.topAnchor.constraint(equalTo: header.bottomAnchor),
            board.leadingAnchor.constraint(equalTo: bg.leadingAnchor),
            board.trailingAnchor.constraint(equalTo: bg.trailingAnchor),
            board.bottomAnchor.constraint(equalTo: bg.bottomAnchor),
            settingsCover.topAnchor.constraint(equalTo: bg.topAnchor),
            settingsCover.leadingAnchor.constraint(equalTo: bg.leadingAnchor),
            settingsCover.trailingAnchor.constraint(equalTo: bg.trailingAnchor),
            settingsCover.bottomAnchor.constraint(equalTo: bg.bottomAnchor),
            scroll.topAnchor.constraint(equalTo: board.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: board.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: board.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: board.bottomAnchor),
            emptyBox.centerXAnchor.constraint(equalTo: scroll.centerXAnchor),
            emptyBox.centerYAnchor.constraint(equalTo: scroll.centerYAnchor),
        ])
    }

    private func positionOnActiveScreen() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let vf = screen?.visibleFrame else { return }
        var f = panel.frame
        f.origin.x = vf.midX - f.width / 2
        f.origin.y = vf.midY - f.height / 2 + vf.height * 0.08
        panel.setFrame(f, display: false)
    }

    private func reload() {
        let selected = Set(selectedURLs())
        shots = Prefs.oldestFirst ? store.shots.reversed() : store.shots
        grid.reloadData()
        let keep = shots.enumerated()
            .filter { selected.contains($0.element.url) }
            .map { IndexPath(item: $0.offset, section: 0) }
        grid.selectionIndexPaths = Set(keep)
        refreshTexts()
        emptyBox.isHidden = !shots.isEmpty
    }

    @objc private func enableManage() { onEnableManage?() }

    @objc private func refreshTexts() {
        hintLabel.stringValue = tr("Drag out to use · ⌘/⇧-click to pick several · ⌫ delete · Esc close")
        if Prefs.manageScreenshots {
            emptyLabel.stringValue = tr("No screenshots yet\nPress ⇧⌘4 to take one")
        } else {
            emptyLabel.stringValue = tr("\(AppInfo.name) isn't keeping screenshots yet\nNew ones still go to their old folder, so they don't show here")
        }
        enableBtn.title = tr("Keep Screenshots in \(AppInfo.name)")
        enableBtn.isHidden = Prefs.manageScreenshots
        copyBtn.title = " " + tr("Copy")
        copyBtn.setHint(tr("Copy selected (⌘C)"))
        deselectBtn.setHint(tr("Clear selection"))
        smallerBtn.setHint(tr("Smaller thumbnails"))
        largerBtn.setHint(tr("Larger thumbnails"))
        folderBtn.setHint(tr("Show folder in Finder"))
        clearBtn.setHint(tr("Delete screenshots"))
        let waiting = importable.count, old = oldFolderNames
        importBtn.title = " " + tr("Import \(waiting) from \(old)")
        importBtn.toolTip = tr("Move the screenshots your Mac left in \(old) here")
        importBtn.isHidden = waiting == 0
        updateToolbar()
    }

    /// Everything in the toolbar that follows the selection, the order, the size or the settings page.
    private func updateToolbar() {
        let n = shots.count, selected = grid.selectionIndexPaths.count, open = reveal.isOpen
        countLabel.stringValue = selected > 0 ? tr("\(selected) selected") : n == 1 ? tr("1 shot") : tr("\(n) shots")
        for v in [copyBtn, deselectBtn, selectionDivider] as [NSView] { v.isHidden = selected == 0 }
        hintLabel.isHidden = selected > 0 || !importable.isEmpty   // makes room for the buttons
        for b in [copyBtn, deselectBtn, folderBtn, importBtn] as [NSButton] { b.isEnabled = !open }
        for b in [sortBtn, clearBtn] as [NSButton] { b.isEnabled = !open && n > 0 }
        smallerBtn.isEnabled = !open && layout.columns < Prefs.boardColumnRange.upperBound
        largerBtn.isEnabled = !open && layout.columns > Prefs.boardColumnRange.lowerBound
        sortBtn.setToolSymbol(Prefs.oldestFirst ? "arrow.up" : "arrow.down")
        sortBtn.setHint(Prefs.oldestFirst ? tr("Show newest first") : tr("Show oldest first"))
        settingsBtn.setToolSymbol(open ? "gearshape.fill" : "gearshape")
        settingsBtn.isBordered = !open   // the page's rim goes around it instead
        settingsBtn.contentTintColor = open ? .controlAccentColor : nil
        settingsBtn.setHint(open ? tr("Close settings (Esc)") : tr("Settings (⌘,)"))
    }

    @objc private func clearSelection() { grid.deselectAll(nil) }

    @objc private func flipOrder() {
        Prefs.oldestFirst.toggle()
        cancelHover()
        reload()
        grid.scroll(.zero)
    }

    @objc private func showSmaller() { setColumns(layout.columns + 1) }
    @objc private func showLarger() { setColumns(layout.columns - 1) }

    private func setColumns(_ columns: Int) {
        guard Prefs.boardColumnRange.contains(columns) else { return }
        Prefs.boardColumns = columns
        cancelHover()
        layout.columns = columns
        grid.layoutSubtreeIfNeeded()
        reload()   // sharp thumbnails for the new size
    }

    @objc private func showTrashMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let n = grid.selectionIndexPaths.count
        let some = menu.addItem(withTitle: tr("Delete Selected (\(n))"), action: #selector(trashSelected), keyEquivalent: "")
        some.isEnabled = n > 0
        menu.addItem(.separator())
        menu.addItem(withTitle: tr("Delete All…"), action: #selector(wipeAllShots), keyEquivalent: "")
        for item in menu.items { item.target = self }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: clearBtn.isFlipped ? clearBtn.bounds.maxY + 6 : -6), in: clearBtn)
    }

    /// Asks once, in a text-only bar in place of the header (no alert box,
    /// so no app icon), then moves every screenshot to the Trash.
    @objc private func wipeAllShots() {
        let n = store.shots.count
        guard n > 0 else { return }
        let urls = store.shots.map(\.url)
        askInBar(tr("Delete all \(n) screenshots? (moved to the Trash)"),
                 yes: tr("Delete All"), destructive: true) { [weak self] in
            self?.grid.deselectAll(nil)
            self?.store.trash(urls)
        }
    }

    private var oldFolders: [URL] { ScreencaptureSettings.userFolders(excluding: store.folder) }
    private var oldFolderNames: String {
        oldFolders.map { FileManager.default.displayName(atPath: $0.path) }.joined(separator: tr(" and "))
    }

    /// Looks for screenshots and recordings macOS left in the user's old
    /// screenshot folder (usually the Desktop), e.g. taken while Boardshot
    /// was closed, and offers them through the import button.
    private func scanForImports() {
        let folders = oldFolders
        Task { @MainActor [weak self] in
            let found = folders.isEmpty ? [] : await Sweep.find(in: folders)
            guard let self else { return }
            self.importable = found
            self.refreshTexts()
        }
    }

    /// Asks in the bar, then moves them in. The folder watcher adds them to the grid.
    @objc private func importOldShots() {
        let names = oldFolderNames
        let found = importable.filter { FileManager.default.fileExists(atPath: $0.path) }
        guard !found.isEmpty else { scanForImports(); return }
        askInBar(tr("Import \(found.count) from \(names)? (moved here; only your Mac's captures)"),
                 yes: tr("Import")) { [weak self] in
            guard let self else { return }
            let moved = Sweep.move(found, to: self.store.folder)
            self.importable = []
            self.refreshTexts()
            if moved < found.count {
                self.askInBar(tr("Moved \(moved) of \(found.count)"), yes: nil)
            }
        }
    }

    /// Shows `text` in place of the header. With `yes`, offers Cancel and that
    /// button, which runs `action`; without, just an OK to close it.
    private func askInBar(_ text: String, yes: String?, destructive: Bool = false, action: (() -> Void)? = nil) {
        cancelHover()
        confirmLabel.stringValue = text
        confirmNo.title = yes == nil ? tr("OK") : tr("Cancel")
        confirmNo.keyEquivalent = yes == nil ? "\r" : "\u{1b}"
        confirmYes.isHidden = yes == nil
        confirmYes.title = yes ?? ""
        confirmYes.keyEquivalent = yes == nil ? "" : "\r"
        confirmYes.hasDestructiveAction = destructive
        confirmYes.bezelColor = destructive ? .systemRed : nil
        confirmAction = action
        header.isHidden = true
        confirmBar.isHidden = false
    }

    private var isConfirming: Bool { !confirmBar.isHidden }

    @objc private func closeConfirmBar() {
        confirmAction = nil
        confirmBar.isHidden = true
        header.isHidden = false
        panel.makeFirstResponder(grid)
    }

    @objc private func confirmBarYes() {
        let action = confirmAction
        closeConfirmBar()
        action?()
    }

    @objc private func toggleSettings() { showSettings(!reveal.isOpen) }

    @objc private func resigned() {
        if !dragging { hide() }
    }

    // MARK: Actions

    private func selectedURLs() -> [URL] {
        grid.selectionIndexPaths.sorted().compactMap {
            $0.item < shots.count ? shots[$0.item].url : nil
        }
    }

    @objc private func openFolder() {
        hide()
        NSWorkspace.shared.open(store.folder)
    }

    @objc private func openSelected() {
        let urls = selectedURLs()
        guard !urls.isEmpty else { return }
        hide()
        for u in urls { NSWorkspace.shared.open(u) }
    }

    @objc private func trashSelected() {
        let urls = selectedURLs()
        guard !urls.isEmpty else { return }
        cancelHover()
        grid.deselectAll(nil)
        store.trash(urls)
    }

    @objc private func copySelected() {
        let urls = selectedURLs()
        guard !urls.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        var objects: [NSPasteboardWriting] = urls.map { $0 as NSURL }
        if urls.count == 1, let img = NSImage(contentsOf: urls[0]) { objects.insert(img, at: 0) }
        pb.writeObjects(objects)
        hide()
    }

    // MARK: Hover preview

    private func hover(_ inside: Bool, item: ThumbItem) {
        cancelHover()
        guard inside, Prefs.showHoverPreview, !dragging, let url = item.url else { return }
        hoverTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self, weak item] _ in
            guard let self, let item, item.url == url, let win = item.view.window else { return }
            let rectInWindow = item.view.convert(item.view.bounds, to: nil)
            let onScreen = win.convertToScreen(rectInWindow)
            self.preview.show(url: url, around: onScreen, parent: self.panel)
        }
    }

    private func cancelHover() {
        hoverTimer?.invalidate()
        hoverTimer = nil
        preview.hide()
    }

    // MARK: Data source

    func collectionView(_ cv: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        shots.count
    }

    func collectionView(_ cv: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let item = cv.makeItem(withIdentifier: ThumbItem.id, for: indexPath) as! ThumbItem
        let shot = shots[indexPath.item]
        item.url = shot.url
        item.thumb.toolTip = shot.url.lastPathComponent
        item.thumb.setAccessibilityLabel(shot.url.lastPathComponent)
        item.thumb.onHover = { [weak self, weak item] inside in
            guard let self, let item else { return }
            self.hover(inside, item: item)
        }
        item.thumb.onMouseDown = { [weak self] in self?.cancelHover() }
        store.thumbnail(for: shot.url, size: layout.itemSize) { [weak item] img in
            guard let item, item.url == shot.url else { return }
            item.thumb.imageView.image = img
        }
        return item
    }

    func collectionView(_ cv: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) { updateToolbar() }
    func collectionView(_ cv: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) { updateToolbar() }

    // MARK: Dragging (multi-select drag comes for free)

    func collectionView(_ cv: NSCollectionView, canDragItemsAt indexPaths: Set<IndexPath>, with event: NSEvent) -> Bool {
        true
    }

    func collectionView(_ cv: NSCollectionView, pasteboardWriterForItemAt indexPath: IndexPath) -> NSPasteboardWriting? {
        shots[indexPath.item].url as NSURL
    }

    func collectionView(_ cv: NSCollectionView, draggingSession session: NSDraggingSession,
                        willBeginAt screenPoint: NSPoint, forItemsAt indexPaths: Set<IndexPath>) {
        dragging = true
        cancelHover()
        session.animatesToStartingPositionsOnCancelOrFail = false
        // Fade the panel out so the drop target underneath is visible.
        // The drag itself keeps going; we fully close once it ends.
        DispatchQueue.main.async {
            self.panel.alphaValue = 0
            self.panel.ignoresMouseEvents = true
        }
    }

    func collectionView(_ cv: NSCollectionView, draggingSession session: NSDraggingSession,
                        endedAt screenPoint: NSPoint, dragOperation operation: NSDragOperation) {
        dragging = false
        panel.ignoresMouseEvents = false
        hide()
        panel.alphaValue = 1
    }
}

// MARK: - Hover preview window

final class PreviewWindow {
    private let window: NSPanel
    private let imageView = NSImageView()
    private let playerView = NSView()
    private let playerLayer = AVPlayerLayer()
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var currentURL: URL?
    private static let inset: CGFloat = 5

    init() {
        window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 200, height: 200), styleMask: [.borderless, .nonactivatingPanel],
                         backing: .buffered, defer: true)
        window.level = .popUpMenu
        window.ignoresMouseEvents = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = true
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]

        // The same glass frame as the corner thumbnail.
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        let inside = box.bounds.insetBy(dx: Self.inset, dy: Self.inset)
        imageView.frame = inside
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = 10
        imageView.layer?.cornerCurve = .continuous
        imageView.layer?.masksToBounds = true
        playerView.frame = inside
        playerLayer.cornerRadius = 10
        playerLayer.cornerCurve = .continuous
        playerLayer.masksToBounds = true
        imageView.imageScaling = .scaleProportionallyUpOrDown
        // Autoresizing, so the image's own size can't resize the window.
        imageView.autoresizingMask = [.width, .height]
        box.addSubview(imageView)
        playerView.wantsLayer = true
        playerView.layer = playerLayer
        playerLayer.videoGravity = .resizeAspect
        playerView.autoresizingMask = [.width, .height]
        box.addSubview(playerView)
        window.contentView = boardSurface(holding: box, radius: 14)
    }

    /// Shows an enlarged image, or a muted looping video, centred on the
    /// hovered thumbnail and clamped to the screen.
    func show(url: URL, around rect: NSRect, parent: NSWindow) {
        currentURL = url
        if let type = UTType(filenameExtension: url.pathExtension), type.conforms(to: .movie) {
            showVideo(url: url, around: rect, parent: parent)
            return
        }
        let image = NSImage(contentsOf: url) ?? NSWorkspace.shared.icon(forFile: url.path)
        guard image.size.width > 0, image.size.height > 0 else { return }
        stopVideo()
        imageView.image = image
        imageView.isHidden = false
        present(contentSize: image.size, around: rect, parent: parent)
    }

    private func showVideo(url: URL, around rect: NSRect, parent: NSWindow) {
        let asset = AVURLAsset(url: url)
        Task { @MainActor [weak self] in
            // The track's size, turned the way it plays (a recording can be rotated).
            guard let track = try? await asset.loadTracks(withMediaType: .video).first,
                  let (natural, transform) = try? await track.load(.naturalSize, .preferredTransform),
                  let self, self.currentURL == url else { return }
            let size = natural.applying(transform)
            let content = NSSize(width: abs(size.width), height: abs(size.height))
            guard content.width > 0, content.height > 0 else { return }

            self.stopVideo()
            let player = AVQueuePlayer()
            player.isMuted = true
            self.looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(asset: asset))
            self.player = player
            self.playerLayer.player = player
            self.imageView.isHidden = true
            self.playerView.isHidden = false
            self.present(contentSize: content, around: rect, parent: parent)
            player.play()
        }
    }

    private func present(contentSize: NSSize, around rect: NSRect, parent: NSWindow) {
        let screen = parent.screen ?? NSScreen.main
        let vf = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let maxSide = min(640, vf.width * 0.6, vf.height * 0.7)
        let s = min(maxSide / contentSize.width, maxSide / contentSize.height, 1.0 * 2)
        var size = NSSize(width: contentSize.width * s, height: contentSize.height * s)
        size.width = max(size.width, rect.width) + Self.inset * 2
        size.height = max(size.height, rect.height) + Self.inset * 2

        var origin = NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2)
        origin.x = min(max(origin.x, vf.minX + 8), vf.maxX - size.width - 8)
        origin.y = min(max(origin.y, vf.minY + 8), vf.maxY - size.height - 8)

        window.setFrame(NSRect(origin: origin, size: size), display: true)
        window.alphaValue = 0
        window.orderFront(nil)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            window.animator().alphaValue = 1
        }
    }

    private func stopVideo() {
        player?.pause()
        looper?.disableLooping()
        looper = nil
        player = nil
        playerLayer.player = nil
        playerView.isHidden = true
    }

    func hide() {
        currentURL = nil
        stopVideo()
        window.orderOut(nil)
    }
}
