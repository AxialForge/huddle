import AppKit
import CoreServices
import CoreImage

/// Builds, updates and removes the small launcher app that stands for a group in the Dock.
enum DockTiles {
    static let folder: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Huddle/Launchers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    /// The launcher program shipped inside Huddle.app/Contents/Resources.
    static var template: URL? { Bundle.main.url(forResource: "HuddleLauncher", withExtension: nil) }

    /// Path never changes, even when the group is renamed, so the Dock tile keeps working.
    static func url(for g: HuddleGroup) -> URL {
        folder.appendingPathComponent("Huddle-\(g.id.uuidString.prefix(8)).app", isDirectory: true)
    }

    static func exists(_ g: HuddleGroup) -> Bool {
        FileManager.default.fileExists(atPath: url(for: g).path)
    }

    enum TileError: LocalizedError {
        case noTemplate, tool(String)
        var errorDescription: String? {
            switch self {
            case .noTemplate: return "The launcher template is missing. Build Huddle with build.sh."
            case .tool(let t): return "\(t) failed."
            }
        }
    }

    static func build(_ g: HuddleGroup) throws {
        guard let template else { throw TileError.noTemplate }
        let fm = FileManager.default
        let app = url(for: g)
        let contents = app.appendingPathComponent("Contents")
        let macOS = contents.appendingPathComponent("MacOS")
        let res = contents.appendingPathComponent("Resources")
        let lproj = res.appendingPathComponent("en.lproj")

        try? fm.removeItem(at: app)
        try fm.createDirectory(at: macOS, withIntermediateDirectories: true)
        try fm.createDirectory(at: lproj, withIntermediateDirectories: true)
        try fm.copyItem(at: template, to: macOS.appendingPathComponent("HuddleLauncher"))

        let info: [String: Any] = [
            "CFBundleExecutable": "HuddleLauncher",
            "CFBundleIdentifier": "\(Bundle.main.bundleIdentifier ?? "io.github.axialforge.huddle").group.\(g.id.uuidString.lowercased())",
            "CFBundleName": g.name,
            "CFBundleDisplayName": g.name,
            "CFBundlePackageType": "APPL",
            "CFBundleIconFile": "AppIcon",
            "CFBundleShortVersionString": "1.0",
            "CFBundleVersion": String(Int(Date().timeIntervalSince1970)),
            "LSMinimumSystemVersion": "14.0",
            "LSUIElement": true,
            "LSHasLocalizedDisplayName": true,
            "HuddleGroupID": g.id.uuidString,
            // Lets the Dock accept apps dropped on the tile. Rank "None" so it never
            // becomes the default way to open apps.
            "CFBundleDocumentTypes": [[
                "CFBundleTypeName": "Application",
                "CFBundleTypeRole": "Viewer",
                "LSHandlerRank": "None",
                "LSItemContentTypes": ["com.apple.application-bundle"]
            ]]
        ]
        let plist = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try plist.write(to: contents.appendingPathComponent("Info.plist"))

        // The Dock shows this name, so renaming a group never has to move the file.
        let safe = g.name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let strings = "\"CFBundleDisplayName\" = \"\(safe)\";\n\"CFBundleName\" = \"\(safe)\";\n"
        try strings.write(to: lproj.appendingPathComponent("InfoPlist.strings"), atomically: true, encoding: .utf8)

        try IconRenderer.writeICNS(apps: g.apps, hex: g.colorHex,
                                   theme: UserDefaults.standard.bool(forKey: "tilesIgnoreTheme") ? .regular(dark: false) : TileTheme.current(),
                                   to: res.appendingPathComponent("AppIcon.icns"))
        try run("/usr/bin/codesign", ["--force", "--sign", "-", app.path], name: "Signing the tile")

        // Ask macOS to re-read the name and icon.
        LSRegisterURL(app as CFURL, true)
        NSWorkspace.shared.noteFileSystemChanged(app.path)
    }

