# Subvocal Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build Subvocal — a macOS menu bar TTS reader that reads selected text aloud using Kokoro-82M via MLX, fully offline.

**Architecture:** SwiftUI menu bar app (MenuBarExtra) with three core managers: TextCaptureManager (AX accessibility API), HotkeyManager (global keyboard shortcut), SpeechEngine (Kokoro TTS via speech-swift). Built as a Swift Package with a build script that creates a proper .app bundle. No Xcode IDE required.

**Tech Stack:** Swift 6.2, SwiftUI, AppKit, speech-swift (KokoroTTS + AudioCommon), AX Accessibility API, AVAudioEngine

**Constraint:** No Xcode IDE installed — only Command Line Tools. Project uses Swift Package Manager. A `build.sh` script creates the .app bundle.

---

## File Map

```
Subvocal/
├── Package.swift                    # SPM manifest — depends on speech-swift
├── Sources/
│   └── Subvocal/
│       ├── SubvocalApp.swift        # @main entry, MenuBarExtra, manager lifecycle
│       ├── TextCaptureManager.swift # AX API text capture + clipboard fallback
│       ├── HotkeyManager.swift      # Global hotkey (NSEvent monitor)
│       ├── SpeechEngine.swift       # Kokoro TTS model wrapper
│       ├── MenuBarView.swift        # Menu bar dropdown UI
│       └── SettingsView.swift       # Settings window
├── Tests/
│   └── SubvocalTests/
│       ├── HotkeyManagerTests.swift # Shortcut parsing + display string
│       └── TextCaptureTests.swift   # Clipboard fallback, permission check
├── Resources/
│   ├── Info.plist                   # App bundle metadata (LSUIElement, etc.)
│   └── Subvocal.entitlements        # Hardened runtime entitlements
├── build.sh                         # Creates .app bundle from swift build output
├── docs/
│   └── superpowers/
│       ├── specs/
│       │   └── 2026-05-08-subvocal-design.md
│       └── plans/
│           └── 2026-05-08-subvocal-implementation.md
├── README.md
├── LICENSE
└── .gitignore
```

---

### Task 1: Project Scaffolding + Git Init

**Files:**
- Create: `Package.swift`
- Create: `Sources/Subvocal/SubvocalApp.swift`
- Create: `Resources/Info.plist`
- Create: `Resources/Subvocal.entitlements`
- Create: `build.sh`
- Create: `.gitignore`
- Create: `LICENSE`

- [ ] **Step 1: Initialize git repo**

```bash
cd /Users/vir/Code/Subvocal
git init
```

- [ ] **Step 2: Create .gitignore**

Write to `.gitignore`:
```
.build/
.swiftpm/
*.xcodeproj
xcuserdata/
DerivedData/
Subvocal.app/
.DS_Store
```

- [ ] **Step 3: Create Package.swift**

Write to `Package.swift`:
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Subvocal",
    platforms: [
        .macOS(.v15)
    ],
    dependencies: [
        .package(url: "https://github.com/soniqo/speech-swift.git", branch: "main")
    ],
    targets: [
        .executableTarget(
            name: "Subvocal",
            dependencies: [
                .product(name: "KokoroTTS", package: "speech-swift"),
                .product(name: "AudioCommon", package: "speech-swift"),
            ],
            path: "Sources/Subvocal",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "SubvocalTests",
            dependencies: ["Subvocal"],
            path: "Tests/SubvocalTests"
        ),
    ]
)
```

Note: `.swiftLanguageMode(.v5)` avoids Swift 6 strict concurrency errors while we get things working. We can migrate to strict concurrency later.

- [ ] **Step 4: Create minimal SubvocalApp.swift**

Write to `Sources/Subvocal/SubvocalApp.swift`:
```swift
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
```

- [ ] **Step 5: Create Info.plist**

Write to `Resources/Info.plist`:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Subvocal</string>
    <key>CFBundleIdentifier</key>
    <string>com.virkhanna.subvocal</string>
    <key>CFBundleVersion</key>
    <string>1.0.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleExecutable</key>
    <string>Subvocal</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
</dict>
</plist>
```

