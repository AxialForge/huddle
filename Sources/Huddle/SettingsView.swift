import SwiftUI
import Combine
import ServiceManagement

/// Huddle's public pages, shown in Settings → About.
enum AppLinks {
    static let website = URL(string: "https://axialforge.github.io/huddle/")!
    static let releases = URL(string: "https://axialforge.github.io/huddle/releases.html")!
    static let source = URL(string: "https://github.com/AxialForge/huddle")!
    static let issues = URL(string: "https://github.com/AxialForge/huddle/issues")!
}

/// Checks and requests the permissions Huddle uses.
enum Permissions {
    enum State { case granted, denied, notAsked }

    static var accessibility: State { AXIsProcessTrusted() ? .granted : .notAsked }

    static var login: State { SMAppService.mainApp.status == .enabled ? .granted : .notAsked }

    /// Asks for Accessibility, turns on open at login, and opens System Settings if
    /// Accessibility still needs switching on. Used by Settings and the tutorial.
    static func setUpAll() {
        if !AXIsProcessTrusted() { DockWatcher.requestPermission() }
        if SMAppService.mainApp.status != .enabled { try? SMAppService.mainApp.register() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if !AXIsProcessTrusted() { openPrivacySettings() }
        }
    }

    static func openPrivacySettings(_ pane: String = "Privacy_Accessibility") {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: GroupStore
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @State private var settingUp = false
    private let refresh = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                permissionRow("Accessibility", detail: "Lets Huddle see the Dock (hover shelf, drop panel, right-click card) and close the Finder windows it opened.",
                              state: store.accessibilityTrusted ? .granted : .notAsked) {
                    DockWatcher.requestPermission(); Permissions.openPrivacySettings()
                }
                permissionRow("Open at login", detail: "Starts Huddle when you log in, so your Dock groups always work.",
                              state: openAtLogin ? .granted : .notAsked) {
                    openAtLogin = true
                }
                HStack {
                    Button {
                        setUpAll()
                    } label: {
                        Label(settingUp ? "Setting Up…" : "Set Up All Permissions", systemImage: "checkmark.shield")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(settingUp)
                    Spacer()
                    Button("Open Privacy & Security") { Permissions.openPrivacySettings() }
                }
            } header: {
                Text("Permissions")
            } footer: {
                Text("macOS shows its own prompts. For Accessibility, switch Huddle on in the list that opens.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("General") {
                Toggle("Open Huddle at login", isOn: $openAtLogin)
                    .onChange(of: openAtLogin) { _, on in setLogin(on) }
                if let loginError { Text(loginError).font(.caption).foregroundStyle(.red) }
                Toggle("Shortcuts ⌃⌥1 to ⌃⌥9 open each group's shelf", isOn: $store.hotkeysEnabled)
                Toggle("Close Finder windows Huddle opened when you return", isOn: $store.closeFinderWindows)
            }

            Section("Dock") {
                Toggle("Tiles match the macOS icon style (Default, Dark, Clear, Tinted)", isOn: $store.tilesMatchTheme)
                Toggle("Hover shelf above group tiles", isOn: $store.hoverEnabled)
                Toggle("Drop panel while dragging apps toward the Dock", isOn: $store.dropPanelEnabled)
                Toggle("Card beside the Dock's right-click menu", isOn: $store.dockMenuCardEnabled)
                Toggle("Ask when an app is added to the Dock", isOn: $store.askOnDockAdd)
                if !store.dismissedSuggestions.isEmpty {
                    Button("Show Hidden Suggestions") { store.dismissedSuggestions = [] }
                }
            }

            Section("Desktop") {
                Toggle("Show groups on the desktop", isOn: $store.desktopEnabled)
                Text("Turn on Show on Desktop for a group in the Groups window. Drag folders to move them; Huddle remembers where they sit.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Help") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tutorial")
                        Text("A short walkthrough of groups, the Dock and desktop folders.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Show Tutorial…") { AppDelegate.shared.showTutorial() }
                }
            }

            BatterySection(energy: store.energy, saver: $store.batterySaver)

            Section("About") {
                HStack(spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 44, height: 44)
                    VStack(alignment: .leading) {
                        Text("Huddle").font(.headline)
                        Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Visit Website") { NSWorkspace.shared.open(AppLinks.website) }
                        .help(AppLinks.website.absoluteString)
                }
                HStack(spacing: 16) {
                    Link("Releases and updates", destination: AppLinks.releases)
                    Link("Source code on GitHub", destination: AppLinks.source)
                    Link("Report a problem", destination: AppLinks.issues)
                    Spacer()
                }
                .font(.callout)
                HStack {
                    Text("Groups are saved in Application Support/Huddle.").foregroundStyle(.secondary)
                    Spacer()
                    Button("Show in Finder") { store.revealInFinder(store.fileURL) }
                }
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 480, idealWidth: 560, maxWidth: .infinity, minHeight: 320, maxHeight: .infinity)
        .defaultScrollAnchor(.top)
        .onReceive(refresh) { _ in
            store.accessibilityTrusted = AXIsProcessTrusted()
            let login = SMAppService.mainApp.status == .enabled
            if openAtLogin != login { openAtLogin = login }
        }
    }

    private func permissionRow(_ title: String, detail: String, state: Permissions.State, fix: @escaping () -> Void) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: state == .granted ? "checkmark.circle.fill" : state == .denied ? "xmark.circle.fill" : "circle.dashed")
                .foregroundStyle(state == .granted ? .green : state == .denied ? .red : .orange)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if state != .granted {
                Button(state == .denied ? "Open Settings" : "Allow", action: fix)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Asks for everything in one go: Accessibility, Finder control and open at login.
    private func setUpAll() {
        settingUp = true
        Permissions.setUpAll()
        openAtLogin = SMAppService.mainApp.status == .enabled
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { settingUp = false }
    }

    private func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
            openAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

/// Shows how much energy Huddle uses, measured from its own process counters.
private struct BatterySection: View {
    @ObservedObject var energy: EnergyMonitor
    @Binding var saver: Bool

    var body: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: energy.onBattery ? "battery.75percent" : "powerplug")
                    .font(.title2).foregroundStyle(color).frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Energy use: \(energy.rating.rawValue)").font(.headline)
                    Text("About \(format(energy.averageMilliwatts)) mW on average over \(energy.windowText). \(energy.onBattery ? "On battery." : "Plugged in.")")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { energy.sample() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).help("Measure now")
            }
            LabeledContent("Energy since launch", value: "\(format(energy.sinceLaunchJ)) J")
            LabeledContent("Processor time since launch", value: "\(format(energy.cpuSeconds)) s")
            LabeledContent("Wake-ups", value: "\(Int(energy.wakeupsPerMinute.rounded())) a minute")
            Toggle("Save power on battery (check the Dock less often)", isOn: $saver)
        } header: {
            Text("Battery")
        } footer: {
            Text("Measured by macOS for Huddle only. For comparison, a busy web page can use several thousand mW.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var color: Color {
        switch energy.rating { case .veryLow, .low: .green; case .moderate: .orange; case .high: .red }
    }

    private func format(_ v: Double) -> String {
        v < 10 ? String(format: "%.2f", v) : String(format: "%.0f", v)
    }
}