    static func remove(_ g: HuddleGroup) {
        try? FileManager.default.removeItem(at: url(for: g))
    }

    static func isInDock(_ g: HuddleGroup) -> Bool {
        guard let items = CFPreferencesCopyAppValue("persistent-apps" as CFString, "com.apple.dock" as CFString) as? [[String: Any]]
        else { return false }
        let target = url(for: g).standardizedFileURL.path
        return items.contains { item in
            guard let tile = item["tile-data"] as? [String: Any],
                  let file = tile["file-data"] as? [String: Any],
                  let s = file["_CFURLString"] as? String,
                  let u = URL(string: s) else { return false }
            return u.standardizedFileURL.path == target
        }
    }

    /// Adds the tile to the end of the Dock's app section, then restarts the Dock to show it.
    static func addToDock(_ g: HuddleGroup) throws {
        guard !isInDock(g) else { return }
        var items = dockApps()
        items.append(["tile-data": [
            "file-data": ["_CFURLString": url(for: g).absoluteString, "_CFURLStringType": 15],
            "file-label": g.name
        ] as [String: Any], "tile-type": "file-tile"])
        try saveDockApps(items)
    }

    /// Takes the tile out of the Dock (the Dock restarts briefly).
    static func removeFromDock(_ g: HuddleGroup) {
        let target = url(for: g).standardizedFileURL.path
        var items = dockApps()
        let before = items.count
        items.removeAll { item in
            guard let tile = item["tile-data"] as? [String: Any],
                  let file = tile["file-data"] as? [String: Any],
                  let s = file["_CFURLString"] as? String, let u = URL(string: s) else { return false }
            return u.standardizedFileURL.path == target
        }
        if items.count != before { try? saveDockApps(items) }
    }

    /// The Dock caches each tile's icon and label inside its entry, so a redrawn icon or a new
    /// name only shows once the entry is replaced with a fresh one. Restarts the Dock once.
    static func refreshInDock(_ groups: [HuddleGroup]) {
        var items = dockApps()
        var changed = false
        for g in groups {
            let target = url(for: g).standardizedFileURL.path
            for i in items.indices {
                guard let tile = items[i]["tile-data"] as? [String: Any],
                      let file = tile["file-data"] as? [String: Any],
                      let s = file["_CFURLString"] as? String, let u = URL(string: s),
                      u.standardizedFileURL.path == target else { continue }
                items[i] = ["tile-data": [
                    "file-data": ["_CFURLString": url(for: g).absoluteString, "_CFURLStringType": 15],
                    "file-label": g.name
                ] as [String: Any], "tile-type": "file-tile"]
                changed = true
            }
        }
        if changed { try? saveDockApps(items) }
    }

    /// Refreshes the entry only if the Dock's label differs from the group name.
    static func updateDockLabel(_ g: HuddleGroup) {
        fixStaleLabels([g])
    }

    /// Replaces every entry whose Dock label differs from its group's name, in one Dock restart.
    /// Run at launch too, because the Dock can rewrite an entry with the tile's file name.
    static func fixStaleLabels(_ groups: [HuddleGroup]) {
        let items = dockApps()
        let stale = groups.filter { g in
            let target = url(for: g).standardizedFileURL.path
            return items.contains { item in
                guard let tile = item["tile-data"] as? [String: Any],
                      let file = tile["file-data"] as? [String: Any],
                      let s = file["_CFURLString"] as? String, let u = URL(string: s),
                      u.standardizedFileURL.path == target else { return false }
                return tile["file-label"] as? String != g.name
            }
        }
        if !stale.isEmpty { refreshInDock(stale) }
    }

    private static func dockApps() -> [[String: Any]] {
        CFPreferencesAppSynchronize("com.apple.dock" as CFString)
        return CFPreferencesCopyAppValue("persistent-apps" as CFString, "com.apple.dock" as CFString) as? [[String: Any]] ?? []
    }

