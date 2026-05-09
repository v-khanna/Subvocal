import SwiftUI

@main
struct SubvocalApp: App {
    @StateObject private var speech = SpeechEngine()
    @StateObject private var textCapture = TextCaptureManager()
    @StateObject private var hotkey = HotkeyManager()

    var body: some Scene {
        MenuBarExtra("Subvocal", systemImage: "waveform") {
            MenuBarView(speech: speech, textCapture: textCapture, hotkey: hotkey)
                .onAppear {
                    setupHotkey()
                    Task { await speech.loadModel() }
                }
                .onReceive(NotificationCenter.default.publisher(for: .openSettings)) { _ in
                    NSApp.activate(ignoringOtherApps: true)
                    if let window = NSApplication.shared.windows.first(where: {
                        $0.identifier?.rawValue.contains("settings") == true
                    }) {
                        window.makeKeyAndOrderFront(nil)
                    }
                }
        }
        .menuBarExtraStyle(.window)

        Window("Subvocal Settings", id: "settings") {
            SettingsView(speech: speech, hotkey: hotkey, textCapture: textCapture)
        }
        .defaultSize(width: 450, height: 400)
        .windowResizability(.contentSize)
    }

    private func setupHotkey() {
        hotkey.startMonitoring {
            guard let text = textCapture.captureSelectedText() else { return }
            speech.speak(text)
        }
    }
}