`LSUIElement = true` makes the app menu-bar-only (no dock icon).

- [ ] **Step 6: Create entitlements file**

Write to `Resources/Subvocal.entitlements`:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <false/>
    <key>com.apple.security.cs.allow-jit</key>
    <true/>
    <key>com.apple.security.cs.allow-unsigned-executable-memory</key>
    <true/>
</dict>
</plist>
```

JIT and unsigned executable memory are required by MLX model inference.

- [ ] **Step 7: Create build script**

Write to `build.sh`:
```bash
#!/bin/bash
set -euo pipefail

APP_NAME="Subvocal"
BUILD_DIR=".build/release"
APP_BUNDLE="${APP_NAME}.app"
CONTENTS="${APP_BUNDLE}/Contents"
MACOS="${CONTENTS}/MacOS"
RESOURCES="${CONTENTS}/Resources"

echo "Building ${APP_NAME}..."
swift build -c release

echo "Creating app bundle..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS}"
mkdir -p "${RESOURCES}"

cp "${BUILD_DIR}/${APP_NAME}" "${MACOS}/${APP_NAME}"
cp Resources/Info.plist "${CONTENTS}/Info.plist"

# Sign with ad-hoc signature + entitlements
codesign --force --sign - --entitlements Resources/Subvocal.entitlements "${APP_BUNDLE}"

echo "Done! Run with: open ${APP_BUNDLE}"
```

Make executable:
```bash
chmod +x build.sh
```

- [ ] **Step 8: Create LICENSE**

Write to `LICENSE`:
```
MIT License

Copyright (c) 2026 Vir Khanna

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

- [ ] **Step 9: Resolve dependencies and verify build**

```bash
cd /Users/vir/Code/Subvocal
swift package resolve
swift build 2>&1 | tail -5
```

Expected: Build succeeds. If speech-swift resolution fails, check the branch/tag and adjust Package.swift.

Note: First `swift package resolve` will clone speech-swift and all its dependencies (MLX Swift, Swift Transformers, etc.). This may take a few minutes and download ~1GB+.

- [ ] **Step 10: Test the app runs**

```bash
swift run Subvocal &
sleep 3
# Should see menu bar icon (waveform)
# Kill it
kill %1
```

If the menu bar icon appears, scaffolding is complete.

- [ ] **Step 11: Commit**

```bash
git add -A
git commit -m "feat: project scaffolding — SPM package, build script, minimal menu bar app"
```

---

### Task 2: HotkeyManager

**Files:**
- Create: `Sources/Subvocal/HotkeyManager.swift`
- Create: `Tests/SubvocalTests/HotkeyManagerTests.swift`

- [ ] **Step 1: Create test file with failing tests**

Write to `Tests/SubvocalTests/HotkeyManagerTests.swift`:
```swift
import Testing
@testable import Subvocal

@Suite("HotkeyManager")
struct HotkeyManagerTests {

    @Test("Default shortcut is Cmd+Shift+R")
    func defaultShortcut() {
        let manager = HotkeyManager()
        #expect(manager.shortcutKey == "R")
        #expect(manager.shortcutModifiers.contains(.command))
        #expect(manager.shortcutModifiers.contains(.shift))
    }

    @Test("Display string formats correctly")
    func displayString() {
        let manager = HotkeyManager()
        let display = manager.displayString
        #expect(display == "⌘⇧R")
    }

    @Test("Display string with option modifier")
    func displayStringWithOption() {
        let manager = HotkeyManager()
        manager.shortcutKey = "S"
        manager.shortcutModifiers = [.command, .option]
        #expect(manager.displayString == "⌘⌥S")
    }

    @Test("Display string with control modifier")
    func displayStringWithControl() {
        let manager = HotkeyManager()
        manager.shortcutKey = "K"
        manager.shortcutModifiers = [.control, .shift]
        #expect(manager.displayString == "⌃⇧K")
    }
}
```

