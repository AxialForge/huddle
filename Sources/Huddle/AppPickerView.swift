import SwiftUI

/// Pick apps without leaving Huddle: every installed app, with search.
struct AppPickerView: View {
    @EnvironmentObject var store: GroupStore
    @Environment(\.dismiss) private var dismiss
    let groupID: UUID
    @State private var query = ""
    @State private var chosen: Set<String> = []

    private let columns = [GridItem(.adaptive(minimum: 92), spacing: 12)]

    private var inGroup: Set<String> {
        Set(store.group(groupID)?.apps.compactMap { $0.resolvedURL?.standardizedFileURL.path } ?? [])
    }

    private var visible: [AppCatalog.Entry] {
        let all = store.catalog.entries
        guard !query.isEmpty else { return all }
        return all.filter { $0.name.localizedCaseInsensitiveContains(query) || $0.kind.rawValue.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Add Apps to “\(store.group(groupID)?.name ?? "Group")”").font(.headline)
                Spacer()
                TextField("Search apps", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 220)
            }
            .padding(14)
            Divider()
            ScrollView {
                if !store.catalog.loaded {
                    ProgressView("Finding your apps…").padding(40)
                } else if visible.isEmpty {
                    Text("No apps match “\(query)”.").foregroundStyle(.secondary).padding(40)
                } else {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(visible) { cell($0) }
                    }
                    .padding(16)
                }
            }
            Divider()
            HStack {
                Button("Other Location…") {
                    dismiss()
                    DispatchQueue.main.async { store.pickApps(for: groupID) }
                }
                .help("Choose an app outside the usual Applications folders.")
                Spacer()
                Text(chosen.isEmpty ? "Click apps to choose them" : "\(chosen.count) chosen")
                    .foregroundStyle(.secondary)
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Add") {
                    store.addApps(chosen.map { URL(fileURLWithPath: $0) }, to: groupID)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(chosen.isEmpty)
            }
            .padding(12)
        }
        .frame(minWidth: 560, idealWidth: 640, maxWidth: 760, minHeight: 360, idealHeight: 430, maxHeight: 560)
        .onAppear { store.catalog.load() }
    }

    private func cell(_ e: AppCatalog.Entry) -> some View {
        let already = inGroup.contains(e.url.standardizedFileURL.path)
        let on = chosen.contains(e.url.path)
        return Button {
            if on { chosen.remove(e.url.path) } else { chosen.insert(e.url.path) }
        } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: e.url.path))
                        .resizable().frame(width: 48, height: 48)
                    if on || already {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(already ? Color.secondary : Color.accentColor)
                            .background(Circle().fill(.background))
                            .offset(x: 4, y: -4)
                    }
                }
                Text(e.name).font(.caption).lineLimit(2).multilineTextAlignment(.center)
            }
            .frame(width: 92, height: 84)
            .background(RoundedRectangle(cornerRadius: 10).fill(on ? Color.accentColor.opacity(0.15) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(already)
        .opacity(already ? 0.5 : 1)
        .help(already ? "\(e.name) is already in this group" : e.name)
        .accessibilityLabel(already ? "\(e.name), already in group" : e.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Suggested groups made from the apps you have installed, shown in the sidebar.
struct SuggestionsSection: View {
    @EnvironmentObject var store: GroupStore
    @ObservedObject var catalog: AppCatalog

    var body: some View {
        let list = catalog.suggestions(excluding: store.groups, dismissed: store.dismissedSuggestions)
        if !list.isEmpty {
            Section("Suggestions") {
                ForEach(list) { sug in
                    HStack(spacing: 6) {
                        HStack(spacing: -6) {
                            ForEach(sug.apps.prefix(2)) { e in
                                Image(nsImage: NSWorkspace.shared.icon(forFile: e.url.path))
                                    .resizable().frame(width: 18, height: 18)
                            }
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(sug.kind.rawValue).lineLimit(1)
                            Text("\(sug.apps.count) apps").font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 2)
                        Button { store.createGroup(from: sug) } label: { Image(systemName: "plus.circle.fill") }
                            .buttonStyle(.borderless)
                            .help("Create a \(sug.kind.rawValue) group with \(sug.apps.map(\.name).joined(separator: ", "))")
                            .accessibilityLabel("Create \(sug.kind.rawValue) group")
                        Button { store.dismissSuggestion(sug.kind.rawValue) } label: { Image(systemName: "xmark") }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                            .help("Hide this suggestion")
                            .accessibilityLabel("Hide \(sug.kind.rawValue) suggestion")
                    }
                    .help(sug.apps.map(\.name).joined(separator: ", "))
                }
            }
        }
    }
}
