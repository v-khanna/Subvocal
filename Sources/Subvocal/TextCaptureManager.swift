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

        if let text = captureFromClipboard() {
            lastCapturedText = text
            return text
        }

        error = "No text selected. Select text or copy to clipboard."
        return nil
    }

    private func captureViaAccessibility() -> String? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)

        var focusedElement: AnyObject?
        let focusResult = AXUIElementCopyAttributeValue(
            appElement, kAXFocusedUIElementAttribute as CFString, &focusedElement
        )

        if focusResult == .success, let element = focusedElement {
            if let text = selectedText(from: element as! AXUIElement) {
                return text
            }
        }

        return searchWindows(of: appElement)
    }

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

    private func searchChildren(of element: AXUIElement, depth: Int = 0) -> String? {
        guard depth < 10 else { return nil }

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

    func captureFromClipboard() -> String? {
        let pasteboard = NSPasteboard.general
        guard let text = pasteboard.string(forType: .string), !text.isEmpty else {
            return nil
        }
        return text
    }
}
