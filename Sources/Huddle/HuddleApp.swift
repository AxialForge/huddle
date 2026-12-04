import SwiftUI
import Combine

@main
struct HuddleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra("Huddle", systemImage: "square.grid.2x2") {
            MenuContent().environmentObject(delegate.store)
        }
        .commands {
            // The app menu while a Huddle window is open.
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { AppDelegate.shared.showSettings() }.keyboardShortcut(",")
                Button("Show Tutorial…") { AppDelegate.shared.showTutorial() }
            }
        }
    }
}

/// Copies settings saved under Huddle's old ID (local.huddle.app) to the current one, once.
enum SettingsMigration {
    static let oldID = "local.huddle.app"
    static func run() {
        let d = UserDefaults.standard
        guard Bundle.main.bundleIdentifier != oldID, !d.bool(forKey: "migratedFromLocalID") else { return }
        if let old = d.persistentDomain(forName: oldID) {
            for (k, v) in old where d.object(forKey: k) == nil && !k.hasPrefix("NS") { d.set(v, forKey: k) }
        }
        d.set(true, forKey: "migratedFromLocalID")
    }
}

/// Owns the data and the groups window, and answers huddle:// links from Dock tiles.
final class AppDelegate: NSObject, NSApplicationDelegate {
    static private(set) var shared: AppDelegate!
    let store: GroupStore = { SettingsMigration.run(); return GroupStore() }()
    private var window: NSWindow?
    private(set) lazy var dockWatcher = DockWatcher(store: store)
    private(set) lazy var desktopFolders = DesktopFolders(store: store)
    private var settingsWindow: NSWindow?
    private var appearanceWindow: NSWindow?
    private var tutorialWindow: NSWindow?
    private var hotKeys: HotKeys?
    private var watchers: Set<AnyCancellable> = []

