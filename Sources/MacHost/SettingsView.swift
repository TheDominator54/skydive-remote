import ServiceManagement
import SwiftUI

struct StatusHeader: View {
    @ObservedObject var host: AppDelegate

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text("Skydive Remote").font(.headline)
                HStack(spacing: 5) {
                    Circle().fill(host.available ? Color.green : .orange).frame(width: 7, height: 7)
                    Text(host.connection).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .help(host.connection)
    }
}

struct SettingsView: View {
    @ObservedObject var host: AppDelegate
    @StateObject private var model = Model()

    private final class Model: ObservableObject {
        @Published var login = SMAppService.mainApp.status
        @Published var loginError: String?
        @Published var switchInput = InputSwitcher.isEnabled
        @Published var launchSkydive = SkydiveLauncher.isEnabled
    }

    var body: some View {
        TabView {
            general.tabItem { Label("General", systemImage: "gearshape") }
            SetupView(host: host).tabItem { Label("Mac Setup", systemImage: "checklist") }
        }
        .padding(16)
        .frame(width: 510, height: 548)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            model.login = SMAppService.mainApp.status
            if model.login == .enabled { model.loginError = nil }
        }
    }

    private var general: some View {
        Form {
            Section {
                Toggle("Start at Login", isOn: Binding(
                    get: { model.login == .enabled || model.login == .requiresApproval },
                    set: setLogin
                ))
                if model.login == .requiresApproval || model.loginError != nil {
                    Text(model.loginError ?? "Allow Skydive Remote in Login Items to finish setup.")
                        .foregroundStyle(.secondary)
                    Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
            Section("Calls") {
                Toggle(isOn: $model.switchInput) {
                    Text("Switch Input During Calls")
                    Text("Use Phone Mic, then restore your previous input.")
                }
                .onChange(of: model.switchInput) { host.setInputSwitching(model.switchInput) }
                Toggle("Open and Close Skydive with Calls", isOn: $model.launchSkydive)
                    .onChange(of: model.launchSkydive) { SkydiveLauncher.isEnabled = model.launchSkydive }
            }
            Section("Away Calls") {
                Toggle("Use Relay", isOn: Binding(get: { host.awayCalls }, set: host.setAwayCalls))
                LabeledContent {
                    Button("Set Up Relay…", action: host.setUpRelay)
                } label: {
                    Text(host.awayCalls ? host.relayStatus.menuText : "Use a relay to connect away from home.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            Section("iPhone Pairing") {
                HStack {
                    Button("Show QR Code…", action: host.showQR).disabled(host.connected)
                    Button("Copy Pairing Code", action: host.copyCode)
                    Spacer()
                    Button("Revoke Pairing…", role: .destructive, action: host.revoke)
                }
                .disabled(!host.available)
                if host.copied {
                    Text("Copied. The code clears from the clipboard after 60 seconds.").font(.callout)
                }
            }
        }
        .toggleStyle(.switch)
        .formStyle(.grouped)
    }

    private func setLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        model.loginError = nil
        do {
            if enabled { try service.register() } else { try service.unregister() }
        } catch {
            model.loginError = error.localizedDescription
        }
        model.login = service.status
    }
}

private struct SetupView: View {
    @ObservedObject var host: AppDelegate
    @StateObject private var model = Model()

    private final class Model: ObservableObject {
        @Published var screen = false
        @Published var access = false
        @Published var mic = false
        @Published var installed = false
        @Published var testing = false
        @Published var testResult = ""
        @Published var diagnostics: [String] = []
    }

    var body: some View {
        Form {
            Section("This Mac") {
                Text(host.connection).textSelection(.enabled)
                check("Screen & System Audio Recording", model.screen, pane: "ScreenCapture")
                check("Accessibility", model.access, pane: "Accessibility")
                check("Phone Mic", model.mic)
                check("Skydive", model.installed)
                if !model.screen { Text("Reopen Skydive Remote after granting screen recording access.") }
                if !model.mic { Text("Run make install-mac to install Phone Mic.") }
                if !model.installed { Text("Open Skydive in ChatGPT to install it.") }
            }
            Section("Audio") {
                Button(model.testing ? "Testing…" : "Test Phone Mic") {
                    model.testing = true
                    model.testResult = ""
                    host.testAudio { result in
                        DispatchQueue.main.async {
                            model.testing = false
                            model.testResult = result
                            refresh()
                        }
                    }
                }
                .disabled(model.testing || host.connected || !model.mic)
                if !model.testResult.isEmpty { Text(model.testResult) }
            }
            Section("Diagnostics") {
                ForEach(model.diagnostics.indices, id: \.self) { index in
                    Text(model.diagnostics[index]).font(.callout).monospacedDigit().textSelection(.enabled)
                }
                Button("Refresh", action: refresh)
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: refresh)
        .onChange(of: host.connection) { refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in refresh() }
    }

    private func refresh() {
        model.screen = CGPreflightScreenCaptureAccess()
        model.access = AXIsProcessTrusted()
        model.mic = AudioDevices.find(named: PhoneMicOutput.deviceName) != nil
        model.installed = Bundle(url: SkydiveKeys.appURL)?.bundleIdentifier == SkydiveKeys.skydiveBundleID
        model.diagnostics = host.diagnostics()
    }

    private func check(_ title: String, _ ready: Bool, pane: String? = nil) -> some View {
        HStack {
            Image(systemName: ready ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(ready ? Color.green : .orange)
                .accessibilityLabel(ready ? "Ready" : "Needs attention")
            Text(title)
            Spacer()
            if !ready, let pane {
                Button("Allow…") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(pane)")!)
                }
            }
        }
    }
}
