# Subvocal

A macOS menu bar app that reads selected text aloud using natural-sounding AI voices. Fully offline, powered by [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) via Apple's CoreML framework.

*Subvocalization* is the inner voice you hear when reading. Subvocal makes it real.

## Features

- **Select & Read** — Select text in any app, press ⌘⇧R, hear it spoken
- **Natural Voices** — 54 Kokoro voices, dramatically better than macOS built-in TTS
- **Fully Offline** — Model runs locally on Apple Silicon. No cloud, no data sent anywhere
- **Menu Bar App** — Lives in your menu bar, invisible until needed
- **Configurable** — Custom hotkey, voice selection, speed control (0.5x–2.0x)

## Requirements

- macOS 15.0+ (Sequoia)
- Apple Silicon (M1, M2, M3, M4)
- ~600MB RAM for model (loaded on first use)

## Install

```bash
git clone https://github.com/v-khanna/Subvocal.git
cd Subvocal
./build.sh
open Subvocal.app
```

First launch will download the Kokoro-82M model (~300MB) from HuggingFace.

## Usage

1. **Grant Accessibility access** when prompted (required to read selected text from other apps)
2. **Select text** in any application
3. **Press ⌘⇧R** (or click "Read Selection" in the menu bar)
4. **Listen** — playback controls appear in the menu bar dropdown

## Configuration

Click the gear icon in the menu bar dropdown to open Settings:

- **Voice** — Choose from 54 Kokoro voices
- **Speed** — 0.5x to 2.0x playback speed
- **Hotkey** — Default ⌘⇧R
- **Launch at Login** — Start Subvocal automatically

## How It Works

Subvocal uses the macOS Accessibility API to capture selected text from any application, then synthesizes speech using [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) — an 82-million parameter text-to-speech model running locally through Apple's CoreML framework on the Neural Engine. All processing happens on-device.

Built with [speech-swift](https://github.com/soniqo/speech-swift) for CoreML-accelerated TTS.

## Tech Stack

- Swift 6 / SwiftUI
- [speech-swift](https://github.com/soniqo/speech-swift) (KokoroTTS + AudioCommon)
- macOS Accessibility API (AXUIElement)
- AVAudioEngine for playback
- Swift Package Manager

## License

MIT