    override init() {
        super.init()
        AppDelegate.shared = self
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        installURLHandler()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installURLHandler()
        dockWatcher.start()
        desktopFolders.start()
        setUpHotKeys()
        // Put back any Dock label the Dock replaced with the tile's file name (restarts the Dock only then).
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self else { return }
            DockTiles.fixStaleLabels(self.store.groups.filter { DockTiles.exists($0) })
        }
        // Coming back to Huddle closes the Finder windows it opened.
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.store.closeOpenedFinderWindows()
        }
        // Leaving Huddle shows redrawn Dock icons (one Dock restart, not one per edit).
        NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.store.flushDockRefresh()
        }
        // The menu bar icon can be hidden behind the notch, so always show the window on launch.
        showManager()
        // First launch: walk through the basics once.
        if !UserDefaults.standard.bool(forKey: "tutorialShown") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.showTutorial() }
        }
    }

    /// Double-clicking Huddle again (Finder, Launchpad, Spotlight) opens the groups window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showManager()
        return false
    }

    private func setUpHotKeys() {
        let keys = HotKeys { [weak self] index in
            guard let self, self.store.groups.indices.contains(index) else { return }
            self.dockWatcher.showShelfAtPointer(self.store.groups[index].id)
        }
        hotKeys = keys
        store.$groups.map(\.count).removeDuplicates()
            .combineLatest(store.$hotkeysEnabled)
            .sink { count, on in on ? keys.register(count: count) : keys.unregister() }
            .store(in: &watchers)
    }

    func showSettings() {
        if settingsWindow == nil {
            let host = NSHostingController(rootView: SettingsView().environmentObject(store))
            host.sizingOptions = []   // the window sets the size; the settings scroll inside it
            let w = NSWindow(contentViewController: host)
            w.title = "Huddle Settings"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            w.isReleasedWhenClosed = false
            w.contentMinSize = NSSize(width: 480, height: 320)
            // Fit the screen: as tall as there is room for, up to 760.
            let visible = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
            w.setContentSize(NSSize(width: 560, height: min(760, visible.height - 60)))
            w.center()
            w.setFrameAutosaveName("HuddleSettings")
            NotificationCenter.default.addObserver(self, selector: #selector(windowClosed(_:)),
                                                   name: NSWindow.willCloseNotification, object: w)
            settingsWindow = w
        }
        becomeRegularApp()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// The walkthrough. Marked as seen as soon as it's shown, so it only appears once by itself.
    func showTutorial() {
        UserDefaults.standard.set(true, forKey: "tutorialShown")
        tutorialWindow?.close()
        let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.title = "Huddle Tutorial"
        w.isReleasedWhenClosed = false
        w.contentViewController = NSHostingController(rootView: TutorialView(close: { [weak w] in w?.close() })
            .environmentObject(store))
        w.center()
        NotificationCenter.default.addObserver(self, selector: #selector(windowClosed(_:)),
                                               name: NSWindow.willCloseNotification, object: w)
        tutorialWindow = w
        becomeRegularApp()
        w.makeKeyAndOrderFront(nil)
    }

    /// The Folder Appearance window for one group's desktop folder.
    func showAppearance(_ id: UUID, focusName: Bool = false) {
        guard let g = store.group(id) else { return }
        if store.group(id)?.isOnDesktop != true { store.setOnDesktop(id, true) }
        appearanceWindow?.close()
        let w = NSWindow(contentViewController: NSHostingController(
            rootView: FolderAppearanceView(groupID: id, focusName: focusName).environmentObject(store)))
        w.title = "Folder Appearance: \(g.name)"
        w.styleMask = [.titled, .closable]
        w.isReleasedWhenClosed = false
        w.center()
        NotificationCenter.default.addObserver(self, selector: #selector(windowClosed(_:)),
                                               name: NSWindow.willCloseNotification, object: w)
        appearanceWindow = w
        becomeRegularApp()
        w.makeKeyAndOrderFront(nil)
    }

    private func installURLHandler() {
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(handleURL(_:reply:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    @objc private func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let url = URL(string: s) else { return }
        route(url)
    }

    /// huddle://open?group=ID, huddle://launchall?group=ID, huddle://add?group=ID&path=...
    func route(_ url: URL) {
        guard url.scheme == "huddle",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let gid = items.first(where: { $0.name == "group" })?.value.flatMap(UUID.init),
              let group = store.group(gid) else { return }
        switch url.host {
        case "open":
            showManager(gid)
        case "launchall":
            store.launchAll(group)
        case "add":
            let paths = items.filter { $0.name == "path" }.compactMap(\.value)
            store.addApps(paths.map { URL(fileURLWithPath: $0) }, to: gid)
            showManager(gid)
        default:
            break
        }
    }

    func showManager(_ id: UUID? = nil) {
        if let id { store.selection = id }
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 780, height: 540),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable],
                             backing: .buffered, defer: false)
            w.title = "Huddle"
            w.isReleasedWhenClosed = false
            w.contentViewController = NSHostingController(
                rootView: ManagerView().environmentObject(store).frame(minWidth: 760, minHeight: 520))
            w.center()
            w.setFrameAutosaveName("HuddleManager")
            NotificationCenter.default.addObserver(self, selector: #selector(windowClosed(_:)),
                                                   name: NSWindow.willCloseNotification, object: w)
            window = w
        }
        becomeRegularApp()
        window?.makeKeyAndOrderFront(nil)
    }

    /// While a Huddle window is open it shows in the Dock and ⌘-Tab like a normal app;
    /// when the last one closes it goes back to living only in the menu bar.
    private func becomeRegularApp() {
        if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func windowClosed(_ note: Notification) {
        DispatchQueue.main.async {
            let open = [self.window, self.settingsWindow, self.appearanceWindow, self.tutorialWindow].contains { $0?.isVisible == true }
            if !open { NSApp.setActivationPolicy(.accessory); self.store.flushDockRefresh() }
        }
    }
}

/// The menu that drops down from the menu bar icon.
struct MenuContent: View {
    @EnvironmentObject var store: GroupStore

    var body: some View {
        ForEach(store.groups) { group in
            Menu(group.name) {
                ForEach(group.apps) { app in
                    Button(app.name) { store.launch(app) }
                        .disabled(app.isMissing)
                }
                if !group.apps.isEmpty { Divider() }
                Button("Launch All") { store.launchAll(group) }
                    .disabled(group.apps.isEmpty)
                Button("Quit All") { store.quitAll(group) }
                    .disabled(group.apps.isEmpty)
                Divider()
                Button("Open Group…") { AppDelegate.shared.showManager(group.id) }
            }
        }
        if !store.groups.isEmpty { Divider() }
        Button("New Group…") { AppDelegate.shared.showManager(store.addGroup()) }
        Divider()
        if !store.accessibilityTrusted {
            Button("Allow Accessibility for Hover…") {
                DockWatcher.requestPermission()
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            }
        }
        Divider()
        Button("Manage Groups…") { AppDelegate.shared.showManager() }
        Button("Show Tutorial…") { AppDelegate.shared.showTutorial() }
        Button("Settings…") { AppDelegate.shared.showSettings() }
            .keyboardShortcut(",")
        Divider()
        Button("Quit Huddle") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