    /// Never write the Dock back unless it was read: an unreadable or empty Dock would be replaced.
    private static var dockReadable: Bool {
        CFPreferencesAppSynchronize("com.apple.dock" as CFString)
        let items = CFPreferencesCopyAppValue("persistent-apps" as CFString, "com.apple.dock" as CFString) as? [[String: Any]]
        return !(items ?? []).isEmpty
    }

    private static func saveDockApps(_ items: [[String: Any]]) throws {
        guard dockReadable else { throw TileError.tool("Reading your Dock (nothing was changed)") }
        CFPreferencesSetAppValue("persistent-apps" as CFString, items as CFArray, "com.apple.dock" as CFString)
        CFPreferencesAppSynchronize("com.apple.dock" as CFString)
        try run("/usr/bin/killall", ["Dock"], name: "Restarting the Dock")
    }

    @discardableResult
    static func run(_ tool: String, _ args: [String], name: String) throws -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        if p.terminationStatus != 0 { throw TileError.tool(name) }
        return p.terminationStatus
    }
}

/// The icon style chosen in System Settings → Appearance (Default, Dark, Clear, Tinted).
enum TileTheme: Equatable {
    case regular(dark: Bool)
    case clear(dark: Bool)
    case tinted(dark: Bool, tint: NSColor)

    /// Reads the system's icon style. "Automatic" variants follow Light/Dark mode.
    static func current() -> TileTheme {
        let raw = (UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleIconAppearanceTheme"] as? String) ?? "RegularAutomatic"
        let systemDark = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleInterfaceStyle"] as? String == "Dark"
        let dark = raw.hasSuffix("Dark") || (raw.hasSuffix("Automatic") && systemDark)
        if raw.hasPrefix("Clear") { return .clear(dark: dark) }
        if raw.hasPrefix("Tinted") {
            return .tinted(dark: dark, tint: NSColor.controlAccentColor.usingColorSpace(.sRGB) ?? .systemBlue)
        }
        return .regular(dark: dark)
    }

    /// Short text that changes whenever the look changes; used to spot theme switches.
    var signature: String {
        switch self {
        case .regular(let d): return "regular-\(d)"
        case .clear(let d): return "clear-\(d)"
        case .tinted(let d, let t): return "tinted-\(d)-\(t.redComponent)-\(t.greenComponent)-\(t.blueComponent)"
        }
    }
}

/// Draws a tile icon: a rounded square styled to match the system icon theme,
/// holding up to four app icons (or empty slots when the group is new).
enum IconRenderer {
    static func png(apps: [AppRef], hex: String, px: Int, theme: TileTheme = .regular(dark: false)) -> Data? {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        defer { NSGraphicsContext.restoreGraphicsState() }

        let s = CGFloat(px)
        let inset = s * 0.1   // Apple's icon grid leaves about 10% around the body
        let body = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
        let radius = body.width * 0.225
        let shape = NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius)
        let base = nsColor(hex)

        // Background for each style.
        switch theme {
        case .regular(false):
            NSGradient(starting: base.blended(withFraction: 0.82, of: .white) ?? .white,
                       ending: base.blended(withFraction: 0.55, of: .white) ?? .lightGray)?.draw(in: shape, angle: -90)
        case .regular(true):
            let top = NSColor(srgbRed: 0.20, green: 0.20, blue: 0.22, alpha: 1)
            let bottom = NSColor(srgbRed: 0.09, green: 0.09, blue: 0.10, alpha: 1)
            NSGradient(starting: top.blended(withFraction: 0.18, of: base) ?? top, ending: bottom)?.draw(in: shape, angle: -90)
        case .clear(let dark):
            (dark ? NSColor.black.withAlphaComponent(0.38) : NSColor.white.withAlphaComponent(0.42)).setFill()
            shape.fill()
            NSGradient(starting: NSColor.white.withAlphaComponent(dark ? 0.14 : 0.35),
                       ending: NSColor.white.withAlphaComponent(0))?.draw(in: shape, angle: -90)
        case .tinted(let dark, let tint):
            let top = dark ? NSColor(srgbRed: 0.13, green: 0.13, blue: 0.14, alpha: 1)
                           : (tint.blended(withFraction: 0.85, of: .white) ?? .white)
            let bottom = dark ? NSColor(srgbRed: 0.06, green: 0.06, blue: 0.07, alpha: 1)
                              : (tint.blended(withFraction: 0.65, of: .white) ?? .lightGray)
            NSGradient(starting: top, ending: bottom)?.draw(in: shape, angle: -90)
        }
        // Thin light edge, like system icons.
        let edge = NSBezierPath(roundedRect: body.insetBy(dx: s * 0.004, dy: s * 0.004), xRadius: radius, yRadius: radius)
        edge.lineWidth = max(1, s * 0.006)
        NSColor.white.withAlphaComponent(theme.isDarkish ? 0.18 : 0.5).setStroke()
        edge.stroke()

