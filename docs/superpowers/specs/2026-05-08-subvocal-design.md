# Subvocal — Design Spec

**Date:** 2026-05-08
**Author:** Vir Khanna
**Status:** Draft

## What

A macOS menu bar app that reads selected text aloud using Kokoro-82M via Apple's MLX framework. Fully offline, Apple Silicon only.

Select text anywhere → press hotkey → hear it spoken in a natural voice.

## Why

- macOS built-in Speak Selection uses robotic voices
- Paid alternatives (Bantr $60, Speechify $139/yr) are closed-source
- No open-source macOS TTS reader uses modern neural voices
- Portfolio piece connecting voice AI work (NudgeAI) with native macOS development and on-device ML
- Daily driver for proofreading, accessibility, multitasking

## Name

**Subvocal** — cognitive science term for the inner voice when reading (subvocalization). This app externalizes it. Verified: zero namespace conflicts in TTS/voice space.

---

## Architecture

```
┌─────────────────────────────────────────┐
│              Subvocal.app               │
├──────────┬──────────┬───────────────────┤
│ TextCapture │ TTS Engine │   UI Layer   │
│ Manager     │ (Kokoro)   │              │
├──────────┼──────────┼───────────────────┤
│ AX API   │ KokoroTTS│ MenuBarExtra     │
│ Clipboard│ (speech- │ Settings Window  │
│ fallback │  swift)  │ Playback Controls│
│ Global   │ Audio    │                  │
│ Hotkey   │ Player   │                  │
└──────────┴──────────┴───────────────────┘
```

### Components

#### 1. SubvocalApp (entry point)
- `@main` SwiftUI App with `MenuBarExtra`
- No dock icon (LSUIElement = true, menu bar only)
- Manages lifecycle of all managers

#### 2. TextCaptureManager
Cherry-picked from motaterry/text-listener-app, stripped to essentials:
- `captureSelectedText()` — AX accessibility API to get selected text from frontmost app
  - `AXUIElementCreateApplication(pid)` → `kAXFocusedUIElementAttribute` → `kAXSelectedTextAttribute`
  - Recursive search through window children if focused element has no selection
  - Clipboard fallback if AX fails
- Accessibility permission check via `AXIsProcessTrustedWithOptions`
- No auto-read polling, no mouse monitoring, no debouncing timers — just capture on demand when hotkey fires

#### 3. HotkeyManager
- `NSEvent.addGlobalMonitorForEvents(matching: .keyDown)` for global hotkey
- Default: `⌘⇧R` (Cmd+Shift+R)
- Configurable via Settings, persisted to UserDefaults
- Displays shortcut string (e.g. "⌘⇧R") in menu bar UI

#### 4. SpeechEngine
The core TTS wrapper around speech-swift's KokoroTTS:
- `loadModel()` — lazy-loads Kokoro-82M on first use via `KokoroTTSModel.fromPretrained()`
  - Model downloads from HuggingFace on first run (~300MB), cached to `~/Library/Caches/`
  - Shows download progress in menu bar
  - Model stays resident in memory (~600MB) for instant subsequent reads
- `speak(text:voice:)` — synthesizes text to audio samples, plays via `StreamingAudioPlayer`
  - Runs synthesis on background thread to avoid blocking UI
  - Returns `[Float]` samples at 24kHz
- `stop()` — stops playback immediately
- `pause()` / `resume()` — playback control
- `voices` — list of available Kokoro voices (54 total)
- `selectedVoice` — persisted to UserDefaults

#### 5. AudioPlayer
Wraps speech-swift's `StreamingAudioPlayer` from AudioCommon:
- `play(samples:sampleRate:)` — plays raw float samples
- `stop()`, `isPlaying` — playback state
- Uses AVAudioEngine for low-latency playback

#### 6. MenuBarView (SwiftUI)
Menu bar dropdown with:
- **Read Selection** button + hotkey display
- **Voice picker** — dropdown of available Kokoro voices
- **Speed control** — slider (0.5x - 2.0x), adjusts playback rate
- **Playback controls** — play/pause/stop (shown only when speaking)
- **Settings** — opens settings window
- **Quit**

#### 7. SettingsView (SwiftUI)
Settings window:
- **Hotkey configuration** — click to record new shortcut
- **Voice selection** — preview voices with sample text
- **Speed default** — persistent speed setting
- **Launch at login** — toggle via `SMAppService`
- **Accessibility permissions** — status indicator + button to open System Settings

---

## Dependencies

