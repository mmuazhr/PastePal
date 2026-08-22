import AppKit
import SwiftUI

/// A borderless, floating NSPanel that appears above other apps (like Spotlight
/// or Raycast). Hosts the SwiftUI search/history view.
final class FloatingPanel: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 420),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView, .resizable],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true

        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        backgroundColor = .clear
        isOpaque = false
        hasShadow = true

        animationBehavior = .utilityWindow
    }

    // Required so a nonactivating panel can become key and receive keyboard input.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Show the panel centered near the mouse / active screen.
    func showPanel() {
        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            let x = frame.midX - self.frame.width / 2
            let y = frame.midY - self.frame.height / 2 + 100 // slightly above center, Spotlight-style
            setFrameOrigin(NSPoint(x: x, y: y))
        }
        orderFrontRegardless()
        makeKey()
    }

    func hidePanel() {
        orderOut(nil)
    }

    override func resignKey() {
        super.resignKey()
        // Auto-hide when the user clicks away.
        hidePanel()
    }
}

// MARK: - Paste simulation

/// Simulates pressing ⌘V in the frontmost app via CGEvent.
/// Requires Accessibility permission (System Settings → Privacy & Security → Accessibility).
enum PasteSimulator {
    static func simulatePaste() {
        let source = CGEventSource(stateID: .hidSystemState)

        let vKey: CGKeyCode = 9 // kVK_ANSI_V

        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true)
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false)
        keyUp?.flags = .maskCommand

        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }

    static func hasAccessibilityPermission() -> Bool {
        AXIsProcessTrusted()
    }

    static func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }
}
