import SwiftUI
import UniformTypeIdentifiers

struct ManagerView: View {
    @EnvironmentObject var store: GroupStore

    var body: some View {
        // A plain two-column layout. NavigationSplitView misbehaves in a hand-made NSWindow
        // (empty sidebar, content hidden under the toolbar).
        HStack(spacing: 0) {
            sidebar
                .onAppear { store.catalog.load() }
                .frame(width: 240)
            Divider()
            Group {
                if let id = store.selection, let g = store.group(id) {
                    GroupDetail(group: store.binding(id, fallback: g))
                        .id(id)
                } else {
                    ContentUnavailableView("No Group Selected", systemImage: "square.grid.2x2",
                                           description: Text("Pick a group on the left, or press + to make one."))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $store.selection) {
                Section("Groups") {
                    ForEach(store.groups) { g in
                        HStack(spacing: 8) {
                            Circle().fill(Color(hex: g.colorHex)).frame(width: 10, height: 10)
                            Text(g.name).lineLimit(1)
                            Spacer()
                            Text("\(g.apps.count)").foregroundStyle(.secondary).monospacedDigit()
                        }
                        .tag(g.id)
                        .contextMenu {
                            Button("Delete Group", role: .destructive) { store.deleteGroup(g.id) }
                        }
                    }
                    .onMove { store.groups.move(fromOffsets: $0, toOffset: $1) }
                }
                SuggestionsSection(catalog: store.catalog)
            }
            .listStyle(.sidebar)
            Divider()
            HStack(spacing: 4) {
                Button { store.addGroup() } label: { Image(systemName: "plus").frame(width: 22, height: 22) }
                    .help("New group")
                Button {
                    if let id = store.selection { store.deleteGroup(id) }
                } label: { Image(systemName: "minus").frame(width: 22, height: 22) }
                    .help("Delete selected group")
                    .disabled(store.selection == nil)
                Spacer()
                Button { AppDelegate.shared.showSettings() } label: {
                    Image(systemName: "gearshape").frame(width: 22, height: 22)
                }
                .help("Settings")
            }
            .buttonStyle(.borderless)
            .padding(8)
        }
    }
}

struct GroupDetail: View {
    @EnvironmentObject var store: GroupStore
    @Binding var group: HuddleGroup
    @State private var dropTargeted = false
    @State private var confirmDelete = false
    @State private var showPicker = false
    @FocusState private var nameFocused: Bool

