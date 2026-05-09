import AudioCommon
import Foundation
import KokoroTTS

@MainActor
final class SpeechEngine: ObservableObject {
    @Published var isModelLoaded = false
    @Published var isLoading = false
    @Published var loadingStatus = ""
    @Published var isSpeaking = false
    @Published var selectedVoice: String {
        didSet { UserDefaults.standard.set(selectedVoice, forKey: "selectedVoice") }
    }
    @Published var speechRate: Float {
        didSet { UserDefaults.standard.set(Double(speechRate), forKey: "speechRate") }
    }

    private var model: KokoroTTSModel?
    private let player = StreamingAudioPlayer()
    private var synthesisTask: Task<Void, Never>?

    var availableVoices: [String] {
        model?.availableVoices ?? []
    }

    init() {
        self.selectedVoice = UserDefaults.standard.string(forKey: "selectedVoice") ?? KokoroTTSModel.defaultVoice
        let savedRate = UserDefaults.standard.double(forKey: "speechRate")
        self.speechRate = savedRate > 0 ? Float(savedRate) : 1.0
    }

    func loadModel() async {
        guard !isLoading && !isModelLoaded else { return }
        isLoading = true
        loadingStatus = "Downloading model..."

        do {
            let loadedModel = try await KokoroTTSModel.fromPretrained { [weak self] progress, status in
                DispatchQueue.main.async {
                    self?.loadingStatus = status.isEmpty
                        ? "Downloading... \(Int(progress * 100))%"
                        : "\(status) (\(Int(progress * 100))%)"
                }
            }

            model = loadedModel
            isModelLoaded = true
            loadingStatus = ""

            if !availableVoices.contains(selectedVoice) {
                selectedVoice = availableVoices.first ?? KokoroTTSModel.defaultVoice
            }
        } catch {
            loadingStatus = "Failed: \(error.localizedDescription)"
        }

        isLoading = false
    }

    func speak(_ text: String) {
        stop()
        guard let model = model, !text.isEmpty else { return }

        isSpeaking = true

        let voice = selectedVoice
        let speed = speechRate

        synthesisTask = Task.detached { [weak self] in
            do {
                let samples = try model.synthesize(text: text, voice: voice, speed: speed)

                guard !samples.isEmpty else {
                    await MainActor.run { self?.isSpeaking = false }
                    return
                }

                let player = await MainActor.run { self?.player }
                guard let player = player else { return }

                player.ensureStandaloneEngine()
                player.resetGeneration()
                try player.play(samples: samples, sampleRate: KokoroTTSModel.outputSampleRate)
                player.markGenerationComplete()

                // Wait for playback to finish
                while player.isPlaying {
                    try? await Task.sleep(for: .milliseconds(100))
                }
            } catch {
                print("Speech error: \(error)")
            }

            await MainActor.run { self?.isSpeaking = false }
        }
    }

    func stop() {
        synthesisTask?.cancel()
        synthesisTask = nil
        player.stop()
        isSpeaking = false
    }
}
