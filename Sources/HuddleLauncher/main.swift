import AppKit

// A group's Dock tile. It never shows a window: it tells Huddle what happened, then quits.
//   click         -> huddle://open?group=ID
//   option-click  -> huddle://launchall?group=ID
//   drop apps     -> huddle://add?group=ID&path=...&path=...

final class LauncherDelegate: NSObject, NSApplicationDelegate {
    private var handled = false
    private let groupID = Bundle.main.object(forInfoDictionaryKey: "HuddleGroupID") as? String ?? ""

    func application(_ application: NSApplication, open urls: [URL]) {
        handled = true
        send("add", extra: urls.map { URLQueryItem(name: "path", value: $0.path) })
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let option = NSEvent.modifierFlags.contains(.option)
        // Dropped files arrive just after launch, so wait a moment before treating it as a click.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            if !self.handled { self.send(option ? "launchall" : "open") }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !handled { send("open") }
        return false
    }

    private func send(_ action: String, extra: [URLQueryItem] = []) {
        handled = true
        var c = URLComponents()
        c.scheme = "huddle"
        c.host = action
        c.queryItems = [URLQueryItem(name: "group", value: groupID)] + extra
        if let url = c.url { NSWorkspace.shared.open(url) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { NSApp.terminate(nil) }
    }
}

let app = NSApplication.shared
let delegate = LauncherDelegate()
app.delegate = delegate
app.run()
