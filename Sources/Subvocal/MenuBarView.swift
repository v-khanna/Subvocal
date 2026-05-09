import SwiftUI

struct MenuBarView: View {
    @ObservedObject var speech: SpeechEngine
    @ObservedObject var textCapture: TextCaptureManager
    @ObservedObject var hotkey: HotkeyManager

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header
            HStack {
                Image(systemName: "waveform")
                Text("Subvocal")
                    .font(.headline)
                Spacer()
                Button(action: openSettings) {
                    Image(systemName: "gearshape.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)

            Divider()

            // Accessibility warning
            if !textCapture.hasAccessibilityPermission {
                Button(action: { textCapture.requestAccessibilityPermission() }) {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text("Grant Accessibility Access")
                    }
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)

                Divider()
            }

            // Model loading state
            if !speech.isModelLoaded {
                if speech.isLoading {
                    HStack {
                        ProgressView()
                            .scaleEffect(0.7)
                        Text(speech.loadingStatus)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                } else {
                    Button(action: { Task { await speech.loadModel() } }) {
                        Label("Download Voice Model", systemImage: "arrow.down.circle")
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 12)
                }

                Divider()
            }

            // Read Selection
            Button(action: readSelection) {
                HStack {
                    Label("Read Selection", systemImage: "play.fill")
                    Spacer()
                    Text(hotkey.displayString)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.secondary.opacity(0.1))
                        )
                }
            }
            .buttonStyle(.plain)
            .disabled(!speech.isModelLoaded)
            .padding(.horizontal, 12)

            // Playback controls
            if speech.isSpeaking {
                HStack {
                    Spacer()
                    Button(action: { speech.stop() }) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 14))
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 12)
            }

            Divider()

            // Voice picker
            if speech.isModelLoaded {
                Picker("Voice", selection: $speech.selectedVoice) {
                    ForEach(speech.availableVoices, id: \.self) { voice in
                        Text(voice).tag(voice)
                    }
                }
                .pickerStyle(.menu)
                .padding(.horizontal, 12)
            }

            // Speed slider
            HStack {
                Text("Speed")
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
                Text(String(format: "%.1fx", speech.speechRate))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(width: 30)
            }
            .padding(.horizontal, 12)

            Divider()

            // Error display
            if let error = textCapture.error {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.orange)
                    .padding(.horizontal, 12)
            }

            // Quit
            Button(action: { NSApplication.shared.terminate(nil) }) {
                Label("Quit Subvocal", systemImage: "power")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
        .frame(width: 280)
    }

    private func readSelection() {
        guard let text = textCapture.captureSelectedText() else { return }
        speech.speak(text)
    }

    private func openSettings() {
        NotificationCenter.default.post(name: .openSettings, object: nil)
    }
}

extension Notification.Name {
    static let openSettings = Notification.Name("openSettings")
}