    private let columns = [GridItem(.adaptive(minimum: 88), spacing: 16)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            ScrollView {
                if group.apps.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(group.apps) { app in tile(app) }
                    }
                    .padding(20)
                }
            }
            .background(dropTargeted ? Color.accentColor.opacity(0.12) : Color.clear)
            .onDrop(of: [.fileURL], isTargeted: $dropTargeted, perform: handleDrop)
            Divider()
            tileBar
            Divider()
            footer
        }
        .navigationTitle(group.name)
        .sheet(isPresented: $showPicker) {
            AppPickerView(groupID: group.id).environmentObject(store)
        }
        .onDisappear { store.syncDockLabel(group.id) }
        .confirmationDialog("Delete “\(group.name)”?", isPresented: $confirmDelete) {
            Button("Delete Group", role: .destructive) { store.deleteGroup(group.id) }
        } message: {
            Text("Its Dock tile is deleted too. The apps themselves are not touched.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                TextField("Group name", text: $group.name)
                    .textFieldStyle(.roundedBorder)
                    .font(.title3)
                    .frame(minWidth: 160, maxWidth: 300)
                    .focused($nameFocused)
                    .onSubmit { store.syncDockLabel(group.id) }
                    .onChange(of: nameFocused) { _, focused in if !focused { store.syncDockLabel(group.id) } }
                Spacer(minLength: 8)
                desktopButton
                dockButton
            }
            HStack(spacing: 6) {
                ForEach(groupPalette, id: \.self) { hex in
                    Circle().fill(Color(hex: hex))
                        .frame(width: 18, height: 18)
                        .overlay(Circle().stroke(Color.primary, lineWidth: group.colorHex == hex ? 2 : 0).padding(-3))
                        .onTapGesture { group.colorHex = hex }
                        .accessibilityElement()
                        .accessibilityLabel(colorName(hex))
                        .accessibilityAddTraits(group.colorHex == hex ? [.isButton, .isSelected] : .isButton)
                        .accessibilityAction { group.colorHex = hex }
                        .help(colorName(hex))
                }
                Spacer(minLength: 8)
                appearanceButton
                Toggle("Show names", isOn: $group.showNames).fixedSize()
            }
        }
        .padding(16)
    }

    private var footer: some View {
        HStack {
            Button { showPicker = true } label: { Label("Add Apps…", systemImage: "plus") }
            Button("Launch All") { store.launchAll(group) }.disabled(group.apps.isEmpty)
            Button("Quit All") { store.quitAll(group) }.disabled(group.apps.isEmpty)
            Spacer()
            Text("\(group.apps.count) app\(group.apps.count == 1 ? "" : "s")").foregroundStyle(.secondary)
            Button(role: .destructive) { confirmDelete = true } label: { Image(systemName: "trash") }
                .help("Delete group")
        }
        .padding(12)
    }

    /// Shows or hides this group as a folder on the desktop.
    private var desktopButton: some View {
        Toggle(isOn: Binding(get: { group.isOnDesktop }, set: { store.setOnDesktop(group.id, $0) })) {
            Label(group.isOnDesktop ? "On Desktop" : "Show on Desktop",
                  systemImage: group.isOnDesktop ? "checkmark.rectangle.stack.fill" : "rectangle.stack")
        }
        .toggleStyle(.button)
        .fixedSize()
        .help(store.desktopEnabled ? "Shows this group as a folder on your desktop."
                                   : "Desktop folders are turned off in Settings.")
    }

    /// Opens the desktop folder's appearance; only shown while the group is on the desktop.
    @ViewBuilder private var appearanceButton: some View {
        if group.isOnDesktop {
            Button { AppDelegate.shared.showAppearance(group.id) } label: {
                Label("Appearance…", systemImage: "paintpalette")
            }
            .fixedSize()
            .help("Colour, transparency, icon and size of this group's desktop folder.")
        }
    }

    /// Always in the same place, top right: puts the group in the Dock, or shows that it's there.
    private var dockButton: some View {
        let _ = store.tileRevision
        let inDock = DockTiles.exists(group) && DockTiles.isInDock(group)
        return Group {
            if inDock {
                Label("In Dock", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .help("This group is in your Dock.")
            } else {
                Button { store.addTileToDock(group.id) } label: {
                    Label("Add to Dock", systemImage: "dock.arrow.down.rectangle")
                }
                .buttonStyle(.borderedProminent)
                .disabled(DockTiles.template == nil)
                .help("Puts this group in your Dock as its own icon. The Dock restarts for a second.")
            }
        }
        .fixedSize()
    }

    /// Status of the group's Dock tile, with Show in Finder and Remove.
    private var tileBar: some View {
        let _ = store.tileRevision   // refresh when tiles change
        let hasTile = DockTiles.exists(group)
        let inDock = hasTile && DockTiles.isInDock(group)
        return HStack(alignment: .center, spacing: 10) {
            Image(nsImage: hasTile ? NSWorkspace.shared.icon(forFile: DockTiles.url(for: group).path)
                                   : NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: nil)!)
                .resizable().frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text("Dock tile").font(.headline)
                Text(store.tileError ?? (inDock ? "Click it to open this group, option-click to launch all, drop apps on it to add them."
                                         : hasTile ? "Made, but not in your Dock. Use Add to Dock above."
                                         : "Not in your Dock yet. Use Add to Dock above."))
                    .font(.caption)
                    .foregroundStyle(store.tileError == nil ? Color.secondary : Color.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if hasTile {
                HStack(spacing: 8) {
                    Button("Show in Finder") { store.revealTile(group.id) }
                    Button(inDock ? "Remove from Dock" : "Delete Tile") { store.removeTile(group.id) }
                        .help("Takes the tile out of the Dock and deletes it. The group stays.")
                }
                .fixedSize()
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray.and.arrow.down").font(.system(size: 36)).foregroundStyle(.secondary)
            Text("Drag apps here, or click Add Apps.").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 240)
    }

    private func tile(_ app: AppRef) -> some View {
        Button { store.launch(app) } label: {
            VStack(spacing: 6) {
                Image(nsImage: app.icon).resizable().frame(width: 56, height: 56)
                if group.showNames {
                    Text(app.isMissing ? "\(app.name) (missing)" : app.name)
                        .font(.callout).lineLimit(2).multilineTextAlignment(.center)
                }
            }
            .frame(width: 88)
            .opacity(app.isMissing ? 0.45 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(app.name)
        .accessibilityLabel(app.isMissing ? "\(app.name), missing" : app.name)
        .contextMenu {
            Button("Open") { store.launch(app) }.disabled(app.isMissing)
            if app.isMissing {
                Button("Locate…") { store.locate(app, in: group.id) }
            }
            Button("Show in Finder") {
                if let u = app.resolvedURL { store.revealInFinder(u) }
            }.disabled(app.isMissing)
            Divider()
            Button("Move Left") { move(app, by: -1) }.disabled(group.apps.first == app)
            Button("Move Right") { move(app, by: 1) }.disabled(group.apps.last == app)
            Divider()
            Button("Remove from Group", role: .destructive) { group.apps.removeAll { $0 == app } }
        }
    }

    private func colorName(_ hex: String) -> String {
        ["#0A84FF": "Blue", "#30D158": "Green", "#FF9F0A": "Orange", "#FF453A": "Red",
         "#BF5AF2": "Purple", "#64D2FF": "Teal", "#8E8E93": "Grey"][hex] ?? hex
    }

    private func move(_ app: AppRef, by delta: Int) {
        guard let i = group.apps.firstIndex(of: app) else { return }
        let j = i + delta
        guard group.apps.indices.contains(j) else { return }
        group.apps.swapAt(i, j)
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        let id = group.id
        for p in providers {
            _ = p.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                DispatchQueue.main.async { store.addApps([url], to: id) }
            }
        }
        return true
    }
}
