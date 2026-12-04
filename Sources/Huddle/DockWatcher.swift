import AppKit
import ApplicationServices

/// Reads the Dock through the Accessibility API and follows the pointer to drive
/// the hover shelf and the drop panel. Also notices apps added to the Dock.
final class DockWatcher: NSObject {
    struct Item {
        var title: String
        var path: String?      // file path of the app or tile
        var frame: CGRect      // screen coordinates, origin bottom-left
        var badge: String?     // red badge text, if any
    }

    let store: GroupStore
    let shelf: ShelfController
    let drop: DropController
    let ask: AskController

    private(set) var items: [Item] = []
    private var listFrame: CGRect = .zero
    private var lastRefresh = Date.distantPast
    private var lastEvent = Date.distantPast
    private var monitors: [Any] = []
    private var hoverWork: DispatchWorkItem?
    private var hideWork: DispatchWorkItem?
    private var dragChangeCount = -1
    private var dragApps: [URL]?
    private var knownDockPaths: Set<String> = []
    private var tick: Timer?

    init(store: GroupStore) {
        self.store = store
        shelf = ShelfController(store: store)
        drop = DropController(store: store)
        ask = AskController(store: store)
        super.init()
    }

    // MARK: Permission

    static var trusted: Bool { AXIsProcessTrusted() }

    static func requestPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    // MARK: Start

