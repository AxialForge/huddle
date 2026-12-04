import AppKit
import SwiftUI
import Combine

// MARK: - Window

/// A borderless window that sits on the desktop: above Finder's icons, below every app window,
/// on every Space. It never takes focus.
final class DesktopFolderWindow: NSPanel {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 108, height: 108),
                   styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Controller

/// Keeps one desktop window per group that is shown on the desktop, and the panel a folder
/// opens into.
final class DesktopFolders {
    private let store: GroupStore
    private var windows: [UUID: DesktopFolderWindow] = [:]
    private var watchers: Set<AnyCancellable> = []
    private let openPanel = FloatingPanel()
    private(set) var openGroup: UUID?
    private var monitors: [Any] = []

    init(store: GroupStore) { self.store = store }

    func start() {
        store.$groups.combineLatest(store.$desktopEnabled)
            .receive(on: RunLoop.main)
            .sink { [weak self] groups, on in self?.sync(groups: groups, enabled: on) }
            .store(in: &watchers)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.relayout() }
            .store(in: &watchers)
    }

    // MARK: Windows

    private func sync(groups: [HuddleGroup], enabled: Bool) {
        let shown = enabled ? groups.filter(\.isOnDesktop) : []
        let ids = Set(shown.map(\.id))
        for (id, w) in windows where !ids.contains(id) {
            w.orderOut(nil); windows[id] = nil
            if openGroup == id { closeOpen() }
        }
        for (index, g) in shown.enumerated() {
            let w = windows[g.id] ?? {
                let w = DesktopFolderWindow()
                windows[g.id] = w
                w.setFrameOrigin(origin(for: g, index: index))
                return w
            }()
            let cell = Self.cell(g)
            if w.frame.size != cell {
                // Keep the top edge where it is when the size changes.
                w.setFrame(NSRect(x: w.frame.minX, y: w.frame.maxY - cell.height, width: cell.width, height: cell.height), display: false)
            }
            // Update the existing view rather than replacing it, so a drag, drop or menu in
            // progress isn't interrupted.
            let root = DesktopFolderRoot(group: g, controller: self, cell: cell)
            if let host = w.contentView as? NSHostingView<DesktopFolderRoot> { host.rootView = root }
            else { w.contentView = NSHostingView(rootView: root) }
            w.orderFrontRegardless()
        }
        if let id = openGroup, let g = store.group(id), openPanel.isVisible { showOpen(g) }
    }

    static func cell(_ g: HuddleGroup) -> CGSize { (g.desktop?.resolvedSize ?? .medium).cell }

    /// Puts every folder back where it belongs after displays are added, removed or rearranged.
    private func relayout() {
        let shown = store.groups.filter(\.isOnDesktop)
        for (index, g) in shown.enumerated() { windows[g.id]?.setFrameOrigin(origin(for: g, index: index)) }
        closeOpen()
    }

    /// The saved spot on a connected display, or a default column on the right of the main display.
    private func origin(for g: HuddleGroup, index: Int) -> CGPoint {
        for screen in NSScreen.screens {
            if let key = Self.key(screen), let p = g.desktop?.positions[key] {
                return clamp(CGPoint(x: screen.frame.minX + p.x, y: screen.frame.minY + p.y), on: screen, cell: Self.cell(g))
            }
        }
        guard let s = NSScreen.screens.first ?? NSScreen.main else { return windows[g.id]?.frame.origin ?? .zero }
        let v = s.visibleFrame
        let cell = FolderSize.large.cell
        let perColumn = max(Int((v.height - 20) / cell.height), 1)
        let col = index / perColumn, row = index % perColumn
        return CGPoint(x: v.maxX - 20 - cell.width * CGFloat(col + 1) - 110,
                       y: v.maxY - 20 - cell.height * CGFloat(row + 1))
    }

    private func clamp(_ p: CGPoint, on screen: NSScreen, cell: CGSize) -> CGPoint {
        let v = screen.visibleFrame
        return CGPoint(x: min(max(p.x, v.minX), v.maxX - cell.width),
                       y: min(max(p.y, v.minY), v.maxY - cell.height))
    }

    static func key(_ screen: NSScreen) -> String? {
        guard let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let uuid = CGDisplayCreateUUIDFromDisplayID(n)?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, uuid) as String
    }

    // MARK: Dragging

    private var dragStart: (mouse: CGPoint, origin: CGPoint)?

    func dragChanged(_ id: UUID) {
        guard let w = windows[id] else { return }
        let m = NSEvent.mouseLocation
        if dragStart == nil { dragStart = (m, w.frame.origin); closeOpen() }
        guard let s = dragStart else { return }
        w.setFrameOrigin(CGPoint(x: s.origin.x + m.x - s.mouse.x, y: s.origin.y + m.y - s.mouse.y))
    }

    func dragEnded(_ id: UUID) {
        dragStart = nil
        guard let w = windows[id] else { return }
        let center = CGPoint(x: w.frame.midX, y: w.frame.midY)
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) ?? w.screen ?? NSScreen.main,
              let key = Self.key(screen) else { return }
        let o = clamp(w.frame.origin, on: screen, cell: w.frame.size)
        w.setFrameOrigin(o)
        store.setDesktopPosition(id, screen: key, origin: CGPoint(x: o.x - screen.frame.minX, y: o.y - screen.frame.minY))
    }

    // MARK: Opening in place

    func toggleOpen(_ id: UUID) {
        if openGroup == id && openPanel.isVisible { closeOpen(); return }
        guard let g = store.group(id) else { return }
        showOpen(g)
    }

    private func showOpen(_ g: HuddleGroup) {
        guard let w = windows[g.id] else { return }
        openGroup = g.id
        openPanel.setView(FolderPanelView(group: g, launch: { [weak self] app in
            self?.store.launch(app); self?.closeOpen()
        }, launchAll: { [weak self] in
            self?.store.launchAll(g); self?.closeOpen()
        }, edit: { [weak self] in
            self?.closeOpen(); AppDelegate.shared.showManager(g.id)
        }))
        // Open beside the folder, on whichever side has room.
        let right = (w.screen ?? NSScreen.main)?.visibleFrame.maxX ?? .greatestFiniteMagnitude
        let side = w.frame.maxX + openPanel.frame.width + 20 < right ? "left" : "right"
        openPanel.place(beside: w.frame.insetBy(dx: 8, dy: 8), orientation: side, gap: 4)
        openPanel.orderFrontRegardless()
        installCloseMonitors()
    }

    func closeOpen() {
        openPanel.orderOut(nil)
        openGroup = nil
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
    }

    /// A click anywhere else, or Escape, closes the open folder.
    private func installCloseMonitors() {
        guard monitors.isEmpty else { return }
        let outside: (CGPoint) -> Bool = { [weak self] p in
            guard let self else { return false }
            let onFolder = self.openGroup.flatMap { self.windows[$0]?.frame.contains(p) } ?? false
            return !self.openPanel.frame.contains(p) && !onFolder
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown], handler: { [weak self] e in
            if e.type == .keyDown ? e.keyCode == 53 : outside(NSEvent.mouseLocation) { self?.closeOpen() }
        }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown], handler: { [weak self] e in
            if e.type == .keyDown ? e.keyCode == 53 : outside(NSEvent.mouseLocation) { self?.closeOpen() }
            return e
        }) { monitors.append(m) }
    }

    // MARK: Menu actions

    func removeFromDesktop(_ id: UUID) { store.setOnDesktop(id, false) }
    func addApps(_ urls: [URL], to id: UUID) { store.addApps(urls, to: id) }
    func showAppearance(_ id: UUID, focusName: Bool = false) {
        closeOpen(); AppDelegate.shared.showAppearance(id, focusName: focusName)
    }
    func launchAll(_ id: UUID) { if let g = store.group(id) { store.launchAll(g) } }
}