```swift
// Xcode: File > Add Package Dependencies
// URL: https://github.com/soniqo/speech-swift.git
// Package name: Qwen3Speech

// Add to your target:
// - KokoroTTS (TTS model + synthesis)
// - AudioCommon (StreamingAudioPlayer, audio utilities)
```

**Why speech-swift over mlx-audio?**
- Pure Swift (no Python bridge needed)
- SPM library — each model is its own target, import only KokoroTTS
- 704 stars, actively maintained (last commit: today)
- Has macOS demo app we can reference
- AudioCommon provides StreamingAudioPlayer out of the box

---

## File Structure

```
Subvocal/
├── Subvocal.xcodeproj/
├── Subvocal/
│   ├── SubvocalApp.swift          # @main, MenuBarExtra, lifecycle
│   ├── TextCaptureManager.swift   # AX accessibility text capture
│   ├── HotkeyManager.swift        # Global keyboard shortcut
│   ├── SpeechEngine.swift         # Kokoro TTS wrapper
│   ├── AudioPlayer.swift          # Playback via StreamingAudioPlayer
│   ├── MenuBarView.swift          # Menu bar dropdown UI
│   ├── SettingsView.swift         # Settings window
│   ├── Info.plist                 # LSUIElement, entitlements
│   ├── Subvocal.entitlements      # Accessibility permission
│   └── Assets.xcassets/           # App icon, menu bar icon
├── SubvocalTests/
│   ├── TextCaptureTests.swift     # AX API mocking
│   ├── SpeechEngineTests.swift    # Model loading, synthesis
│   └── HotkeyTests.swift          # Shortcut parsing
├── docs/
│   └── superpowers/specs/
│       └── 2026-05-08-subvocal-design.md
├── README.md
├── LICENSE                        # MIT
└── .gitignore
```

---

## Platform Requirements

- macOS 15.0+ (Sequoia)
- Apple Silicon only (M1+)
- Xcode 16+
- Swift 6.0+

---

## Entitlements & Permissions

- **Accessibility** (`com.apple.security.accessibility`) — required for AX text capture
- **App Sandbox** — disabled (AX API requires non-sandboxed app, same as Bantr/Kokori)
- **Hardened Runtime** — enabled
- **Audio** — no special entitlement needed (AVAudioEngine works without)

---

## User Flow

### First Launch
1. App appears in menu bar (waveform icon)
2. Click → menu shows "Accessibility Required" with button to open System Settings
3. User grants Accessibility permission
4. First "Read Selection" triggers model download (~300MB)
5. Progress bar shown in menu bar dropdown
6. Model cached locally, subsequent launches are instant

### Normal Use
1. Select text in any app (browser, PDF, editor, etc.)
2. Press `⌘⇧R` (or click "Read Selection" in menu bar)
3. Kokoro synthesizes and plays audio immediately
4. Playback controls appear in menu bar (pause/stop)
5. Select new text and press hotkey again → stops current, starts new

### Settings
1. Click gear icon in menu bar → Settings window opens
2. Change voice, speed, hotkey, launch-at-login
3. Changes take effect immediately

---

## What's NOT in v1

- No auto-read on selection (too aggressive, annoying)
- No floating control window (unnecessary complexity)
- No document import (PDF, EPUB) — just selected text
- No voice cloning
- No streaming synthesis (full synthesis then play — Kokoro is fast enough at 3-11x realtime)
- No Homebrew formula (v2)
- No .dmg distribution (v2 — for now, build from source)

---

## Build & Run

```bash
git clone https://github.com/v-khanna/Subvocal.git
cd Subvocal
open Subvocal.xcodeproj
# Build and run in Xcode (⌘R)
# Grant Accessibility permission when prompted
# Select text anywhere, press ⌘⇧R
```

---

## Testing Strategy

- **TextCaptureManager** — unit tests with mocked AX elements, clipboard fallback verification
- **SpeechEngine** — integration test: load model, synthesize short phrase, verify non-empty audio output
- **HotkeyManager** — unit test shortcut parsing and display string generation
- **Manual testing** — select text in Safari, VS Code, Preview, Terminal; verify capture works across apps

---

## Success Criteria

1. Select text in any app → ⌘⇧R → hear natural voice within 2 seconds
2. Model loads once, stays resident, subsequent reads are near-instant
3. Voice quality is noticeably better than macOS built-in Speak Selection
4. App is invisible until needed (menu bar only, no dock icon)
5. Clean, well-documented codebase suitable for portfolio
