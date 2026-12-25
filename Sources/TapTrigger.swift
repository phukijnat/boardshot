import AppKit
import IOKit

/// Watches the trackpads for a four-finger tap. macOS has no public API for
/// touches outside our own windows, so this uses the private MultitouchSupport
/// framework, looked up at run time: if Apple removes it, `isAvailable` turns
/// false and the setting is disabled.
final class TapTrigger {
    static let shared = TapTrigger()
    var action: (() -> Void)?

    private typealias FrameCallback = @convention(c) (UnsafeRawPointer, UnsafeRawPointer?, Int32, Double, Int32) -> Int32
    private struct API {
        let list: @convention(c) () -> Unmanaged<CFArray>?
        let register: @convention(c) (UnsafeRawPointer, FrameCallback) -> Void
        let unregister: @convention(c) (UnsafeRawPointer, FrameCallback) -> Void
        let start: @convention(c) (UnsafeRawPointer, Int32) -> Int32
        let stop: @convention(c) (UnsafeRawPointer) -> Int32

        init?() {
            guard let lib = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW),
                  let list = dlsym(lib, "MTDeviceCreateList"),
                  let register = dlsym(lib, "MTRegisterContactFrameCallback"),
                  let unregister = dlsym(lib, "MTUnregisterContactFrameCallback"),
                  let start = dlsym(lib, "MTDeviceStart"),
                  let stop = dlsym(lib, "MTDeviceStop") else { return nil }
            self.list = unsafeBitCast(list, to: type(of: self.list))
            self.register = unsafeBitCast(register, to: type(of: self.register))
            self.unregister = unsafeBitCast(unregister, to: type(of: self.unregister))
            self.start = unsafeBitCast(start, to: type(of: self.start))
            self.stop = unsafeBitCast(stop, to: type(of: self.stop))
        }
    }

    // Layout of one finger in the framework's frame data (undocumented).
    private static let touchSize = 96, idOffset = 16, stateOffset = 20, xOffset = 32, yOffset = 36
    private static let touchingStates: ClosedRange<Int32> = 4...5   // 1-3 hover, 6-7 lifting off

    private let api = API()
    private var enabled = false
    private var devices: CFArray?   // keeps the devices alive while we listen
    private var taps: [UnsafeRawPointer: FourFingerTap] = [:]

    var isAvailable: Bool { api != nil }

    private init() {
        guard api != nil else { return }
        // Listening stops across sleep, and a trackpad can connect later.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in TapTrigger.shared.restart() }
        let port = IONotificationPortCreate(kIOMainPortDefault)
        IONotificationPortSetDispatchQueue(port, .main)
        var found: io_iterator_t = 0
        IOServiceAddMatchingNotification(port, kIOFirstMatchNotification, IOServiceMatching("AppleMultitouchDevice"),
                                         { _, it in TapTrigger.drain(it); TapTrigger.shared.restart() }, nil, &found)
        Self.drain(found)   // arms the notification
    }

    func setEnabled(_ on: Bool) {
        guard on != enabled else { return }
        enabled = on
        restart()
    }

    private func restart() {
        guard let api else { return }
        for d in pointers(devices) {
            api.unregister(d, Self.onFrame)
            _ = api.stop(d)
        }
        taps = [:]
        devices = enabled ? api.list()?.takeRetainedValue() : nil
        for d in pointers(devices) {
            api.register(d, Self.onFrame)
            _ = api.start(d, 0)
        }
    }

    private func pointers(_ list: CFArray?) -> [UnsafeRawPointer] {
        guard let list else { return [] }
        return (0..<CFArrayGetCount(list)).compactMap { CFArrayGetValueAtIndex(list, $0).map { UnsafeRawPointer($0) } }
    }

    /// Called on the framework's own thread; the data is only valid during the call.
    private static let onFrame: FrameCallback = { device, data, count, time, _ in
        var touches: [Touch] = []
        if let data {
            for i in 0..<Int(count) {
                let t = data + i * touchSize
                guard touchingStates.contains(t.loadUnaligned(fromByteOffset: stateOffset, as: Int32.self)) else { continue }
                touches.append(Touch(id: t.loadUnaligned(fromByteOffset: idOffset, as: Int32.self),
                                     x: t.loadUnaligned(fromByteOffset: xOffset, as: Float.self),
                                     y: t.loadUnaligned(fromByteOffset: yOffset, as: Float.self)))
            }
        }
        DispatchQueue.main.async {
            let me = TapTrigger.shared
            guard me.enabled else { return }
            if me.taps[device, default: FourFingerTap()].feed(touches, at: time) { me.action?() }
        }
        return 0
    }

    private static func drain(_ it: io_iterator_t) {
        while case let s = IOIteratorNext(it), s != 0 { IOObjectRelease(s) }
    }
}

/// Does what ⌘⇧3, ⌘⇧4 or ⌘⇧5 does, with the Mac's current screenshot settings.
enum Capture {
    private static var running: Process?
    private static var alertOpen = false

    static func run(_ what: TapCapture) {
        switch what {
        case .off: break
        case .fullScreen: screencapture(["-p"])
        case .area: screencapture(["-i", "-p"])
        case .toolbar:
            NSWorkspace.shared.openApplication(
                at: URL(fileURLWithPath: "/System/Applications/Utilities/Screenshot.app"), configuration: .init())
        }
    }

    private static func screencapture(_ args: [String]) {
        guard running?.isRunning != true, !alertOpen else { return }
        // Without permission the picture would show only the wallpaper.
        // The alert runs outside the main queue's block, so new shots still get handled while it's open.
        guard CGPreflightScreenCaptureAccess() else { return RunLoop.main.perform { askForPermission() } }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        p.arguments = args
        do { try p.run(); running = p } catch { NSSound.beep() }
    }

    private static func askForPermission() {
        alertOpen = true
        defer { alertOpen = false }
        let a = NSAlert()
        a.messageText = tr("\(AppInfo.name) needs permission to record the screen")
        a.informativeText = tr("Turn on \(AppInfo.name) under Screen Recording, then reopen the app. If it's already on (for example after an update), remove it with the − button and add it again.")
        a.addButton(withTitle: tr("Open System Settings"))
        a.addButton(withTitle: tr("Close"))
        NSApp.activate(ignoringOtherApps: true)
        guard a.runModal() == .alertFirstButtonReturn else { return }
        CGRequestScreenCaptureAccess()   // adds the app to the list
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
    }
}