// MARK: - Folder on the desktop

struct DesktopFolderRoot: View {
    let group: HuddleGroup
    let controller: DesktopFolders
    let cell: CGSize
    var body: some View {
        DesktopFolderView(group: group, controller: controller).frame(width: cell.width, height: cell.height)
    }
}

private struct DesktopFolderView: View {
    let group: HuddleGroup
    let controller: DesktopFolders
    @State private var targeted = false
    @State private var moved = false

    var body: some View {
        let size = group.desktop?.resolvedSize ?? .medium
        VStack(spacing: 5) {
            FolderFace(group: group, size: size.icon, highlighted: targeted)
            Text(group.name)
                .font(.system(size: size == .small ? 11 : 12, weight: .medium))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
                .lineLimit(2).multilineTextAlignment(.center)
                .frame(maxWidth: size.cell.width - 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, 4)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { v in
                if moved || hypot(v.translation.width, v.translation.height) > 4 {
                    moved = true; controller.dragChanged(group.id)
                }
            }
            .onEnded { _ in
                if moved { controller.dragEnded(group.id) } else { controller.toggleOpen(group.id) }
                moved = false
            })
        .onDrop(of: [.fileURL], isTargeted: $targeted) { providers in
            let id = group.id
            for p in providers {
                _ = p.loadObject(ofClass: URL.self) { url, _ in
                    if let url { DispatchQueue.main.async { controller.addApps([url], to: id) } }
                }
            }
            return true
        }
        .contextMenu {
            Button("Open") { controller.toggleOpen(group.id) }
            Button("Launch All") { controller.launchAll(group.id) }.disabled(group.apps.isEmpty)
            Divider()
            Button("Rename…") { controller.showAppearance(group.id, focusName: true) }
            Button("Appearance…") { controller.showAppearance(group.id) }
            Button("Edit Group…") { AppDelegate.shared.showManager(group.id) }
            Divider()
            Button("Remove from Desktop") { controller.removeFromDesktop(group.id) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(group.name) folder, \(group.apps.count) apps")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { controller.toggleOpen(group.id) }
        .help(group.name)
    }
}

/// The folder's icon, drawn from the group's desktop appearance.
struct FolderFace: View {
    let group: HuddleGroup
    let size: CGFloat
    var highlighted = false

    var body: some View {
        let d = group.desktop ?? DesktopFolder()
        let shape = RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
        let tint = Color(hex: d.color(for: group))
        ZStack {
            shape.fill(.ultraThinMaterial)
            shape.fill(tint.opacity(max(0.05, 1 - d.resolvedTransparency)))
            content(d)
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(highlighted ? 0.95 : 0.45), lineWidth: highlighted ? 2.5 : 1))
        .scaleEffect(highlighted ? 1.08 : 1)
        .shadow(color: .black.opacity(0.3), radius: 6, y: 3)
        .animation(.easeOut(duration: 0.12), value: highlighted)
    }

    @ViewBuilder private func content(_ d: DesktopFolder) -> some View {
        switch d.resolvedIcon {
        case .folder:
            Image(systemName: "folder.fill").resizable().scaledToFit()
                .foregroundStyle(.white).frame(width: size * 0.58).shadow(radius: 1)
        case .symbol:
            Image(systemName: d.symbol ?? "star.fill").resizable().scaledToFit()
                .foregroundStyle(.white).frame(width: size * 0.5, height: size * 0.5).shadow(radius: 1)
        case .app:
            if let app = group.apps.first {
                Image(nsImage: app.icon).resizable().frame(width: size * 0.72, height: size * 0.72)
            } else { appGrid }
        case .image:
            if let img = d.image {
                Image(nsImage: img).resizable().scaledToFill().frame(width: size, height: size)
            } else { appGrid }
        case .apps:
            appGrid
        }
    }

    private var appGrid: some View {
        let apps = Array(group.apps.prefix(4))
        return LazyVGrid(columns: [GridItem(.fixed(size * 0.3), spacing: size * 0.08),
                                   GridItem(.fixed(size * 0.3), spacing: size * 0.08)], spacing: size * 0.08) {
            ForEach(0..<4, id: \.self) { i in
                if i < apps.count {
                    Image(nsImage: apps[i].icon).resizable().frame(width: size * 0.3, height: size * 0.3)
                } else {
                    RoundedRectangle(cornerRadius: size * 0.07).fill(.white.opacity(0.25))
                        .frame(width: size * 0.26, height: size * 0.26)
                }
            }
        }
    }
}

// MARK: - The panel a folder opens into

private struct FolderPanelView: View {
    let group: HuddleGroup
    let launch: (AppRef) -> Void
    let launchAll: () -> Void
    let edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(Color(hex: group.colorHex)).frame(width: 8, height: 8)
                Text(group.name).font(.system(size: 13, weight: .semibold))
                Spacer(minLength: 16)
                Button("Launch All", action: launchAll).buttonStyle(.link).font(.system(size: 12))
                    .disabled(group.apps.isEmpty)
                Button(action: edit) { Image(systemName: "slider.horizontal.3") }
                    .buttonStyle(.borderless).help("Edit group")
            }
            if group.apps.isEmpty {
                Text("Drop apps on the folder to add them.")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            } else {
                let w: CGFloat = group.showNames ? 66 : 48
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(w), spacing: 8), count: min(group.apps.count, 4)),
                          spacing: 10) {
                    ForEach(group.apps) { app in
                        Button { launch(app) } label: {
                            VStack(spacing: 3) {
                                Image(nsImage: app.icon).resizable().frame(width: 44, height: 44)
                                if group.showNames {
                                    Text(app.name).font(.system(size: 11)).lineLimit(1).frame(width: w)
                                }
                            }
                            .opacity(app.isMissing ? 0.4 : 1)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).help(app.name)
                        .accessibilityLabel(app.name)
                    }
                }
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.25)))
        .padding(1)
    }
}