- [ ] **Step 2: Run tests — should fail**

```bash
swift test --filter HotkeyManagerTests 2>&1 | tail -10
```

Expected: Compile error — `HotkeyManager` not found.

- [ ] **Step 3: Implement HotkeyManager**

Write to `Sources/Subvocal/HotkeyManager.swift`:
```swift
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
        if shortcutModifiers.contains(.option)  { parts.append("⌥") }
        if shortcutModifiers.contains(.shift)   { parts.append("⇧") }
        if shortcutModifiers.contains(.command) { parts.append("⌘") }
        parts.append(shortcutKey.uppercased())
        return parts.joined()
    }

    func startMonitoring(action: @escaping () -> Void) {
        self.action = action
        stopMonitoring()

        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKeyEvent(event)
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

    private nonisolated func handleKeyEvent(_ event: NSEvent) {
        let keyChar = event.charactersIgnoringModifiers?.uppercased() ?? ""
        let relevantMods: NSEvent.ModifierFlags = [.command, .shift, .option, .control]
        let pressed = event.modifierFlags.intersection(relevantMods)

        // Read captured values — these are safe to read since they're value types
        // and we only write them on main actor
        MainActor.assumeIsolated {
            if keyChar == shortcutKey.uppercased() && pressed == shortcutModifiers.intersection(relevantMods) {
                action?()
            }
        }
    }

    deinit {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }
}
```

- [ ] **Step 4: Run tests — should pass**

```bash
swift test --filter HotkeyManagerTests 2>&1 | tail -10
```

Expected: All 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/Subvocal/HotkeyManager.swift Tests/SubvocalTests/HotkeyManagerTests.swift
git commit -m "feat: HotkeyManager — global keyboard shortcut with configurable key binding"
```

---

### Task 3: TextCaptureManager

**Files:**
- Create: `Sources/Subvocal/TextCaptureManager.swift`
- Create: `Tests/SubvocalTests/TextCaptureTests.swift`

- [ ] **Step 1: Create test file**

Write to `Tests/SubvocalTests/TextCaptureTests.swift`:
```swift
import Testing
import AppKit
@testable import Subvocal

@Suite("TextCaptureManager")
struct TextCaptureTests {

    @Test("Clipboard fallback returns clipboard content")
    @MainActor
    func clipboardFallback() {
        let manager = TextCaptureManager()
        let testString = "Subvocal test string \(UUID())"

        // Set clipboard
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(testString, forType: .string)

        let result = manager.captureFromClipboard()
        #expect(result == testString)
    }

    @Test("Clipboard fallback returns nil when clipboard is empty")
    @MainActor
    func clipboardFallbackEmpty() {
        let manager = TextCaptureManager()

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        let result = manager.captureFromClipboard()
        #expect(result == nil)
    }

    @Test("hasAccessibilityPermission returns a boolean")
    @MainActor
    func accessibilityPermissionCheck() {
        let manager = TextCaptureManager()
        // Just verify it doesn't crash and returns a bool
        let _ = manager.hasAccessibilityPermission
    }
}
```

- [ ] **Step 2: Run tests — should fail**

```bash
swift test --filter TextCaptureTests 2>&1 | tail -10
```

Expected: Compile error — `TextCaptureManager` not found.

- [ ] **Step 3: Implement TextCaptureManager**

Write to `Sources/Subvocal/TextCaptureManager.swift`:
```swift
import AppKit
import ApplicationServices

@MainActor
final class TextCaptureManager: ObservableObject {
    @Published var lastCapturedText: String = ""
    @Published var error: String?

