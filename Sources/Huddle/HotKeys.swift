import Carbon

/// Global shortcuts ⌃⌥1 … ⌃⌥9, one per group in sidebar order. Needs no permission.
final class HotKeys {
    private var refs: [EventHotKeyRef?] = []
    private var handler: EventHandlerRef?
    private let action: (Int) -> Void
    // Key codes for the 1–9 keys on the main keyboard.
    private let codes: [UInt32] = [18, 19, 20, 21, 23, 22, 26, 28, 25]

    init(action: @escaping (Int) -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, user in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            if let user {
                let me = Unmanaged<HotKeys>.fromOpaque(user).takeUnretainedValue()
                DispatchQueue.main.async { me.action(Int(id.id) - 1) }
            }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func register(count: Int) {
        unregister()
        for i in 0..<min(count, codes.count) {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: OSType(0x4844_4C45), id: UInt32(i + 1)) // "HDLE"
            RegisterEventHotKey(codes[i], UInt32(controlKey | optionKey), id, GetApplicationEventTarget(), 0, &ref)
            refs.append(ref)
        }
    }

    func unregister() {
        refs.compactMap { $0 }.forEach { UnregisterEventHotKey($0) }
        refs = []
    }
}
