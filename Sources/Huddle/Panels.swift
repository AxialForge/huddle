import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Shared floating panel

/// A borderless panel that floats above the Dock and never takes focus from your app.
final class FloatingPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless],
                   backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .popUpMenu
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func setView<V: View>(_ view: V) {
        let host = NSHostingView(rootView: view)
        host.layoutSubtreeIfNeeded()
        let size = host.fittingSize
        host.frame = NSRect(origin: .zero, size: size)
        contentView = host
        setContentSize(size)
    }

    /// Places the panel beside `anchor`, on the side away from the Dock, inside the screen.
    func place(beside anchor: CGRect, orientation: String, gap: CGFloat = 10) {
        let size = frame.size
        var o: CGPoint
        switch orientation {
        case "left":  o = CGPoint(x: anchor.maxX + gap, y: anchor.midY - size.height / 2)
        case "right": o = CGPoint(x: anchor.minX - gap - size.width, y: anchor.midY - size.height / 2)
        case "center": o = CGPoint(x: anchor.midX - size.width / 2, y: anchor.midY - size.height / 2)
        case "leftOf": o = CGPoint(x: anchor.minX - gap - size.width, y: anchor.maxY + gap)
        default:      o = CGPoint(x: anchor.midX - size.width / 2, y: anchor.maxY + gap)
        }
        let screen = NSScreen.screens.first { $0.frame.intersects(anchor) } ?? NSScreen.main
        if let s = screen?.frame {
            o.x = min(max(o.x, s.minX + 6), s.maxX - size.width - 6)
            o.y = min(max(o.y, s.minY + 6), s.maxY - size.height - 30)
        }
        setFrameOrigin(o)
    }
}

private struct GlassCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.25)))
            .padding(1)
    }
}

// MARK: - Hover shelf

final class ShelfController {
    private let store: GroupStore
    private let panel = FloatingPanel()
    private(set) var groupID: UUID?

    init(store: GroupStore) { self.store = store }

    var isVisible: Bool { panel.isVisible }
    var frame: CGRect { panel.frame }

    func show(groupID: UUID, tile: CGRect, orientation: String, badges: [String: String]) {
        guard let g = store.group(groupID) else { return }
        self.groupID = groupID
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        panel.setView(ShelfView(group: g, badges: badges, running: running,
                                launch: { [weak self] app in self?.store.launch(app); self?.hide() },
                                openGroup: { [weak self] in self?.hide(); AppDelegate.shared.showManager(groupID) }))
        panel.place(beside: tile, orientation: orientation)
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
        groupID = nil
    }
}

private struct ShelfView: View {
    let group: HuddleGroup
    let badges: [String: String]
    let running: Set<String>
    let launch: (AppRef) -> Void
    let openGroup: () -> Void

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Circle().fill(Color(hex: group.colorHex)).frame(width: 8, height: 8)
                    Text(group.name).font(.system(size: 12, weight: .semibold))
                    Spacer(minLength: 16)
                    Button("Open", action: openGroup).buttonStyle(.link).font(.system(size: 12))
                }
                if group.apps.isEmpty {
                    Text("Drop apps on the Dock tile to add them.")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                } else {
                    let cols = Array(repeating: GridItem(.fixed(group.showNames ? 64 : 44), spacing: 10),
                                     count: min(group.apps.count, 8))
                    LazyVGrid(columns: cols, spacing: 10) {
                        ForEach(group.apps) { app in cell(app) }
                    }
                }
            }
        }
    }

    private func cell(_ app: AppRef) -> some View {
        let path = app.resolvedURL?.standardizedFileURL.path ?? ""
        let badge = badges[path]
        let isRunning = app.bundleID.map(running.contains) ?? false
        return Button { launch(app) } label: {
            VStack(spacing: 3) {
                ZStack(alignment: .topTrailing) {
                    Image(nsImage: app.icon).resizable().frame(width: 44, height: 44)
                    if let badge {
                        Text(badge)
                            .font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18)
                            .background(Capsule().fill(Color.red))
                            .offset(x: 6, y: -4)
                    }
                }
                if group.showNames {
                    Text(app.name).font(.system(size: 11)).lineLimit(1).frame(width: 64)
                }
                Circle().fill(Color.primary.opacity(isRunning ? 0.7 : 0)).frame(width: 4, height: 4)
            }
            .opacity(app.isMissing ? 0.4 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(app.name)
    }
}

// MARK: - Drop panel (appears while dragging an app toward the Dock)

final class DropController {
    private let store: GroupStore
    private let panel = FloatingPanel()

    init(store: GroupStore) { self.store = store }

    var isVisible: Bool { panel.isVisible }
    var frame: CGRect { panel.frame }

    func show(above dock: CGRect, orientation: String) {
        if panel.isVisible { return }
        panel.setView(DropView(store: store, done: { [weak self] in self?.hide() }))
        panel.place(beside: dock, orientation: orientation, gap: 14)
        panel.orderFrontRegardless()
    }

