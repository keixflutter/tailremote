import AppKit
import ApplicationServices

/// Sends macOS system shortcuts (Cmd+Tab, Cmd+`, Cmd+Space, Ctrl+Space, Ctrl+Arrows) to a focused
/// TailRemote viewer window instead of letting the client OS act on them, like native remote-desktop
/// clients do. A session event tap swallows the shortcut and re-posts it straight to the viewer's
/// browser process, which forwards it to the remote host as a normal key. Needs Accessibility.
/// Shortcuts the browser itself owns (Cmd+W, Cmd+Q, Cmd+H, Cmd+M) are left alone so posting them
/// can't close or hide the viewer.
enum ViewerKeyCapture {
    private static let tab: Int64 = 48, space: Int64 = 49, grave: Int64 = 50
    private static let arrows: ClosedRange<Int64> = 123...126

    static func isSystemShortcut(keyCode: Int64, flags: CGEventFlags) -> Bool {
        let cmd = flags.contains(.maskCommand), ctrl = flags.contains(.maskControl)
        switch keyCode {
        case tab, grave: return cmd
        case space: return cmd || ctrl
        case arrows: return ctrl && !cmd
        default: return false
        }
    }

    /// Viewer pages title themselves "<host> · TailRemote" or "<host> · <display> · TailRemote" (web/app.js);
    /// Chrome may append " - <profile>" to the window title.
    static func isViewerTitle(_ title: String?) -> Bool {
        title?.lowercased().contains(" \u{00B7} tailremote") ?? false
    }

    struct State {
        private var forwardedKeys: Set<Int64> = []

        /// keyUp of a forwarded keyDown always follows it, even if the modifier was released first;
        /// otherwise the key would stay pressed on the remote host.
        mutating func shouldForward(keyDown: Bool, keyCode: Int64, flags: CGEventFlags, inViewer: Bool) -> Bool {
            if !keyDown { return forwardedKeys.remove(keyCode) != nil }
            guard inViewer, isSystemShortcut(keyCode: keyCode, flags: flags) else { return false }
            forwardedKeys.insert(keyCode)
            return true
        }
    }

    private static let marker: Int64 = 0x5441_524B // "TARK": events we re-posted ourselves
    nonisolated(unsafe) private static var tap: CFMachPort?
    nonisolated(unsafe) private static var state = State()
    nonisolated(unsafe) private static var targetPID: pid_t = 0

    nonisolated(unsafe) private static var starting = false

    /// Idempotent. No-op until Accessibility is granted; call again later (e.g. when opening a viewer).
    /// The tap runs on its own thread: on the busy main thread its latency hit seconds and macOS
    /// let shortcuts through to the client.
    @MainActor
    static func start() {
        guard !starting, AXIsProcessTrusted() else { return }
        starting = true
        let thread = Thread { runTap() }
        thread.name = "TailRemote viewer key capture"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private static func runTap() {
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, _ in ViewerKeyCapture.handle(type, event) },
            userInfo: nil
        ) else {
            NSLog("TailRemote: viewer key capture tap unavailable")
            DispatchQueue.main.async { starting = false }
            return
        }
        tap = port
        CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        CFRunLoopRun()
    }

    private static func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return pass
        }
        guard type == .keyDown || type == .keyUp,
              event.getIntegerValueField(.eventSourceUserData) != marker else { return pass }
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let keyDown = type == .keyDown
        // Only pay for the Accessibility lookup when the key could matter.
        var inViewer = false
        if keyDown, isSystemShortcut(keyCode: keyCode, flags: event.flags), let pid = viewerPID(pid_t(event.getIntegerValueField(.eventTargetUnixProcessID))) {
            inViewer = true
            targetPID = pid
        }
        guard state.shouldForward(keyDown: keyDown, keyCode: keyCode, flags: event.flags, inViewer: inViewer) else {
            return pass
        }
        event.setIntegerValueField(.eventSourceUserData, value: marker)
        event.postToPid(targetPID)
        return nil
    }

    private static func viewerPID(_ pid: pid_t) -> pid_t? {
        // The key event names the app it is headed for. NSWorkspace is refreshed by the busy main thread
        // (stale here) and the system-wide AX focused-app query fails with Chrome in front.
        guard pid > 0,
              let bundleID = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier,
              AppDelegate.chromiumAppModeBundleIDs.contains(bundleID) else { return nil }
        let axApp = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(axApp, 0.1) // a hung browser must not stall the keyboard
        var windowRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &windowRef) == .success,
              let windowRef else { return nil }
        var titleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(windowRef as! AXUIElement, kAXTitleAttribute as CFString, &titleRef)
        return isViewerTitle(titleRef as? String) ? pid : nil
    }
}
