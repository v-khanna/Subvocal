import SwiftUI

@main
struct SubvocalApp: App {
    var body: some Scene {
        MenuBarExtra("Subvocal", systemImage: "waveform") {
            Text("Subvocal")
                .padding()
            Divider()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}
