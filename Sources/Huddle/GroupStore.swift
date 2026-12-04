import AppKit
import SwiftUI

/// Holds every group and saves them to ~/Library/Application Support/Huddle/groups.json.
final class GroupStore: ObservableObject {
    @Published var groups: [HuddleGroup] = [] {
        didSet { save(); scheduleTileRebuild(old: oldValue) }
    }
    @Published var selection: UUID?
    /// Bumped whenever a Dock tile is made, removed or added, so views refresh.
    @Published var tileRevision = 0
    @Published var tileError: String?
    private var rebuildWork: DispatchWorkItem?
    private var pendingRebuild: Set<UUID> = []
    /// Groups whose Dock icon was redrawn; the Dock is refreshed once when you leave Huddle.
    private var pendingDockRefresh: Set<UUID> = []

    // MARK: Settings (stage 3)
    @Published var accessibilityTrusted = false
    @Published var hoverEnabled = GroupStore.setting("hoverEnabled") { didSet { UserDefaults.standard.set(hoverEnabled, forKey: "hoverEnabled") } }
    @Published var dropPanelEnabled = GroupStore.setting("dropPanelEnabled") { didSet { UserDefaults.standard.set(dropPanelEnabled, forKey: "dropPanelEnabled") } }
    @Published var askOnDockAdd = GroupStore.setting("askOnDockAdd") { didSet { UserDefaults.standard.set(askOnDockAdd, forKey: "askOnDockAdd") } }
    @Published var dockMenuCardEnabled = GroupStore.setting("dockMenuCardEnabled") { didSet { UserDefaults.standard.set(dockMenuCardEnabled, forKey: "dockMenuCardEnabled") } }
    @Published var hotkeysEnabled = GroupStore.setting("hotkeysEnabled") { didSet { UserDefaults.standard.set(hotkeysEnabled, forKey: "hotkeysEnabled") } }
    /// Dock tiles follow the system icon style (Default, Dark, Clear, Tinted).
    @Published var tilesMatchTheme = !UserDefaults.standard.bool(forKey: "tilesIgnoreTheme") {
        didSet { UserDefaults.standard.set(!tilesMatchTheme, forKey: "tilesIgnoreTheme"); AppDelegate.shared?.dockWatcher.checkTheme() }
    }
    @Published var closeFinderWindows = GroupStore.setting("closeFinderWindows") { didSet { UserDefaults.standard.set(closeFinderWindows, forKey: "closeFinderWindows") } }
    /// Folders Huddle opened in Finder; closed again when you come back to Huddle.
    private(set) var openedFinderFolders: Set<String> = []
    let catalog = AppCatalog()
    let energy = EnergyMonitor()
    /// Master switch for desktop folders (each group also has its own Show on Desktop).
    @Published var desktopEnabled = GroupStore.setting("desktopEnabled") { didSet { UserDefaults.standard.set(desktopEnabled, forKey: "desktopEnabled") } }
    /// On battery, background checks run every 15 seconds instead of every 3.
    @Published var batterySaver = GroupStore.setting("batterySaver") { didSet { UserDefaults.standard.set(batterySaver, forKey: "batterySaver") } }
    @Published var dismissedSuggestions = Set(UserDefaults.standard.stringArray(forKey: "dismissedSuggestions") ?? []) {
        didSet { UserDefaults.standard.set(Array(dismissedSuggestions), forKey: "dismissedSuggestions") }
    }
    private static func setting(_ key: String) -> Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }

    private struct FileFormat: Codable { var groups: [HuddleGroup] }
    let fileURL: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Huddle", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("groups.json")
        load()
    }

    // MARK: Saving

    private func load() {
        let data = try? Data(contentsOf: fileURL)
        if let data, let file = try? JSONDecoder().decode(FileFormat.self, from: data) {
            groups = file.groups
        } else {
            // Keep an unreadable file instead of saving the sample group over it.
            if data != nil {
                let stamp = Int(Date().timeIntervalSince1970)
                try? FileManager.default.copyItem(at: fileURL, to: fileURL.deletingLastPathComponent()
                    .appendingPathComponent("groups-unreadable-\(stamp).json"))
            }
            groups = [sampleGroup()]
        }
        selection = groups.first?.id
    }

    private func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(FileFormat(groups: groups)) else { return }
        try? data.write(to: fileURL, options: .atomic)
        removeUnusedImages()
    }

    /// Deletes copied folder images that no group uses any more (after Remove, Reset or deleting a group).
    private func removeUnusedImages() {
        let dir = DesktopFolder.iconsFolder
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return }
        let used = Set(groups.compactMap { $0.desktop?.imageFile })
        for f in files where !used.contains(f) && !f.hasPrefix(".") {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent(f))
        }
    }

    private func sampleGroup() -> HuddleGroup {
        let paths = ["/System/Applications/Notes.app", "/System/Applications/Calendar.app",
                     "/System/Applications/Reminders.app", "/Applications/Safari.app"]
        let apps = paths.compactMap { p -> AppRef? in
            FileManager.default.fileExists(atPath: p) ? AppRef(url: URL(fileURLWithPath: p)) : nil
        }
        return HuddleGroup(name: "Daily", apps: apps)
    }

    // MARK: Groups

    @discardableResult
    func addGroup() -> UUID {
        var name = "New Group"
        var n = 2
        while groups.contains(where: { $0.name == name }) { name = "New Group \(n)"; n += 1 }
        let g = HuddleGroup(name: name, colorHex: groupPalette[groups.count % groupPalette.count])
        groups.append(g)
        selection = g.id
        return g.id
    }

    /// Makes a group from a suggestion and selects it.
    func createGroup(from s: AppCatalog.Suggestion) {
        var g = HuddleGroup(name: s.kind.rawValue, colorHex: s.kind.colorHex)
        g.apps = s.apps.compactMap { AppRef(url: $0.url) }
        groups.append(g)
        selection = g.id
    }

    func setOnDesktop(_ id: UUID, _ on: Bool) {
        guard let i = groups.firstIndex(where: { $0.id == id }) else { return }
        if on {
            if groups[i].desktop == nil { groups[i].desktop = DesktopFolder() } else { groups[i].desktop?.hidden = nil }
        } else {
            groups[i].desktop?.hidden = true
        }
    }

    /// Changes a group's desktop appearance (only for groups on the desktop).
    func updateDesktop(_ id: UUID, _ change: (inout DesktopFolder) -> Void) {
        guard let i = groups.firstIndex(where: { $0.id == id }), var d = groups[i].desktop else { return }
        change(&d)
        groups[i].desktop = d
    }

    /// Picks an image and copies it into Huddle's folder, so moving the original is fine.
    func chooseFolderImage(_ id: UUID) {
        let panel = NSOpenPanel()
        panel.title = "Choose a Folder Image"
        panel.allowedContentTypes = [.image]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let src = panel.url, NSImage(contentsOf: src) != nil else {
            if group(id)?.desktop?.imageFile == nil { updateDesktop(id) { $0.icon = .apps } }
            return
        }
        let dir = DesktopFolder.iconsFolder
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = "\(id.uuidString)-\(Int(Date().timeIntervalSince1970)).\(src.pathExtension.lowercased())"
        do {
            try FileManager.default.copyItem(at: src, to: dir.appendingPathComponent(name))
            if let old = group(id)?.desktop?.imageFile { try? FileManager.default.removeItem(at: dir.appendingPathComponent(old)) }
            updateDesktop(id) { $0.imageFile = name; $0.icon = .image }
        } catch { NSSound.beep() }
    }

    func setDesktopPosition(_ id: UUID, screen: String, origin: CGPoint) {
        guard let i = groups.firstIndex(where: { $0.id == id }), groups[i].desktop != nil else { return }
        // Remember only the display it was last dragged to, so it doesn't jump back to an older one.
        groups[i].desktop?.positions = [screen: origin]
    }

    func dismissSuggestion(_ name: String) { dismissedSuggestions.insert(name) }

    func deleteGroup(_ id: UUID) {
        if selection == id { selection = nil }
        if let g = group(id) {
            if DockTiles.isInDock(g) { DockTiles.removeFromDock(g) }
            DockTiles.remove(g)
            tileRevision += 1
        }
        groups.removeAll { $0.id == id }
        selection = selection ?? groups.first?.id
    }

    func group(_ id: UUID) -> HuddleGroup? { groups.first { $0.id == id } }

    /// A binding that finds the group by id each time, so it never writes into the wrong group
    /// (or out of range) after the list changes.
    func binding(_ id: UUID, fallback: HuddleGroup) -> Binding<HuddleGroup> {
        Binding(get: { [weak self] in self?.group(id) ?? fallback },
                set: { [weak self] new in
                    guard let self, let j = self.groups.firstIndex(where: { $0.id == id }) else { return }
                    self.groups[j] = new
                })
    }

    // MARK: Dock tiles

    func createTile(_ id: UUID) {
        guard let g = group(id) else { return }
        do { try DockTiles.build(g); tileError = nil } catch { tileError = error.localizedDescription }
        if DockTiles.isInDock(g) { pendingDockRefresh.insert(id) }
        tileRevision += 1
    }

    /// Replaces the Dock entries of redrawn tiles so the Dock shows the new icons (one restart).
    func flushDockRefresh() {
        let gs = pendingDockRefresh.compactMap(group).filter(DockTiles.isInDock)
        pendingDockRefresh = []
        if !gs.isEmpty { DockTiles.refreshInDock(gs) }
    }

    func removeTile(_ id: UUID) {
        guard let g = group(id) else { return }
        if DockTiles.isInDock(g) { DockTiles.removeFromDock(g) }
        DockTiles.remove(g)
        tileRevision += 1
    }

    /// Rebuilds every existing tile, e.g. after the system icon style changes.
    func rebuildAllTiles() {
        for g in groups where DockTiles.exists(g) {
            try? DockTiles.build(g)
            if DockTiles.isInDock(g) { pendingDockRefresh.insert(g.id) }
        }
        tileRevision += 1
        flushDockRefresh()   // theme changed: show it right away
    }

    /// Updates the name the Dock shows for a tile. Called when you finish editing a name,
    /// because it restarts the Dock.
    func syncDockLabel(_ id: UUID) {
        guard let g = group(id), DockTiles.isInDock(g) else { return }
        if pendingDockRefresh.contains(id) { flushDockRefresh() }   // writes the label and the new icon
        else { DockTiles.updateDockLabel(g) }
    }

    func addTileToDock(_ id: UUID) {
        guard let g = group(id) else { return }
        if !DockTiles.exists(g) { createTile(id) }
        do { try DockTiles.addToDock(g); tileError = nil } catch { tileError = error.localizedDescription }
        // The Dock takes a moment to restart before it reports the new tile.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.tileRevision += 1 }
    }

    func revealTile(_ id: UUID) {
        guard let g = group(id) else { return }
        revealInFinder(DockTiles.url(for: g))
    }

    // MARK: Finder windows

    func revealInFinder(_ url: URL) {
        openedFinderFolders.insert(url.deletingLastPathComponent().standardizedFileURL.path)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// Closes the Finder windows Huddle opened, by pressing their close buttons through
    /// Accessibility (the same permission the hover shelf uses).
    func closeOpenedFinderWindows() {
        guard closeFinderWindows, !openedFinderFolders.isEmpty, AXIsProcessTrusted(),
              let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first
        else { return }
        let folders = openedFinderFolders
        openedFinderFolders = []
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let app = AXUIElementCreateApplication(finder.processIdentifier)
            var value: AnyObject?
            guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
                  let windows = value as? [AXUIElement] else { return }
            for w in windows {
                var doc: AnyObject?, title: AnyObject?
                AXUIElementCopyAttributeValue(w, kAXDocumentAttribute as CFString, &doc)
                AXUIElementCopyAttributeValue(w, kAXTitleAttribute as CFString, &title)
                let path = (doc as? String).flatMap(URL.init(string:))?.standardizedFileURL.path
                let matches = path.map(folders.contains)
                    ?? folders.contains { URL(fileURLWithPath: $0).lastPathComponent == (title as? String) }
                guard matches else { continue }
                var close: AnyObject?
                if AXUIElementCopyAttributeValue(w, kAXCloseButtonAttribute as CFString, &close) == .success,
                   let button = close {
                    AXUIElementPerformAction(button as! AXUIElement, kAXPressAction as CFString)
                }
            }
        }
    }

    /// When a group with a tile changes name, colour or apps, rebuild its tile shortly after.
    private func scheduleTileRebuild(old: [HuddleGroup]) {
        let changed = groups.filter { g in
            guard DockTiles.exists(g), let o = old.first(where: { $0.id == g.id }) else { return false }
            return o.name != g.name || o.colorHex != g.colorHex || o.apps != g.apps
        }
        guard !changed.isEmpty else { return }
        rebuildWork?.cancel()
        pendingRebuild.formUnion(changed.map(\.id))
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let ids = self.pendingRebuild
            self.pendingRebuild = []
            ids.forEach { self.createTile($0) }
        }
        rebuildWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    // MARK: Apps

    func addApps(_ urls: [URL], to groupID: UUID) {
        guard let i = groups.firstIndex(where: { $0.id == groupID }) else { return }
        for url in urls {
            guard let ref = AppRef(url: url),
                  !groups[i].apps.contains(where: { $0.id == ref.id }) else { continue }
            groups[i].apps.append(ref)
        }
    }

    /// Points a missing app at its new location.
    func locate(_ app: AppRef, in groupID: UUID) {
        guard let gi = groups.firstIndex(where: { $0.id == groupID }),
              let ai = groups[gi].apps.firstIndex(of: app) else { return }
        let panel = NSOpenPanel()
        panel.title = "Locate \(app.name)"
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url, let ref = AppRef(url: url) {
            groups[gi].apps[ai] = ref
        }
    }

    func launch(_ app: AppRef) {
        guard let url = app.resolvedURL else { NSSound.beep(); return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    func launchAll(_ group: HuddleGroup) {
        group.apps.forEach(launch)
    }

    func quitAll(_ group: HuddleGroup) {
        let ids = Set(group.apps.compactMap(\.bundleID))
        NSWorkspace.shared.runningApplications
            .filter { ids.contains($0.bundleIdentifier ?? "") }
            .forEach { $0.terminate() }
    }

    /// Opens a Finder-style picker starting in /Applications.
    func pickApps(for groupID: UUID) {
        let panel = NSOpenPanel()
        panel.title = "Add Apps to Group"
        panel.prompt = "Add"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK { addApps(panel.urls, to: groupID) }
    }
}