        let pad = body.width * 0.09
        let gap = body.width * 0.05
        let cell = (body.width - 2 * pad - gap) / 2
        for i in 0..<4 {
            let col = CGFloat(i % 2), row = CGFloat(i / 2)
            let r = NSRect(x: body.minX + pad + col * (cell + gap),
                           y: body.maxY - pad - cell - row * (cell + gap),
                           width: cell, height: cell)
            if i < apps.count {
                draw(apps[i].icon, in: r, theme: theme)
            } else if apps.isEmpty || i < 4 {
                // Empty slot.
                let slot = NSBezierPath(roundedRect: r.insetBy(dx: r.width * 0.08, dy: r.width * 0.08),
                                        xRadius: r.width * 0.22, yRadius: r.width * 0.22)
                (theme.isDarkish ? NSColor.white.withAlphaComponent(0.10) : NSColor.black.withAlphaComponent(0.07)).setFill()
                slot.fill()
            }
        }
        return rep.representation(using: .png, properties: [:])
    }

    /// Draws one app icon; in Tinted style it becomes a single-colour version, like the Dock does.
    private static func draw(_ icon: NSImage, in r: NSRect, theme: TileTheme) {
        guard case .tinted(let dark, let tint) = theme,
              let cg = icon.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            icon.draw(in: r)
            return
        }
        let ci = CIImage(cgImage: cg)
        let mono = ci.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0,
                                                                     kCIInputContrastKey: 1.1])
        let colored = mono.applyingFilter("CIColorMonochrome", parameters: [
            kCIInputColorKey: CIColor(color: dark ? tint : (tint.blended(withFraction: 0.25, of: .black) ?? tint)) ?? CIColor.blue,
            kCIInputIntensityKey: 1.0])
        let ctx = CIContext()
        if let out = ctx.createCGImage(colored, from: ci.extent) {
            NSImage(cgImage: out, size: r.size).draw(in: r)
        } else {
            icon.draw(in: r)
        }
    }

    static func writeICNS(apps: [AppRef], hex: String, theme: TileTheme = TileTheme.current(), to dest: URL) throws {
        let set = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString + ".iconset", isDirectory: true)
        try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: set) }
        for size in [16, 32, 128, 256, 512] {
            try png(apps: apps, hex: hex, px: size, theme: theme)?.write(to: set.appendingPathComponent("icon_\(size)x\(size).png"))
            try png(apps: apps, hex: hex, px: size * 2, theme: theme)?.write(to: set.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
        }
        try DockTiles.run("/usr/bin/iconutil", ["-c", "icns", set.path, "-o", dest.path], name: "Making the icon")
    }

    static func nsColor(_ hex: String) -> NSColor {
        let v = UInt64(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0x0A84FF
        return NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                       blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}

extension TileTheme {
    var isDarkish: Bool {
        switch self {
        case .regular(let d), .clear(let d): return d
        case .tinted(let d, _): return d
        }
    }
}
