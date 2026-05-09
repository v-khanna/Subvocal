import AppKit
import Combine

@MainActor
final class HotkeyManager: ObservableObject {
    @Published var shortcutKey: String
    @Published var shortcutModifiers: NSEvent.ModifierFlags

    private var eventMonitor: Any?
    private var action: (() -> Void)?

    init() {
        let savedKey = UserDefaults.standard.string(forKey: "shortcutKey") ?? "R"
        let savedMods = UserDefaults.standard.integer(forKey: "shortcutModifiers")

        self.shortcutKey = savedKey
        self.shortcutModifiers = savedMods != 0
            ? NSEvent.ModifierFlags(rawValue: UInt(savedMods))
            : [.command, .shift]
    }

    var displayString: String {
        var parts: [String] = []
        if shortcutModifiers.contains(.control) { parts.append("⌃") }
        if shortcutModifiers.contains(.option) { parts.append("⌥") }
        if shortcutModifiers.contains(.shift) { parts.append("⇧") }
        if shortcutModifiers.contains(.command) { parts.append("⌘") }
        parts.append(shortcutKey.uppercased())
        return parts.joined()
    }

    func startMonitoring(action: @escaping () -> Void) {
        self.action = action
        stopMonitoring()

        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return }
            self.handleKeyEvent(event)
        }
    }

    func stopMonitoring() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    func updateShortcut(key: String, modifiers: NSEvent.ModifierFlags) {
        shortcutKey = key
        shortcutModifiers = modifiers
        UserDefaults.standard.set(key, forKey: "shortcutKey")
        UserDefaults.standard.set(Int(modifiers.rawValue), forKey: "shortcutModifiers")

        if let action = action {
            startMonitoring(action: action)
        }
    }

    private func handleKeyEvent(_ event: NSEvent) {
        let keyChar = event.charactersIgnoringModifiers?.uppercased() ?? ""
        let relevantMods: NSEvent.ModifierFlags = [.command, .shift, .option, .control]
        let pressed = event.modifierFlags.intersection(relevantMods)

        if keyChar == shortcutKey.uppercased() && pressed == shortcutModifiers.intersection(relevantMods) {
            action?()
        }
    }

    deinit {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }
}
