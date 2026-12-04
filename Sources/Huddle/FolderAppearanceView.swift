import SwiftUI
import UniformTypeIdentifiers

/// Name, colour, transparency, icon and size of one desktop folder, with a live preview.
struct FolderAppearanceView: View {
    @EnvironmentObject var store: GroupStore
    let groupID: UUID
    var focusName = false
    @FocusState private var nameFocused: Bool

    static let colorNames = ["#0A84FF": "Blue", "#30D158": "Green", "#FF9F0A": "Orange", "#FF453A": "Red",
                             "#BF5AF2": "Purple", "#64D2FF": "Teal", "#8E8E93": "Grey"]
    static let symbols = ["star.fill", "briefcase.fill", "hammer.fill", "paintbrush.fill", "gamecontroller.fill",
                          "music.note", "book.fill", "globe", "heart.fill", "bolt.fill", "house.fill",
                          "camera.fill", "graduationcap.fill", "cart.fill", "leaf.fill", "terminal.fill"]

    var body: some View {
        if let g = store.group(groupID) {
            let bound = store.binding(groupID, fallback: g)
            let d = g.desktop ?? DesktopFolder()
            HStack(alignment: .top, spacing: 20) {
                preview(g)
                Form {
                    TextField("Name", text: bound.name)
                        .focused($nameFocused)
                        .onSubmit { store.syncDockLabel(g.id) }
                    LabeledContent("Colour") {
                        HStack(spacing: 6) {
                            ForEach(groupPalette, id: \.self) { hex in
                                Circle().fill(Color(hex: hex)).frame(width: 18, height: 18)
                                    .overlay(Circle().stroke(Color.primary, lineWidth: d.color(for: g) == hex ? 2 : 0).padding(-3))
                                    .onTapGesture { store.updateDesktop(g.id) { $0.colorHex = hex } }
                                    .accessibilityElement().accessibilityLabel(Self.colorNames[hex] ?? hex).accessibilityAddTraits(.isButton)
                                    .accessibilityAction { store.updateDesktop(g.id) { $0.colorHex = hex } }
                            }
                            ColorPicker("Custom colour", selection: Binding(
                                get: { Color(hex: d.color(for: g)) },
                                set: { c in store.updateDesktop(g.id) { $0.colorHex = c.hexString } }),
                                supportsOpacity: false)
                                .labelsHidden()
                        }
                    }
                    LabeledContent("Transparency") {
                        HStack {
                            Slider(value: Binding(get: { d.resolvedTransparency },
                                                  set: { v in store.updateDesktop(g.id) { $0.transparency = v } }),
                                   in: 0...0.9, step: 0.05)
                            Text("\(Int(d.resolvedTransparency * 100))%").monospacedDigit().frame(width: 40, alignment: .trailing)
                        }
                    }
                    Picker("Icon", selection: Binding(get: { d.resolvedIcon },
                                                      set: { v in setIcon(g.id, v) })) {
                        ForEach(FolderIcon.allCases) { Text($0.title).tag($0) }
                    }
                    if d.resolvedIcon == .symbol {
                        LabeledContent("Symbol") {
                            LazyVGrid(columns: Array(repeating: GridItem(.fixed(28), spacing: 6), count: 8), spacing: 6) {
                                ForEach(Self.symbols, id: \.self) { name in
                                    Button { store.updateDesktop(g.id) { $0.symbol = name } } label: {
                                        Image(systemName: name).frame(width: 26, height: 26)
                                            .background(RoundedRectangle(cornerRadius: 6)
                                                .fill((d.symbol ?? "star.fill") == name ? Color.accentColor.opacity(0.3) : .clear))
                                    }
                                    .buttonStyle(.plain).help(name)
                                }
                            }
                        }
                    }
                    if d.resolvedIcon == .image {
                        LabeledContent("Image") {
                            HStack {
                                Button(d.imageFile == nil ? "Choose Image…" : "Change Image…") { store.chooseFolderImage(g.id) }
                                if d.imageFile != nil {
                                    Button("Remove") { store.updateDesktop(g.id) { $0.imageFile = nil; $0.icon = .apps } }
                                }
                            }
                        }
                    }
                    Picker("Size", selection: Binding(get: { d.resolvedSize },
                                                      set: { v in store.updateDesktop(g.id) { $0.size = v } })) {
                        ForEach(FolderSize.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Show app names when open", isOn: bound.showNames)
                    HStack {
                        Button("Reset to Default") {
                            store.updateDesktop(g.id) { d in d = DesktopFolder(positions: d.positions) }
                        }
                        Spacer()
                        Button("Remove from Desktop") { store.setOnDesktop(g.id, false) }
                    }
                }
                .formStyle(.grouped)
                .frame(width: 420)
                .frame(minHeight: 380)
            }
            .padding(.leading, 20)
            .onAppear { if focusName { nameFocused = true } }
        } else {
            Text("This group was deleted.").padding(40)
        }
    }

    private func preview(_ g: HuddleGroup) -> some View {
        let size = (g.desktop?.resolvedSize ?? .medium)
        return VStack(spacing: 6) {
            FolderFace(group: g, size: size.icon)
            Text(g.name).font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
        }
        .frame(width: 150, height: 170)
        .background(LinearGradient(colors: [Color(hex: "#0F4C5C"), Color(hex: "#E0894F")], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 12))
        .padding(.top, 20)
        .accessibilityLabel("Preview")
    }

    private func setIcon(_ id: UUID, _ icon: FolderIcon) {
        store.updateDesktop(id) { $0.icon = icon }
        if icon == .image, store.group(id)?.desktop?.imageFile == nil { store.chooseFolderImage(id) }
    }
}

extension Color {
    /// "#RRGGBB" in sRGB.
    var hexString: String {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .systemBlue
        return String(format: "#%02X%02X%02X", Int(c.redComponent * 255), Int(c.greenComponent * 255), Int(c.blueComponent * 255))
    }
}