    var hasAccessibilityPermission: Bool {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false]
        return AXIsProcessTrustedWithOptions(opts as CFDictionary)
    }

    func requestAccessibilityPermission() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        AXIsProcessTrustedWithOptions(opts as CFDictionary)
    }

    /// Capture selected text from the frontmost application via AX API.
    /// Falls back to clipboard if AX fails.
    func captureSelectedText() -> String? {
        error = nil

        if !hasAccessibilityPermission {
            error = "Accessibility permission required."
            return captureFromClipboard()
        }

        if let text = captureViaAccessibility() {
            lastCapturedText = text
            return text
        }

        // Fallback to clipboard
        if let text = captureFromClipboard() {
            lastCapturedText = text
            return text
        }

        error = "No text selected. Select text or copy to clipboard."
        return nil
    }

    /// Read selected text from the frontmost app using AX API.
    private func captureViaAccessibility() -> String? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)

        // Try focused element first
        var focusedElement: AnyObject?
        let focusResult = AXUIElementCopyAttributeValue(
            appElement, kAXFocusedUIElementAttribute as CFString, &focusedElement
        )

        if focusResult == .success, let element = focusedElement {
            if let text = selectedText(from: element as! AXUIElement) {
                return text
            }
        }

        // Search through windows
        return searchWindows(of: appElement)
    }

    /// Get kAXSelectedTextAttribute from an element.
    private func selectedText(from element: AXUIElement) -> String? {
        var value: AnyObject?
        let result = AXUIElementCopyAttributeValue(
            element, kAXSelectedTextAttribute as CFString, &value
        )
        if result == .success, let text = value as? String, !text.isEmpty {
            return text
        }
        return nil
    }

    /// Recursively search window children for selected text.
    private func searchWindows(of appElement: AXUIElement) -> String? {
        var windows: AnyObject?
        let result = AXUIElementCopyAttributeValue(
            appElement, kAXWindowsAttribute as CFString, &windows
        )
        guard result == .success, let windowList = windows as? [AXUIElement] else { return nil }

        for window in windowList {
            if let text = searchChildren(of: window) {
                return text
            }
        }
        return nil
    }

    /// Recursively search an element's children for selected text.
    private func searchChildren(of element: AXUIElement, depth: Int = 0) -> String? {
        guard depth < 10 else { return nil } // Prevent infinite recursion

        if let text = selectedText(from: element) {
            return text
        }

        var children: AnyObject?
        let result = AXUIElementCopyAttributeValue(
            element, kAXChildrenAttribute as CFString, &children
        )
        guard result == .success, let childList = children as? [AXUIElement] else { return nil }

        for child in childList {
            if let text = searchChildren(of: child, depth: depth + 1) {
                return text
            }
        }
        return nil
    }

    /// Clipboard fallback — returns clipboard string content.
    func captureFromClipboard() -> String? {
        let pasteboard = NSPasteboard.general
        guard let text = pasteboard.string(forType: .string), !text.isEmpty else {
            return nil
        }
        return text
    }
}
```

- [ ] **Step 4: Run tests — should pass**

```bash
swift test --filter TextCaptureTests 2>&1 | tail -10
```

Expected: All 3 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/Subvocal/TextCaptureManager.swift Tests/SubvocalTests/TextCaptureTests.swift
git commit -m "feat: TextCaptureManager — AX accessibility text capture with clipboard fallback"
```

---

### Task 4: SpeechEngine (Kokoro TTS Wrapper)

**Files:**
- Create: `Sources/Subvocal/SpeechEngine.swift`

No unit tests for this — it requires downloading a 300MB model. We'll integration-test it manually in Task 7.

- [ ] **Step 1: Implement SpeechEngine**

