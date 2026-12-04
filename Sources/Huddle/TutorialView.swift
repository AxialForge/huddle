import SwiftUI

/// A six-screen walkthrough, shown once on first launch and from Settings → Show Tutorial.
struct TutorialView: View {
    @EnvironmentObject var store: GroupStore
    let close: () -> Void
    @State private var page = 0
    @State private var forward = true

    struct Page { let title: String; let text: String; let picture: Picture }
    enum Picture { case welcome, group, dock, hover, desktop, permissions }

    static let pages: [Page] = [
        Page(title: "Welcome to Huddle",
             text: "Keep groups of apps together, in your Dock and on your desktop.", picture: .welcome),
        Page(title: "Make a group",
             text: "Press + in the Groups window and add apps, or pick one of the suggestions made from the apps you have.", picture: .group),
        Page(title: "Put it in the Dock",
             text: "Add to Dock gives the group its own Dock icon, drawn from its apps and matching your icon style.", picture: .dock),
        Page(title: "Hover, click, drop",
             text: "Hover the icon for a shelf of its apps. Click it to open the group. Drop apps on it to add them.", picture: .hover),
        Page(title: "Folders on your desktop",
             text: "Show on Desktop puts the group on your desktop. Click to open it, drag to move it, and right-click for its colour, icon and size.", picture: .desktop),
        Page(title: "One last step",
             text: "Huddle needs Accessibility to see the Dock for the shelf and drop panel. One button sets everything up.", picture: .permissions),
    ]

    var body: some View {
        let p = Self.pages[page]
        let last = page == Self.pages.count - 1
        VStack(spacing: 0) {
            picture(p.picture)
                .frame(maxWidth: .infinity).frame(height: 210)
                .background(LinearGradient(colors: [Color(hex: "#0F4C5C"), Color(hex: "#2A6F73"), Color(hex: "#E0894F")],
                                           startPoint: .top, endPoint: .bottom))
                .id(page)
                .transition(.asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                                        removal: .opacity))
                .clipped()
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(p.title).font(.title2.weight(.semibold))
                Text(p.text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if last {
                    HStack(spacing: 8) {
                        Image(systemName: store.accessibilityTrusted ? "checkmark.circle.fill" : "circle.dashed")
                            .foregroundStyle(store.accessibilityTrusted ? .green : .orange)
                        Text(store.accessibilityTrusted ? "Accessibility is on. You're ready." : "Accessibility is not on yet.")
                            .font(.callout)
                    }
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24).padding(.top, 18)
            Spacer(minLength: 12)
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    ForEach(0..<Self.pages.count, id: \.self) { i in
                        Circle().fill(i == page ? Color.accentColor : Color.secondary.opacity(0.35))
                            .frame(width: 7, height: 7)
                    }
                }
                .accessibilityElement().accessibilityLabel("Page \(page + 1) of \(Self.pages.count)")
                Spacer()
                if !last { Button("Skip", action: close).keyboardShortcut(.cancelAction) }
                if page > 0 { Button("Back") { go(-1) } }
                if last {
                    if store.accessibilityTrusted {
                        Button("Done", action: close).keyboardShortcut(.defaultAction)
                    } else {
                        Button("Not Now", action: close).keyboardShortcut(.cancelAction)
                        Button("Set Up All Permissions") { Permissions.setUpAll() }.keyboardShortcut(.defaultAction)
                    }
                } else {
                    Button("Next") { go(1) }.keyboardShortcut(.defaultAction)
                }
            }
            .controlSize(.large)
            .padding(.horizontal, 24).padding(.bottom, 20)
        }
        .frame(width: 520, height: 420)
        .background(KeyArrows(left: { if page > 0 { go(-1) } },
                              right: { if page < Self.pages.count - 1 { go(1) } }))
    }

    private func go(_ delta: Int) {
        forward = delta > 0
        withAnimation(.easeOut(duration: 0.25)) { page += delta }
    }

    // MARK: Pictures

    @ViewBuilder private func picture(_ p: Picture) -> some View {
        switch p {
        case .welcome:
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 130, height: 130)
                .shadow(color: .black.opacity(0.3), radius: 12, y: 6)
        case .group:
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(.white, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                    .frame(width: 96, height: 96)
                    .overlay(Image(systemName: "plus").font(.system(size: 40, weight: .medium)).foregroundStyle(.white))
                Image(systemName: "arrow.right").font(.title).foregroundStyle(.white.opacity(0.8))
                sampleFace(size: 96)
            }
        case .dock:
            HStack(spacing: 8) {
                ForEach(sampleApps.prefix(3), id: \.id) { a in Image(nsImage: a.icon).resizable().frame(width: 52, height: 52) }
                Rectangle().fill(.black.opacity(0.25)).frame(width: 1, height: 44)
                sampleFace(size: 52)
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.accentColor, lineWidth: 3).padding(-4))
            }
            .padding(10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        case .hover:
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    ForEach(sampleApps.prefix(4), id: \.id) { a in Image(nsImage: a.icon).resizable().frame(width: 40, height: 40) }
                }
                .padding(10)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                Image(systemName: "arrowtriangle.down.fill").foregroundStyle(.white.opacity(0.7)).font(.caption)
                sampleFace(size: 56)
            }
        case .desktop:
            HStack(spacing: 26) {
                ForEach(Array(["#BF5AF2", "#30D158", "#FF9F0A"].enumerated()), id: \.offset) { i, hex in
                    VStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).fill(Color(hex: hex).opacity(0.65)))
                            .overlay(Image(systemName: ["folder.fill", "star.fill", "briefcase.fill"][i])
                                .font(.system(size: 30)).foregroundStyle(.white))
                            .frame(width: 72, height: 72)
                            .shadow(color: .black.opacity(0.3), radius: 6, y: 3)
                        Text(["Projects", "Favourites", "Work"][i]).font(.caption.weight(.medium)).foregroundStyle(.white)
                    }
                }
            }
        case .permissions:
            Image(systemName: store.accessibilityTrusted ? "checkmark.shield.fill" : "lock.shield.fill")
                .font(.system(size: 96)).foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
        }
    }

    /// Real icons from the user's first group, or system apps if there are none.
    private var sampleApps: [AppRef] {
        let mine = store.groups.first(where: { $0.apps.count >= 4 })?.apps ?? []
        if mine.count >= 4 { return mine }
        return ["/System/Applications/Notes.app", "/System/Applications/Calendar.app",
                "/System/Applications/Reminders.app", "/System/Applications/Music.app"]
            .compactMap { AppRef(url: URL(fileURLWithPath: $0)) }
    }

    private func sampleFace(size: CGFloat) -> some View {
        var g = HuddleGroup(name: "Sample", apps: Array(sampleApps.prefix(4)))
        g.desktop = DesktopFolder(transparency: 0.4)
        return FolderFace(group: g, size: size)
    }
}

/// Left and right arrow keys page the tutorial.
private struct KeyArrows: NSViewRepresentable {
    let left: () -> Void
    let right: () -> Void
    func makeNSView(context: Context) -> NSView {
        let v = KeyView(); v.left = left; v.right = right
        DispatchQueue.main.async { v.window?.makeFirstResponder(v) }
        return v
    }
    func updateNSView(_ v: NSView, context: Context) { (v as? KeyView)?.left = left; (v as? KeyView)?.right = right }
    final class KeyView: NSView {
        var left: (() -> Void)?, right: (() -> Void)?
        override var acceptsFirstResponder: Bool { true }
        override func keyDown(with e: NSEvent) {
            switch e.keyCode {
            case 123: left?()
            case 124: right?()
            default: super.keyDown(with: e)
            }
        }
    }
}
