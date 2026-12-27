import AppKit

let lightroomID = "com.adobe.LightroomClassicCC7"

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let link = PluginLink()
    private var logic = KeyLogic(boundCodes: [])
    private var bindings: [Int: Binding] = [:]
    private var settingsProblem: String?
    private var tap: CFMachPort?
    private var isOn = true
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var clearValue: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        item.button?.imagePosition = .imageLeading
        loadSettings()
        link.onChange = { [weak self] in self?.refresh() }
        link.onValue = { [weak self] slider, value in self?.show(slider, value) }
        link.start()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(appQuit), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        center.addObserver(self, selector: #selector(appSwitched), name: NSWorkspace.didDeactivateApplicationNotification, object: nil)
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        startTap()
        refresh()
    }

    @objc private func appQuit(_ note: Notification) {
        let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if app?.bundleIdentifier == lightroomID { NSApp.terminate(nil) }
    }

    @objc private func appSwitched() { logic.reset() }

    // MARK: Keys

    private func startTap() {
        guard AXIsProcessTrusted() else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.startTap() }
            return
        }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue)
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                eventsOfInterest: mask, callback: { proxy, type, event, context in
            Unmanaged<App>.fromOpaque(context!).takeUnretainedValue().handle(proxy, type, event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.startTap() }
            return
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        refresh()
    }

    private func handle(_ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let original = Unmanaged.passUnretained(event)
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            logic.reset()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return original
        }
        let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let input: KeyInput = type == .keyUp ? .up(code: code) : .down(
            code: code, shift: event.flags.contains(.maskShift),
            otherModifiers: !event.flags.isDisjoint(with: [.maskCommand, .maskControl, .maskAlternate]))
        let decision = logic.handle(input, at: ProcessInfo.processInfo.systemUptime, isActive: canAdjust)
        for output in decision.outputs {
            switch output {
            case let .tap(code, shift): replay(code, shift: shift, proxy)
            case let .nudge(code, steps): bindings[code].map { link.nudge($0, steps: steps) }
            case .finishedNudging: link.commit()
            }
        }
        return decision.swallow ? nil : original
    }

    /// Posted from inside the tap, so the copies go on to Lightroom without coming back here.
    private func replay(_ code: Int, shift: Bool, _ proxy: CGEventTapProxy) {
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: isDown) else { continue }
            event.flags = shift ? .maskShift : []
            event.tapPostEvent(proxy)
        }
    }

    private func canAdjust() -> Bool {
        guard isOn, link.isInDevelop, let front = NSWorkspace.shared.frontmostApplication,
              front.bundleIdentifier == lightroomID else { return false }
        let lightroom = AXUIElementCreateApplication(front.processIdentifier)
        AXUIElementSetMessagingTimeout(lightroom, 0.1)
        if let window = element(lightroom, kAXFocusedWindowAttribute),
           string(window, kAXSubroleAttribute) == kAXDialogSubrole as String { return false }
        guard let focused = element(lightroom, kAXFocusedUIElementAttribute),
              let role = string(focused, kAXRoleAttribute) else { return true }
        return ![kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role)
    }

    private func element(_ parent: AXUIElement, _ name: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, name as CFString, &value) == .success, let value,
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private func string(_ element: AXUIElement, _ name: String) -> String? {
        var value: CFTypeRef?
        AXUIElementSetMessagingTimeout(element, 0.1)
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? String
    }

    // MARK: Menu

    private var statusText: String {
        if let settingsProblem { return "Settings problem: \(settingsProblem)" }
        if tap == nil { return "Needs Accessibility permission" }
        if !link.isConnected { return "Waiting for Lightroom" }
        if !isOn { return "Off" }
        return link.isInDevelop ? "Ready" : "Open the Develop module to use the keys"
    }

    private func refresh() {
        let ready = statusText == "Ready"
        item.button?.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: "Tone Keys: \(statusText)")
        item.button?.appearsDisabled = !ready
    }

    private func show(_ slider: String, _ value: Double) {
        let number = slider == "Exposure" ? String(format: "%+.2f", value)
            : slider == "Temperature" && value > 1000 ? String(format: "%.0f K", value) : String(format: "%+.0f", value)
        item.button?.title = " \(slider == "Temperature" ? "Temp" : slider) \(number)"
        clearValue?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.item.button?.title = "" }
        clearValue = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: statusText, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        add("Tone Keys On", #selector(toggle), to: menu).state = isOn ? .on : .off
        if tap == nil { add("Open Accessibility Settings…", #selector(openAccessibility), to: menu) }
        menu.addItem(.separator())
        add("Edit Keys and Steps…", #selector(editSettings), to: menu)
        add("Reload Keys and Steps", #selector(reload), to: menu)
        menu.addItem(.separator())
        add("Quit Tone Keys", #selector(quit), to: menu)
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
        let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        entry.target = self
        return entry
    }

    private func loadSettings() {
        do {
            bindings = try Settings.load().byKeyCode()
            settingsProblem = nil
        } catch {
            bindings = [:]
            settingsProblem = error.localizedDescription
        }
        logic = KeyLogic(boundCodes: Set(bindings.keys))
    }

    @objc private func toggle() { isOn.toggle(); logic.reset(); refresh() }
    @objc private func reload() { loadSettings(); refresh() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc private func editSettings() {
        NSWorkspace.shared.open([Settings.fileURL], withApplicationAt: URL(fileURLWithPath: "/System/Applications/TextEdit.app"),
                                configuration: NSWorkspace.OpenConfiguration())
    }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
