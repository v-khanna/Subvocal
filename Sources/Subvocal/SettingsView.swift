import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @ObservedObject var speech: SpeechEngine
    @ObservedObject var hotkey: HotkeyManager
    @ObservedObject var textCapture: TextCaptureManager
    @AppStorage("launchAtLogin") private var launchAtLogin = false

    var body: some View {
        Form {
            Section("Accessibility") {
                HStack {
                    Image(systemName: textCapture.hasAccessibilityPermission
                        ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundColor(textCapture.hasAccessibilityPermission ? .green : .red)
                    Text(textCapture.hasAccessibilityPermission
                        ? "Accessibility access granted"
                        : "Accessibility access required")
                    Spacer()
                    if !textCapture.hasAccessibilityPermission {
                        Button("Open Settings") {
                            NSWorkspace.shared.open(
                                URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                            )
                        }
                    }
                }
            }

            Section("Keyboard Shortcut") {
                HStack {
                    Text("Read Selection:")
                    Spacer()
                    Text(hotkey.displayString)
                        .font(.system(.body, design: .monospaced))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color.secondary.opacity(0.1))
                        )
                }
                Text("Default: ⌘⇧R")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section("Voice") {
                if speech.isModelLoaded {
                    Picker("Voice", selection: $speech.selectedVoice) {
                        ForEach(speech.availableVoices, id: \.self) { voice in
                            Text(voice).tag(voice)
                        }
                    }

                    Button("Preview Voice") {
                        speech.speak("The quick brown fox jumps over the lazy dog.")
                    }
                    .disabled(speech.isSpeaking)
                } else if speech.isLoading {
                    HStack {
                        ProgressView()
                            .scaleEffect(0.7)
                        Text(speech.loadingStatus)
                            .foregroundColor(.secondary)
                    }
                } else {
                    Button("Download Voice Model") {
                        Task { await speech.loadModel() }
                    }
                }
            }

            Section("Speed") {
                HStack {
                    Text("0.5x")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Slider(
                        value: Binding(
                            get: { Double(speech.speechRate) },
                            set: { speech.speechRate = Float($0) }
                        ),
                        in: 0.5...2.0,
                        step: 0.1
                    )
                    Text("2.0x")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Text("Current: \(String(format: "%.1fx", speech.speechRate))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section("General") {
                Toggle("Launch at Login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        setLaunchAtLogin(newValue)
                    }
            }

            Section {
                HStack {
                    Text("Subvocal v1.0.0")
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("Kokoro-82M via CoreML")
                        .foregroundColor(.secondary)
                }
                .font(.caption)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 400, minHeight: 350)
        .padding()
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Launch at login error: \(error)")
        }
    }
}