    func hide() { panel.orderOut(nil) }
}

private struct DropView: View {
    @ObservedObject var store: GroupStore
    let done: () -> Void

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Drop to add to a group").font(.system(size: 12, weight: .semibold))
                HStack(spacing: 10) {
                    ForEach(store.groups) { g in
                        DropTarget(title: g.name, color: Color(hex: g.colorHex), icon: g.apps.first?.icon) { urls in
                            store.addApps(urls, to: g.id)
                            done()
                        }
                    }
                    DropTarget(title: "Create Group", color: .secondary, icon: nil, isNew: true) { urls in
                        let id = store.addGroup()
                        if let first = urls.first.flatMap(AppRef.init(url:)),
                           let i = store.groups.firstIndex(where: { $0.id == id }) {
                            store.groups[i].name = "\(first.name) Group"
                        }
                        store.addApps(urls, to: id)
                        done()
                    }
                }
            }
        }
    }
}

private struct DropTarget: View {
    let title: String
    let color: Color
    let icon: NSImage?
    var isNew = false
    let onDrop: ([URL]) -> Void
    @State private var targeted = false

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(color.opacity(targeted ? 0.45 : 0.18))
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(targeted ? color : color.opacity(0.5),
                                  style: StrokeStyle(lineWidth: targeted ? 2 : 1, dash: isNew ? [4] : []))
                if let icon { Image(nsImage: icon).resizable().frame(width: 30, height: 30) }
                else { Image(systemName: "plus").font(.system(size: 18, weight: .medium)) }
            }
            .frame(width: 56, height: 56)
            .scaleEffect(targeted ? 1.08 : 1)
            Text(title).font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.75).frame(width: 76)
        }
        .onDrop(of: [.fileURL], isTargeted: $targeted) { providers in
            var urls: [URL] = []
            let group = DispatchGroup()
            for p in providers {
                group.enter()
                _ = p.loadObject(ofClass: URL.self) { url, _ in
                    if let url { DispatchQueue.main.async { urls.append(url) } }
                    group.leave()
                }
            }
            group.notify(queue: .main) { onDrop(urls) }
            return true
        }
    }
}

// MARK: - "Add to a group?" prompt

final class AskController {
    private let store: GroupStore
    private let panel = FloatingPanel()
    private var dismissWork: DispatchWorkItem?

    init(store: GroupStore) { self.store = store }

    func show(app: AppRef, orientation: String, dockFrame: CGRect) {
        panel.setView(AskView(store: store, app: app, close: { [weak self] in self?.hide() }))
        let anchor = dockFrame == .zero
            ? CGRect(x: (NSScreen.main?.frame.midX ?? 600), y: 0, width: 1, height: 80)
            : dockFrame
        panel.place(beside: anchor, orientation: orientation, gap: 14)
        panel.orderFrontRegardless()
        dismissWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        dismissWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: work)
    }

    /// Card shown beside the Dock's right-click menu. Sits to the side so it doesn't cover the menu.
    func showCard(app: AppRef, item: CGRect, orientation: String) {
        panel.setView(AskView(store: store, app: app, title: "Add \(app.name) to a group",
                              subtitle: "From Huddle", allowDontAsk: false, close: { [weak self] in self?.hide() }))
        switch orientation {
        case "left", "right": panel.place(beside: item.offsetBy(dx: 0, dy: -140), orientation: orientation, gap: 14)
        default: panel.place(beside: item.offsetBy(dx: -150, dy: 0), orientation: "leftOf", gap: 14)
        }
        panel.orderFrontRegardless()
        dismissWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        dismissWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: work)
    }

    func hide() { panel.orderOut(nil) }
}

private struct AskView: View {
    @ObservedObject var store: GroupStore
    let app: AppRef
    var title: String? = nil
    var subtitle = "You just added it to the Dock."
    var allowDontAsk = true
    let close: () -> Void

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(nsImage: app.icon).resizable().frame(width: 32, height: 32)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title ?? "Add \(app.name) to a group?").font(.system(size: 13, weight: .semibold))
                        Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 6) {
                    ForEach(store.groups.prefix(4)) { g in
                        Button(g.name) {
                            if let u = app.resolvedURL { store.addApps([u], to: g.id) }
                            close()
                        }
                    }
                    Button("Create Group…") {
                        let id = store.addGroup()
                        if let u = app.resolvedURL { store.addApps([u], to: id) }
                        close()
                        AppDelegate.shared.showManager(id)
                    }
                    Button("Not Now", action: close)
                }
                .controlSize(.small)
                if allowDontAsk {
                    Button("Don't ask again") { store.askOnDockAdd = false; close() }
                        .buttonStyle(.link).font(.system(size: 11))
                }
            }
        }
        .frame(maxWidth: 460)
    }
}
