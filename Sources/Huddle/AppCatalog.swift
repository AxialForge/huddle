import AppKit

/// Finds the apps installed on this Mac and sorts them into kinds, for the app picker
/// and for suggested groups.
final class AppCatalog: ObservableObject {
    struct Entry: Identifiable, Hashable {
        let url: URL
        let name: String
        let bundleID: String?
        let kind: Kind
        var id: String { url.path }
    }

    enum Kind: String, CaseIterable {
        case communication = "Communication"
        case productivity = "Productivity"
        case creative = "Creative"
        case media = "Media"
        case developer = "Developer"
        case utilities = "Utilities"
        case games = "Games"
        case other = "Other"

        var colorHex: String {
            switch self {
            case .communication: return "#30D158"
            case .productivity: return "#0A84FF"
            case .creative: return "#FF9F0A"
            case .media: return "#FF453A"
            case .developer: return "#BF5AF2"
            case .utilities: return "#8E8E93"
            case .games: return "#64D2FF"
            case .other: return "#8E8E93"
            }
        }
    }

    struct Suggestion: Identifiable {
        let kind: AppCatalog.Kind
        let apps: [Entry]
        var id: String { kind.rawValue }
    }

    @Published private(set) var entries: [Entry] = []
    @Published private(set) var loaded = false

    func load() {
        guard !loaded else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let found = Self.scan()
            DispatchQueue.main.async {
                self.entries = found
                self.loaded = true
            }
        }
    }

    /// Groups of at least three installed apps of the same kind that aren't already a group.
    func suggestions(excluding groups: [HuddleGroup], dismissed: Set<String>) -> [Suggestion] {
        let names = Set(groups.map { $0.name.lowercased() })
        return Kind.allCases.compactMap { kind in
            guard kind != .other, !dismissed.contains(kind.rawValue), !names.contains(kind.rawValue.lowercased())
            else { return nil }
            let grouped = Set(groups.flatMap { $0.apps.compactMap(\.bundleID) })
            let apps = entries.filter { $0.kind == kind && !grouped.contains($0.bundleID ?? "") }.prefix(8)
            return apps.count >= 3 ? Suggestion(kind: kind, apps: Array(apps)) : nil
        }
    }

    // MARK: Scanning

    private static func scan() -> [Entry] {
        let fm = FileManager.default
        let roots = ["/Applications", "/Applications/Utilities", "/System/Applications",
                     "/System/Applications/Utilities", NSHomeDirectory() + "/Applications"]
        var seen = Set<String>()
        var out: [Entry] = []
        for root in roots {
            guard let items = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for item in items where item.hasSuffix(".app") {
                let url = URL(fileURLWithPath: root).appendingPathComponent(item)
                let bundle = Bundle(url: url)
                let id = bundle?.bundleIdentifier
                // Skip Huddle's own tiles and duplicates.
                if let id, (id.hasPrefix("local.huddle.") || id.hasPrefix((Bundle.main.bundleIdentifier ?? "") + ".")) || seen.contains(id) { continue }
                if let id { seen.insert(id) }
                let name = fm.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
                let category = bundle?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String
                out.append(Entry(url: url, name: name, bundleID: id, kind: kind(for: id, category: category)))
            }
        }
        return out.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static let known: [String: Kind] = [
        "com.apple.MobileSMS": .communication, "com.apple.mail": .communication, "com.apple.FaceTime": .communication,
        "com.apple.AddressBook": .communication, "com.apple.mobilephone": .communication,
        "com.microsoft.Outlook": .communication, "com.microsoft.teams2": .communication,
        "com.tinyspeck.slackmacgap": .communication, "com.hnc.Discord": .communication,
        "com.apple.Notes": .productivity, "com.apple.reminders": .productivity, "com.apple.iCal": .productivity,
        "com.apple.iWork.Pages": .productivity, "com.apple.iWork.Numbers": .productivity,
        "com.apple.iWork.Keynote": .productivity, "com.microsoft.Word": .productivity,
        "com.microsoft.Excel": .productivity, "com.microsoft.onenote.mac": .productivity,
        "com.apple.freeform": .productivity, "com.apple.journal": .productivity,
        "com.apple.Photos": .creative, "com.apple.garageband10": .creative, "com.apple.iMovieApp": .creative,
        "com.apple.GenerativePlaygroundApp": .creative, "com.apple.PhotoBooth": .creative,
        "com.apple.Music": .media, "com.apple.TV": .media, "com.apple.podcasts": .media,
        "com.apple.iBooksX": .media, "com.apple.QuickTimePlayerX": .media, "tv.plex.desktop": .media,
        "com.apple.dt.Xcode": .developer, "com.apple.Terminal": .developer, "com.apple.dt.Instruments": .developer,
        "com.apple.FileMerge": .developer, "com.apple.Console": .developer, "com.apple.AccessibilityInspector": .developer,
        "com.apple.CreateML": .developer, "com.apple.IconComposer": .developer,
        "com.apple.ActivityMonitor": .utilities, "com.apple.DiskUtility": .utilities,
        "com.apple.systempreferences": .utilities, "com.apple.calculator": .utilities, "com.apple.clock": .utilities,
        "com.apple.Passwords": .utilities, "com.apple.Preview": .utilities, "com.apple.TextEdit": .utilities,
        "com.apple.ColorSyncUtility": .utilities, "com.apple.DigitalColorMeter": .utilities,
        "com.apple.grapher": .utilities, "com.apple.ScriptEditor2": .developer,
        "com.apple.Automator": .utilities, "com.apple.AudioMIDISetup": .utilities,
        "com.apple.Chess": .games, "com.apple.games": .games,
    ]

    private static func kind(for id: String?, category: String?) -> Kind {
        if let id, let k = known[id] { return k }
        switch category ?? "" {
        case let c where c.contains("social-networking"): return .communication
        case let c where c.contains("productivity") || c.contains("business") || c.contains("finance") || c.contains("education"): return .productivity
        case let c where c.contains("graphics-design") || c.contains("photography") || c.contains("video"): return .creative
        case let c where c.contains("music") || c.contains("entertainment"): return .media
        case let c where c.contains("developer-tools"): return .developer
        case let c where c.contains("utilities"): return .utilities
        case let c where c.contains("games"): return .games
        default: return .other
        }
    }
}