Write to `Sources/Subvocal/SpeechEngine.swift`:
```swift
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
        self.selectedVoice = UserDefaults.standard.string(forKey: "selectedVoice") ?? "af_heart"
        let savedRate = UserDefaults.standard.double(forKey: "speechRate")
        self.speechRate = savedRate > 0 ? Float(savedRate) : 1.0
    }

    func loadModel() async {
        guard !isLoading && !isModelLoaded else { return }
        isLoading = true
        loadingStatus = "Downloading model..."

        do {
            let loadedModel = try await Task.detached {
                try await KokoroTTSModel.fromPretrained { [weak self] (progress: Double, status: String) in
                    DispatchQueue.main.async {
                        self?.loadingStatus = status.isEmpty
                            ? "Downloading... \(Int(progress * 100))%"
                            : "\(status) (\(Int(progress * 100))%)"
                    }
                }
            }.value

            model = loadedModel
            isModelLoaded = true
            loadingStatus = ""

            // Set voice to first available if current selection is invalid
            if let voices = model?.availableVoices, !voices.contains(selectedVoice) {
                selectedVoice = voices.first ?? "af_heart"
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

        synthesisTask = Task {
            let inputText = text
            let voice = selectedVoice

            let samples = await Task.detached {
                model.synthesize(text: inputText, voice: voice)
            }.value

            guard !samples.isEmpty else {
                isSpeaking = false
                return
            }

            player.ensureStandaloneEngine()
            player.resetGeneration()
            do {
                try player.play(samples: samples, sampleRate: 24000)
                player.markGenerationComplete()
            } catch {
                print("Playback error: \(error)")
            }

            // Wait for playback to finish
            while player.isPlaying {
                try? await Task.sleep(for: .milliseconds(100))
            }
            isSpeaking = false
        }
    }

    func stop() {
        synthesisTask?.cancel()
        synthesisTask = nil
        player.stop()
        isSpeaking = false
    }
}
```

Note: The `KokoroTTSModel` API may differ slightly from what's documented. The key methods are `fromPretrained()`, `synthesize(text:voice:)`, and `availableVoices`. If the API uses different names (e.g., `speakers` instead of `voices`, `speaker` parameter instead of `voice`), adjust accordingly. Check `speech-swift/Sources/KokoroTTS/` for the actual API surface during implementation.

- [ ] **Step 2: Verify build succeeds**

```bash
swift build 2>&1 | tail -5
```

Expected: Build succeeds. If there are API mismatches with KokoroTTS, check the source and adjust.

- [ ] **Step 3: Commit**

```bash
git add Sources/Subvocal/SpeechEngine.swift
git commit -m "feat: SpeechEngine — Kokoro TTS wrapper with model loading, synthesis, and playback"
```

---

### Task 5: MenuBarView

**Files:**
- Create: `Sources/Subvocal/MenuBarView.swift`
- Modify: `Sources/Subvocal/SubvocalApp.swift`

- [ ] **Step 1: Implement MenuBarView**

Write to `Sources/Subvocal/MenuBarView.swift`:
```swift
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
```

- [ ] **Step 2: Update SubvocalApp.swift to wire everything together**

Replace `Sources/Subvocal/SubvocalApp.swift` with:
```swift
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
```

- [ ] **Step 3: Verify build**

```bash
swift build 2>&1 | tail -5
```

Expected: Build fails because `SettingsView` doesn't exist yet. That's next.

- [ ] **Step 4: Commit what we have**

```bash
git add Sources/Subvocal/MenuBarView.swift Sources/Subvocal/SubvocalApp.swift
git commit -m "feat: MenuBarView — menu bar dropdown with read selection, voice picker, speed control"
```

---

### Task 6: SettingsView

**Files:**
- Create: `Sources/Subvocal/SettingsView.swift`

- [ ] **Step 1: Implement SettingsView**

Write to `Sources/Subvocal/SettingsView.swift`:
```swift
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
                    Text("Kokoro-82M via MLX")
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
```

- [ ] **Step 2: Build and verify**

```bash
swift build 2>&1 | tail -5
```

Expected: Build succeeds — all source files compile.

- [ ] **Step 3: Commit**

```bash
git add Sources/Subvocal/SettingsView.swift
git commit -m "feat: SettingsView — accessibility status, voice selection, speed, launch at login"
```

