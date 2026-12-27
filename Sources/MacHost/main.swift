import SystemConfiguration
import CoreImage
import AppKit
import SwiftUI
import CallCore
import HostPolicy
import Network
import os

/// Mac helper: a menu-bar item that shows whether a phone is connected and lets you hang up,
/// copy the pairing code, revoke the pairing, and choose what happens during calls. Running it opens
/// a listening port.
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, ObservableObject {
    static let defaultPort: UInt16 = 47_900
    /// Unified log (Console.app, or `log show --predicate 'subsystem == "local.phone-desktop-assistant"'`).
    /// Messages are the helper's own status lines: never audio, keys or pairing codes.
    static let logger = Logger(subsystem: "local.phone-desktop-assistant", category: "MacHost")

    private var statusItem: NSStatusItem!
    private var server: CallServer!
    private var pairing: PairingKey!
    private var relay: RelayLink?
    private var settingsWindow: NSWindow?
    private let hangUpItem = NSMenuItem(title: "Hang Up", action: #selector(hangUp), keyEquivalent: "")
    private let pairItem = NSMenuItem(title: "Show Pairing QR Code…", action: #selector(showQR), keyEquivalent: "")
    @Published private(set) var connection = "Starting…"
    @Published private(set) var connected = false
    @Published private(set) var available = false
    @Published private(set) var relayStatus = RelayStatus.off
    @Published private(set) var awayCalls = RelaySettings.awayCallsOn
    @Published private(set) var copied = false

    /// The clipboard's state right after the pairing code was copied.
    private var copiedCodeChange: Int?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateButton()
        let menu = NSMenu()
        let header = NSMenuItem()
        let view = NSHostingView(rootView: StatusHeader(host: self))
        view.frame = NSRect(x: 0, y: 0, width: 284, height: 64)
        header.view = view
        menu.addItem(header)
        menu.addItem(.separator())
        hangUpItem.image = NSImage(systemSymbolName: "phone.down.fill", accessibilityDescription: nil)
        hangUpItem.isHidden = true
        menu.addItem(hangUpItem)
        pairItem.image = NSImage(systemSymbolName: "qrcode", accessibilityDescription: nil)
        menu.addItem(pairItem)
        sharing.image = NSImage(systemSymbolName: "display", accessibilityDescription: nil)
        refreshSharing()
        menu.addItem(sharing)
        menu.addItem(.separator())
        let settings = menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settings.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        menu.addItem(withTitle: "Quit Skydive Remote", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.delegate = self
        statusItem.menu = menu

        do {
            pairing = try PairingStore.loadOrCreate()
            server = CallServer(port: Self.port(), pairing: pairing)
            server.onStateChange = { [weak self] in self?.show($0) }
            server.onLog = { Self.logger.notice("\($0, privacy: .public)") }
            server.restoreInputAfterCrash()
            try server.start()
            let relay = RelayLink(queue: server.queue)
            relay.onJoined = { [weak server] link in server?.acceptRelayed(link) }
            relay.onStatus = { [weak self] in self?.relayStatus = $0 }
            self.relay = relay
            applyRelaySettings()
        } catch {
            // Keychain errors carry only a status number; listener and other errors are reduced
            // to a category and code. The same safe text goes to the menu and the log.
            let message: String
            if let keychain = error as? KeychainError {
                message = keychain.description
            } else if let network = error as? NWError {
                message = "Listener couldn't start (\(NetworkErrorSummary.summary(network)))"
            } else {
                message = "Startup failed (\(SafeError.summary(error)))"
            }
            connection = message
            updateButton()
            Self.logger.error("\(message, privacy: .public)")
        }
    }

    private static func port() -> UInt16 {
        if let value = ProcessInfo.processInfo.environment["MACHOST_PORT"], let port = UInt16(value) { return port }
        return defaultPort
    }

    private func show(_ state: CallServer.State) {
        switch state {
        case .stopped:
            available = false
            connected = false
            connection = "Local calls unavailable"
        case .listening(let port):
            available = true
            connected = false
            connection = "Ready for calls · Port \(port)"
        case .connected(let peer):
            if showingQR { NSApp.abortModal() }
            available = true
            connected = true
            connection = "Connected · \(peer)"
        }
        updateButton()
    }

    private func updateButton() {
        let symbol = connected ? "phone.fill" : (available ? "waveform" : "exclamationmark.triangle")
        let button = statusItem.button
        button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Skydive Remote")
        button?.imagePosition = .imageLeading
        button?.title = connected ? " Phone Connected" : ""
        button?.toolTip = "Skydive Remote — \(connection)"
        hangUpItem.isHidden = !connected
        pairItem.isHidden = connected || pairing == nil
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(host: self)))
            window.title = "Skydive Remote Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    private var showingQR = false
    private let sharing = NSMenuItem(title: "Share on Next Call", action: nil, keyEquivalent: "")

    private func refreshSharing() {
        let menu = NSMenu()
        let selected = UserDefaults.standard.integer(forKey: ScreenCapture.displayKey)
        func add(_ name: String, _ id: Int) {
            let item = menu.addItem(withTitle: name, action: #selector(selectDisplay), keyEquivalent: "")
            item.tag = id
            item.state = selected == id ? .on : .off
        }
        add("Main display", 0)
        for (index, screen) in NSScreen.screens.enumerated() {
            if let id = screen.deviceDescription[.init("NSScreenNumber")] as? NSNumber {
                add("\(index + 1) · \(screen.localizedName)", id.intValue)
            }
        }
        menu.addItem(.separator())
        let item = menu.addItem(withTitle: "Skydive only", action: #selector(toggleAppOnly), keyEquivalent: "")
        item.state = UserDefaults.standard.bool(forKey: ScreenCapture.appOnlyKey) ? .on : .off
        sharing.submenu = menu
    }

    @objc private func selectDisplay(_ sender: NSMenuItem) {
        UserDefaults.standard.set(sender.tag, forKey: ScreenCapture.displayKey)
    }

    @objc private func toggleAppOnly(_ sender: NSMenuItem) {
        UserDefaults.standard.set(sender.state != .on, forKey: ScreenCapture.appOnlyKey)
    }

    func diagnostics() -> [String] { server?.diagnostics() ?? [] }

    func testAudio(_ completion: @escaping @Sendable (String) -> Void) {
        guard let server else { return completion("Restart Skydive Remote to test audio.") }
        server.playTestTone(result: completion)
    }

    @objc func showQR() {
        let alert = NSAlert()
        NSApp.activate(ignoringOtherApps: true)
        guard server?.active == false else {
            alert.messageText = "End the call before showing the pairing code."
            alert.runModal()
            return
        }
        guard let pairing, let host = SCDynamicStoreCopyLocalHostName(nil) as String?,
              let invite = PairingInvitation(host: host + ".local", port: Self.port(), code: pairing.code),
              let data = try? invite.data,
              let output = CIFilter(name: "CIQRCodeGenerator", parameters: ["inputMessage": data])?.outputImage
        else {
            alert.messageText = "QR unavailable. Use Copy Pairing Code and enter the address manually."
            alert.runModal()
            return
        }
        let scaled = output.transformed(by: .init(scaleX: 5, y: 5))
        let view = NSImageView(frame: scaled.extent.insetBy(dx: -20, dy: -20))
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.white.cgColor
        let image = NSImage(size: scaled.extent.size)
        image.addRepresentation(NSCIImageRep(ciImage: scaled))
        view.image = image
        alert.accessoryView = view
        alert.messageText = "Scan with Call Mac on your iPhone"
        alert.informativeText = "Keep this code private. Anyone with it can pair. This window closes in 60 seconds."
        alert.window.sharingType = .none
        let timer = Timer(timeInterval: 60, repeats: false) { _ in NSApp.abortModal() }
        RunLoop.main.add(timer, forMode: .modalPanel)
        showingQR = true
        alert.runModal()
        showingQR = false
        timer.invalidate()
    }

    @objc private func hangUp() { server?.hangUpFromUI() }

    func setInputSwitching(_ enabled: Bool) {
        InputSwitcher.isEnabled = enabled
        server?.setInputSwitching(enabled)
    }

    // MARK: - Away calls

    /// Starts or stops the waiting relay connection to match the settings.
    private func applyRelaySettings() {
        awayCalls = RelaySettings.awayCallsOn
        guard let relay, let pairing else { return }
        guard RelaySettings.awayCallsOn else { return relay.stop(status: .off) }
        guard let config = RelaySettings.config() else { return relay.stop(status: .notSetUp) }
        relay.start(config: config, pairing: pairing)
    }

    func setAwayCalls(_ enabled: Bool) {
        if enabled && RelaySettings.config() == nil {
            setUpRelay()
        } else {
            RelaySettings.awayCallsOn = enabled
            applyRelaySettings()
        }
    }

    private func notify(_ message: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.runModal()
    }

    /// Asks for the relay address and access token. The token goes to the Keychain only.
    func setUpRelay() {
        // Plain frames, because NSAlert sizes its accessory view from its frame.
        let width: CGFloat = 280
        let address = NSTextField(string: RelaySettings.address)
        address.placeholderString = "relay.example.com"
        let token = NSSecureTextField(string: RelaySettings.loadToken() ?? "")
        token.placeholderString = "Paste the access token"
        for field in [address, token] {
            field.usesSingleLineMode = true
            field.lineBreakMode = .byTruncatingTail
            field.cell?.isScrollable = true
        }
        let addressLabel = NSTextField(labelWithString: "Relay address")
        let tokenLabel = NSTextField(labelWithString: "Access token")
        for label in [addressLabel, tokenLabel] {
            label.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
            label.textColor = .secondaryLabelColor
        }
        let stack = NSView(frame: NSRect(x: 0, y: 0, width: width, height: 104))
        // Laid out top to bottom (AppKit's y axis grows upwards).
        addressLabel.frame = NSRect(x: 0, y: 86, width: width, height: 16)
        address.frame = NSRect(x: 0, y: 60, width: width, height: 24)
        tokenLabel.frame = NSRect(x: 0, y: 34, width: width, height: 16)
        token.frame = NSRect(x: 0, y: 8, width: width, height: 24)
        [addressLabel, address, tokenLabel, token].forEach(stack.addSubview)
        address.nextKeyView = token
        token.nextKeyView = address

        let alert = NSAlert()
        alert.messageText = "Relay for away calls"
        alert.informativeText = "Enter your relay's address and the access token you set when you deployed it. The same two go into the iPhone app."
        alert.accessoryView = stack
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        alert.window.initialFirstResponder = address
        guard alert.runModal() == .alertFirstButtonReturn else { return applyRelaySettings() }

        do {
            let config = try RelayConfig(address: address.stringValue, token: token.stringValue)
            try RelaySettings.saveToken(config.token)
            RelaySettings.address = address.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            RelaySettings.awayCallsOn = true
        } catch let error as RelayConfigError {
            switch error {
            case .badToken: notify("Relay not saved: the token is 16 or more letters, digits, - _ . or ~")
            case .insecureAddress: notify("Relay not saved: the address must use wss:// (secure)")
            case .badAddress: notify("Relay not saved: check the address")
            }
        } catch {
            notify("Relay not saved (\(SafeError.summary(error)))")
        }
        applyRelaySettings()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshSharing()
    }

    /// Copies the code for pasting on the iPhone (Universal Clipboard, which goes through Apple's
    /// sync) and clears it from the clipboard after 60 s if it's still there.
    func copyCode() {
        guard let code = pairing?.code else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(code, forType: .string)
        // Convention honoured by clipboard managers: don't record this item.
        pasteboard.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        let change = pasteboard.changeCount
        copiedCodeChange = change
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) {
            if self.copiedCodeChange == change { self.clearCopiedCode() }
        }
        copied = true
    }

    /// Clears the pairing code from the clipboard, unless something else was copied since.
    private func clearCopiedCode() {
        if let copiedCodeChange, NSPasteboard.general.changeCount == copiedCodeChange {
            NSPasteboard.general.clearContents()
        }
        copiedCodeChange = nil
        copied = false
    }

    /// The new key takes effect in memory first, so revocation works even if saving it fails.
    func revoke() {
        guard let server else { return }
        let alert = NSAlert()
        alert.messageText = "Revoke pairing?"
        alert.informativeText = "This ends any current call and creates a new code. You’ll need to pair your iPhone again."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Revoke Pairing").hasDestructiveAction = true
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        clearCopiedCode()
        let key = PairingKey.generate()
        server.replacePairing(key)
        pairing = key
        applyRelaySettings() // the meeting ID follows the pairing key
        let message: String
        do {
            try PairingStore.replace(with: key)
            message = "Pairing revoked. Copy the new code to pair again."
        } catch {
            // The old key is still stored, so it would come back on the next launch.
            message = "Revoked until the helper quits, but saving the new key failed (\(SafeError.summary(error))). The old code may work again after a restart: revoke again then."
            server.reportProblem(message)
        }
        notify(message)
    }

    func applicationWillTerminate(_ notification: Notification) {
        clearCopiedCode()
        relay?.stop()
        server?.stopAndWait()
    }
}

// Read-only diagnostic for checking menu availability without starting a call.
if CommandLine.arguments.contains("--check-voice-menu") {
    let active = SkydiveKeys.runningSkydive.flatMap { SkydiveKeys.voiceActive($0) }
    let status = active.map { $0 ? "Stop Voice" : "Start Voice" } ?? "unavailable"
    AppDelegate.logger.notice("Skydive menu diagnostic: \(status, privacy: .public)")
    exit(active == nil ? 1 : 0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)

// A menu bar app shows no menu bar, but text fields still find ⌘X/⌘C/⌘V/⌘A/⌘Z through the main
// menu's key equivalents. Without this Edit menu, paste does nothing in the Set Up Relay dialog.
let mainMenu = NSMenu()
let appItem = NSMenuItem()
let appMenu = NSMenu(title: "Skydive Remote")
appMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
appMenu.addItem(withTitle: "Quit Skydive Remote", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
appItem.submenu = appMenu
mainMenu.addItem(appItem)
let editItem = NSMenuItem()
let editMenu = NSMenu(title: "Edit")
editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
editMenu.addItem(.separator())
editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
editItem.submenu = editMenu
mainMenu.addItem(editItem)
app.mainMenu = mainMenu

// Quit normally when asked to by `kill` or the install scripts, so a call ends cleanly.
signal(SIGTERM, SIG_IGN)
let terminationSignal = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
terminationSignal.setEventHandler { app.terminate(nil) }
terminationSignal.resume()

app.run()
