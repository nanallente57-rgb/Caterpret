import Carbon.HIToolbox

/// Global shortcuts through Carbon's RegisterEventHotKey: the system delivers only the registered
/// combination to this app, so no Accessibility or Input Monitoring permission is involved.
/// Uses the event dispatcher target, as the widely used HotKey/MASShortcut libraries do.
final class HotKeys {
    private var refs: [EventHotKeyRef] = []
    private var actions: [UInt32: () -> Void] = [:]
    private var handler: EventHandlerRef?

    /// Called from applicationDidFinishLaunching, once the app's event loop exists.
    func start() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetEventDispatcherTarget(), { _, event, user in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            let me = Unmanaged<HotKeys>.fromOpaque(user!).takeUnretainedValue()
            Diag.log("hotkey \(id.id) pressed")
            DispatchQueue.main.async { me.actions[id.id]?() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
        Diag.log("hotkey handler installed status=\(status)")
    }

    /// Returns false if the combination could not be registered.
    @discardableResult
    func register(keyCode: Int, modifiers: Int, action: @escaping () -> Void) -> Bool {
        let id = UInt32(actions.count + 1)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), EventHotKeyID(signature: OSType(0x46536E70), id: id),
                                         GetEventDispatcherTarget(), 0, &ref)
        guard status == noErr, let ref else { Diag.log("RegisterEventHotKey failed \(status)"); return false }
        refs.append(ref)
        actions[id] = action
        return true
    }
}