---

### Task 7: Integration Test + Build Script

**Files:**
- Modify: `build.sh` (already created in Task 1)

- [ ] **Step 1: Run all tests**

```bash
swift test 2>&1 | tail -15
```

Expected: All HotkeyManager and TextCapture tests pass.

- [ ] **Step 2: Build the app bundle**

```bash
cd /Users/vir/Code/Subvocal
./build.sh
```

Expected: `Subvocal.app` created in project root.

- [ ] **Step 3: Launch and manually test**

```bash
open Subvocal.app
```

Manual test checklist:
1. Menu bar icon (waveform) appears — no dock icon
2. Click icon → dropdown menu shows
3. "Grant Accessibility Access" shown if not permitted
4. "Download Voice Model" button triggers model download
5. After model loads, voice picker populates
6. Select text in Terminal, press ⌘⇧R → hear Kokoro voice
7. Stop button works
8. Speed slider changes speech rate
9. Quit button terminates app

- [ ] **Step 4: Fix any issues found during manual testing**

Common issues to watch for:
- If `KokoroTTSModel` API differs (method names, parameters), update SpeechEngine.swift
- If `StreamingAudioPlayer` has different initialization, update SpeechEngine.swift
- If `availableVoices` is actually `availableSpeakers` or similar, update throughout
- If model download path differs, check speech-swift source

- [ ] **Step 5: Commit any fixes**

```bash
git add -A
git commit -m "fix: integration adjustments from manual testing"
```

---

### Task 8: README

**Files:**
- Create: `README.md`

- [ ] **Step 1: Write README**

Write to `README.md`:
```markdown
# Subvocal

A macOS menu bar app that reads selected text aloud using natural-sounding AI voices. Fully offline, powered by [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) via Apple's MLX framework.

*Subvocalization* is the inner voice you hear when reading. Subvocal makes it real.

## Features

- **Select & Read** — Select text in any app, press ⌘⇧R, hear it spoken
- **Natural Voices** — 54 Kokoro voices, dramatically better than macOS built-in TTS
- **Fully Offline** — Model runs locally on Apple Silicon via MLX. No cloud, no data sent anywhere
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
- **Hotkey** — Default ⌘⇧R (configurable)
- **Launch at Login** — Start Subvocal automatically

## How It Works

Subvocal uses the macOS Accessibility API to capture selected text from any application, then synthesizes speech using [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) — an 82-million parameter text-to-speech model running locally through Apple's [MLX](https://github.com/ml-explore/mlx) framework. All processing happens on-device using the Apple Silicon GPU.

Built with [speech-swift](https://github.com/soniqo/speech-swift) for MLX-accelerated TTS.

## Tech Stack

- Swift 6 / SwiftUI
- [speech-swift](https://github.com/soniqo/speech-swift) (KokoroTTS + AudioCommon)
- macOS Accessibility API (AXUIElement)
- AVAudioEngine for playback
- Swift Package Manager

## License

MIT
```

- [ ] **Step 2: Commit**

```bash
git add README.md
git commit -m "docs: README with install instructions, usage guide, and tech stack"
```

---

### Task 9: Final Polish + Tag

- [ ] **Step 1: Run full test suite one more time**

```bash
swift test 2>&1
```

Expected: All tests pass.

- [ ] **Step 2: Build release app bundle**

```bash
./build.sh
```

Expected: Clean build, `Subvocal.app` created.

- [ ] **Step 3: Verify git status is clean**

```bash
git status
git log --oneline
```

Expected: Clean working directory, ~8 commits.

- [ ] **Step 4: Tag v1.0.0**

```bash
git tag v1.0.0
```

- [ ] **Step 5: Create GitHub repo and push**

```bash
gh repo create Subvocal --public --source=. --push --description "macOS menu bar TTS reader — natural AI voices, fully offline, Apple Silicon"
```
