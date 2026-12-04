import AppKit
import SwiftUI

/// One app inside a group. Saved by bundle ID so it survives updates and moves.
struct AppRef: Codable, Hashable, Identifiable {
    var bundleID: String?
    var path: String
    var name: String

    var id: String { bundleID ?? path }

    init?(url: URL) {
        guard url.pathExtension == "app" else { return nil }
        bundleID = Bundle(url: url)?.bundleIdentifier
        path = url.path
        name = FileManager.default.displayName(atPath: url.path)
            .replacingOccurrences(of: ".app", with: "")
    }

    /// Where the app lives right now (nil if it was deleted).
    var resolvedURL: URL? {
        if let b = bundleID, let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: b) {
            return u
        }
        return FileManager.default.fileExists(atPath: path) ? URL(fileURLWithPath: path) : nil
    }

    var isMissing: Bool { resolvedURL == nil }

    var icon: NSImage {
        if let u = resolvedURL { return NSWorkspace.shared.icon(forFile: u.path) }
        return NSImage(systemSymbolName: "questionmark.app.dashed", accessibilityDescription: "Missing app")!
    }
}

struct HuddleGroup: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var colorHex: String = "#0A84FF"
    var showNames: Bool = true
    var apps: [AppRef] = []
    /// Set when the group is shown on the desktop; nil keeps it off the desktop.
    var desktop: DesktopFolder? = nil

    /// On the desktop right now. Removing keeps the folder's look and position for next time.
    var isOnDesktop: Bool { desktop != nil && desktop?.hidden != true }
}

/// How and where a group appears on the desktop. Optional fields keep older files loading.
struct DesktopFolder: Codable, Hashable {
    /// Folder origin for each display, keyed by the display's UUID, relative to that display.
    var positions: [String: CGPoint] = [:]
    /// Set when removed from the desktop, so its look and position come back with it.
    var hidden: Bool?
    /// Folder colour; nil uses the group's colour.
    var colorHex: String?
    /// 0 is solid colour, 0.9 is almost clear glass.
    var transparency: Double?
    var icon: FolderIcon?
    /// SF Symbol name when icon is .symbol.
    var symbol: String?
    /// File name inside Application Support/Huddle/Icons when icon is .image.
    var imageFile: String?
    var size: FolderSize?

    var resolvedIcon: FolderIcon { icon ?? .apps }
    var resolvedSize: FolderSize { size ?? .medium }
    var resolvedTransparency: Double { transparency ?? 0.35 }
    func color(for group: HuddleGroup) -> String { colorHex ?? group.colorHex }

    var image: NSImage? {
        imageFile.flatMap { NSImage(contentsOf: DesktopFolder.iconsFolder.appendingPathComponent($0)) }
    }

    static var iconsFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Huddle/Icons", isDirectory: true)
    }
}

enum FolderIcon: String, Codable, CaseIterable, Identifiable {
    case apps, folder, symbol, app, image
    var id: String { rawValue }
    var title: String {
        switch self {
        case .apps: "Apps"
        case .folder: "Folder"
        case .symbol: "Symbol"
        case .app: "First App"
        case .image: "Your Image"
        }
    }
}

enum FolderSize: String, Codable, CaseIterable, Identifiable {
    case small, medium, large
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    /// Icon side in points.
    var icon: CGFloat { self == .small ? 52 : self == .medium ? 68 : 88 }
    /// The window that holds icon and name.
    var cell: CGSize { CGSize(width: icon + 40, height: icon + 40) }
}

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let v = UInt64(s, radix: 16) ?? 0x0A84FF
        self.init(red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255)
    }
}

let groupPalette = ["#0A84FF", "#30D158", "#FF9F0A", "#FF453A", "#BF5AF2", "#64D2FF", "#8E8E93"]