    func start() {
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseDown, .leftMouseUp, .rightMouseDown]
        if let g = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] e in self?.handle(e) }) {
            monitors.append(g)
        }
        // Events over Huddle's own panels don't reach the global monitor.
        if let l = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] e in self?.handle(e); return e }) {
            monitors.append(l)
        }
        knownDockPaths = Self.persistentDockPaths()
        checkTheme()
        store.accessibilityTrusted = Self.trusted
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(checkTheme),
                                                            name: NSNotification.Name("AppleInterfaceThemeChangedNotification"), object: nil)
        tick = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.slowTick() }

        if !Self.trusted && !UserDefaults.standard.bool(forKey: "askedAccessibility") {
            UserDefaults.standard.set(true, forKey: "askedAccessibility")
            Self.requestPermission()
        }
    }

    private var tickCount = 0
    private func slowTick() {
        tickCount += 1
        if store.batterySaver, store.energy.onBattery, tickCount % 5 != 0 { return }
        let t = Self.trusted
        if store.accessibilityTrusted != t { store.accessibilityTrusted = t }
        checkTheme()
        checkForNewDockApps()
    }

    // MARK: Icon theme

    /// The style the tiles were last drawn in. Kept between launches so tiles made by an
    /// older version, or while Huddle was closed, get redrawn.
    private var themeSignature: String {
        get { UserDefaults.standard.string(forKey: "tileThemeSignature") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "tileThemeSignature") }
    }

    /// Redraws the Dock tiles when you switch icon style or Light/Dark in System Settings.
    @objc func checkTheme() {
        let sig = store.tilesMatchTheme ? TileTheme.current().signature : "fixed"
        guard sig != themeSignature else { return }
        themeSignature = sig
        store.rebuildAllTiles()
    }

    // MARK: Events

    private func handle(_ e: NSEvent) {
        switch e.type {
        case .rightMouseDown:
            handleDockRightClick()
        case .leftMouseDown where e.modifierFlags.contains(.control):
            handleDockRightClick()
            dragChangeCount = NSPasteboard(name: .drag).changeCount
            dragApps = nil
        case .leftMouseDown:
            dragChangeCount = NSPasteboard(name: .drag).changeCount
            dragApps = nil
        case .leftMouseUp:
            if drop.isVisible {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.drop.hide() }
            }
        case .leftMouseDragged:
            guard throttle() else { return }
            handleDrag()
        case .mouseMoved:
            guard throttle() else { return }
            handleHover()
        default:
            break
        }
    }

    private func throttle() -> Bool {
        let now = Date()
        guard now.timeIntervalSince(lastEvent) > 1.0 / 40 else { return false }
        lastEvent = now
        return true
    }

    // MARK: Hover shelf

    private func handleHover() {
        guard store.hoverEnabled, store.accessibilityTrusted else { shelf.hide(); return }
        let p = NSEvent.mouseLocation

        if shelf.isVisible, shelf.frame.insetBy(dx: -8, dy: -8).contains(p) {
            cancelHide()
            return
        }
        refreshIfNeeded(near: p)
        guard let (gid, tile) = groupTile(at: p) else {
            hoverWork?.cancel(); hoverWork = nil
            scheduleHide()
            return
        }
        cancelHide()
        if shelf.isVisible && shelf.groupID == gid { return }
        hoverWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let (g2, t2) = self.groupTile(at: NSEvent.mouseLocation), g2 == gid else { return }
            self.shelf.show(groupID: gid, tile: t2, orientation: Self.orientation, badges: self.badgeInfo())
        }
        hoverWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (shelf.isVisible ? 0.05 : 0.15), execute: work)
        _ = tile
    }

    private func scheduleHide() {
        guard shelf.isVisible, hideWork == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.hideWork = nil
            let p = NSEvent.mouseLocation
            if self.shelf.frame.insetBy(dx: -8, dy: -8).contains(p) || self.groupTile(at: p) != nil { return }
            self.shelf.hide()
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    private func cancelHide() {
        hideWork?.cancel()
        hideWork = nil
    }

    /// Which group tile, if any, is under the point.
    private func groupTile(at p: CGPoint) -> (UUID, CGRect)? {
        guard listFrame.insetBy(dx: -4, dy: -4).contains(p) else { return nil }
        guard let item = items.first(where: { $0.frame.contains(p) }), let path = item.path else { return nil }
        let target = URL(fileURLWithPath: path).standardizedFileURL.path
        guard let g = store.groups.first(where: { DockTiles.url(for: $0).standardizedFileURL.path == target })
        else { return nil }
        return (g.id, item.frame)
    }

    /// Badge text and running state for each app path, read from the Dock.
    private func badgeInfo() -> [String: String] {
        var out: [String: String] = [:]
        for i in items { if let path = i.path, let b = i.badge, !b.isEmpty { out[URL(fileURLWithPath: path).standardizedFileURL.path] = b } }
        return out
    }

    // MARK: Right-click card

    /// A right-click on an app in the Dock shows Huddle's card beside the Dock's own menu.
    private func handleDockRightClick() {
        guard store.dockMenuCardEnabled, store.accessibilityTrusted else { return }
        let p = NSEvent.mouseLocation
        refresh()
        guard listFrame.contains(p), groupTile(at: p) == nil,
              let item = items.first(where: { $0.frame.contains(p) }),
              let path = item.path, path.hasSuffix(".app"),
              let ref = AppRef(url: URL(fileURLWithPath: path)) else { return }
        shelf.hide()
        ask.showCard(app: ref, item: item.frame, orientation: Self.orientation)
    }

    /// Shows a group's shelf centred on the pointer (used by hotkeys).
    func showShelfAtPointer(_ groupID: UUID) {
        let p = NSEvent.mouseLocation
        shelf.show(groupID: groupID, tile: CGRect(x: p.x, y: p.y, width: 0, height: 0),
                   orientation: "center", badges: badgeInfo())
    }

    // MARK: Drop panel

    private func handleDrag() {
        guard store.dropPanelEnabled, store.accessibilityTrusted else { return }
        let pb = NSPasteboard(name: .drag)
        // The drag pasteboard keeps old contents, so only trust it once it changes after mouse down.
        guard pb.changeCount != dragChangeCount else { return }
        if dragApps == nil {
            let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
            dragApps = urls.filter { $0.pathExtension == "app" }
        }
        guard let apps = dragApps, !apps.isEmpty else { return }

        let p = NSEvent.mouseLocation
        if drop.isVisible && drop.frame.insetBy(dx: -20, dy: -20).contains(p) { return }
        refreshIfNeeded(near: p, force: listFrame == .zero)
        if dropZone().contains(p) {
            drop.show(above: listFrame, orientation: Self.orientation)
        } else if drop.isVisible {
            drop.hide()
        }
    }

    /// The Dock plus a band beside it where the drop panel appears.
    private func dropZone() -> CGRect {
        let reach: CGFloat = 200
        switch Self.orientation {
        case "left":  return CGRect(x: listFrame.minX, y: listFrame.minY - 40, width: listFrame.width + reach, height: listFrame.height + 80)
        case "right": return CGRect(x: listFrame.minX - reach, y: listFrame.minY - 40, width: listFrame.width + reach, height: listFrame.height + 80)
        default:      return CGRect(x: listFrame.minX - 60, y: listFrame.minY, width: listFrame.width + 120, height: listFrame.height + reach)
        }
    }

    // MARK: Reading the Dock

    static var orientation: String {
        CFPreferencesAppSynchronize("com.apple.dock" as CFString)
        return CFPreferencesCopyAppValue("orientation" as CFString, "com.apple.dock" as CFString) as? String ?? "bottom"
    }

    private func refreshIfNeeded(near p: CGPoint, force: Bool = false) {
        let age = Date().timeIntervalSince(lastRefresh)
        let near = listFrame.insetBy(dx: -40, dy: -40).contains(p)
        // Often while near the Dock (magnification moves icons), rarely elsewhere.
        if force || listFrame == .zero || (near && age > 0.25) || age > 2 { refresh() }
    }

    func refresh() {
        lastRefresh = Date()
        guard Self.trusted,
              let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
        else { items = []; listFrame = .zero; return }
        let app = AXUIElementCreateApplication(dock.processIdentifier)
        guard let children = attr(app, kAXChildrenAttribute) as? [AXUIElement],
              let list = children.first(where: { attr($0, kAXRoleAttribute) as? String == "AXList" })
        else { items = []; listFrame = .zero; return }
        listFrame = frame(of: list) ?? .zero
        let elements = attr(list, kAXChildrenAttribute) as? [AXUIElement] ?? []
        items = elements.compactMap { el in
            guard let f = frame(of: el) else { return nil }
            let url = (attr(el, kAXURLAttribute) as? NSURL) as URL?
            return Item(title: attr(el, kAXTitleAttribute) as? String ?? "",
                        path: url?.path,
                        frame: f,
                        badge: attr(el, "AXStatusLabel") as? String)
        }
    }

    private func attr(_ el: AXUIElement, _ name: String) -> AnyObject? {
        var v: AnyObject?
        return AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success ? v : nil
    }

    /// AX frames use a top-left origin; convert to AppKit's bottom-left.
    private func frame(of el: AXUIElement) -> CGRect? {
        guard let pv = attr(el, kAXPositionAttribute), let sv = attr(el, kAXSizeAttribute),
              CFGetTypeID(pv) == AXValueGetTypeID(), CFGetTypeID(sv) == AXValueGetTypeID() else { return nil }
        var pos = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(pv as! AXValue, .cgPoint, &pos)
        AXValueGetValue(sv as! AXValue, .cgSize, &size)
        let h = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: pos.x, y: h - pos.y - size.height, width: size.width, height: size.height)
    }

    // MARK: New apps in the Dock

    static func persistentDockPaths() -> Set<String> {
        CFPreferencesAppSynchronize("com.apple.dock" as CFString)
        guard let list = CFPreferencesCopyAppValue("persistent-apps" as CFString, "com.apple.dock" as CFString) as? [[String: Any]]
        else { return [] }
        return Set(list.compactMap { item in
            guard let tile = item["tile-data"] as? [String: Any],
                  let file = tile["file-data"] as? [String: Any],
                  let s = file["_CFURLString"] as? String,
                  let u = URL(string: s), u.isFileURL else { return nil }
            return u.standardizedFileURL.path
        })
    }

    private func checkForNewDockApps() {
        let now = Self.persistentDockPaths()
        let added = now.subtracting(knownDockPaths)
        knownDockPaths = now
        guard store.askOnDockAdd, !added.isEmpty else { return }
        let tilePaths = Set(store.groups.map { DockTiles.url(for: $0).standardizedFileURL.path })
        let grouped = Set(store.groups.flatMap { $0.apps.compactMap { $0.resolvedURL?.standardizedFileURL.path } })
        guard let path = added.sorted().first(where: {
            $0.hasSuffix(".app") && !tilePaths.contains($0) && !grouped.contains($0) && !$0.contains("/Huddle/Launchers/")
        }), let ref = AppRef(url: URL(fileURLWithPath: path)) else { return }
        ask.show(app: ref, orientation: Self.orientation, dockFrame: listFrame)
    }
}
