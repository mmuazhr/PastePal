import AppKit
import ServiceManagement
import SwiftUI

@main
struct PastePalApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // The app lives entirely in the menu bar + floating panel.
        Settings {
            EmptyView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let store = HistoryStore()
    private let monitor = ClipboardMonitor()
    private var hotkey: HotkeyManager?
    private var panel: FloatingPanel?
    private var panelWasShownByHotkey = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        setupMonitor()
        setupHotkey()
        checkAccessibilityPermission()
    }

    // MARK: Menu bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "doc.on.clipboard",
                accessibilityDescription: "PastePal"
            )
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(
            title: "Show Clipboard History (⌘⇧V)",
            action: #selector(showPanelFromMenu),
            keyEquivalent: ""
        ))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "Clear History",
            action: #selector(clearHistory),
            keyEquivalent: ""
        ))
        menu.addItem(.separator())

        let loginItem = NSMenuItem(
            title: "Launch at Login",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        loginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "Quit PastePal",
            action: #selector(quit),
            keyEquivalent: "q"
        ))
        statusItem.menu = menu
    }

    // MARK: Clipboard monitor

    private func setupMonitor() {
        monitor.onNewItem = { [weak self] item in
            self?.store.add(item)
        }
        monitor.start()
    }

    // MARK: Hotkey

    private func setupHotkey() {
        hotkey = HotkeyManager()
        hotkey?.onHotkey = { [weak self] in
            self?.togglePanel()
        }
    }

    // MARK: Panel

    private func togglePanel() {
        if let panel, panel.isVisible {
            panel.hidePanel()
            panelWasShownByHotkey = false
        } else {
            showPanel()
        }
    }

    private func showPanel() {
        if panel == nil {
            let newPanel = FloatingPanel()
            let contentView = PanelView(
                store: store,
                onSelect: { [weak self] item in self?.pasteItem(item) },
                onDismiss: { [weak self] in self?.panel?.hidePanel() }
            )
            newPanel.contentView = NSHostingView(rootView: contentView)
            panel = newPanel
        }
        panel?.showPanel()
        NSApp.activate(ignoringOtherApps: true)
        panelWasShownByHotkey = true
    }

    // MARK: Paste flow

    private func pasteItem(_ item: ClipboardItem) {
        guard PasteSimulator.hasAccessibilityPermission() else {
            PasteSimulator.requestAccessibilityPermission()
            showPermissionAlert()
            return
        }

        // 1. Write item to the real pasteboard (tell monitor to ignore this change).
        monitor.ignoreNextPasteboardChange()
        let pb = NSPasteboard.general
        pb.clearContents()

        if let text = item.text {
            pb.setString(text, forType: .string)
        }
        if let image = item.image {
            pb.writeObjects([image])
        }
        if let urls = item.fileURLs {
            pb.writeObjects(urls as [NSURL])
        }

        // 2. Hide our panel and give focus back to the previous app.
        panel?.hidePanel()
        panelWasShownByHotkey = false
        NSApp.hide(nil)

        // 3. Brief delay so focus settles, then simulate ⌘V.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            PasteSimulator.simulatePaste()
        }
    }

    // MARK: Permissions

    private func checkAccessibilityPermission() {
        if !PasteSimulator.hasAccessibilityPermission() {
            // Show the system prompt once at launch so the user can grant it up front.
            PasteSimulator.requestAccessibilityPermission()
        }
    }

    private func showPermissionAlert() {
        let alert = NSAlert()
        alert.messageText = "Accessibility Permission Required"
        alert.informativeText = """
        PastePal needs Accessibility permission to paste items into other apps.

        Go to System Settings → Privacy & Security → Accessibility and enable PastePal, then try again.
        """
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Later")
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(
                URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
            )
        }
    }

    // MARK: Menu actions

    @objc private func showPanelFromMenu() {
        showPanel()
    }

    @objc private func clearHistory() {
        store.clear()
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
                sender.state = .off
            } else {
                try SMAppService.mainApp.register()
                sender.state = .on
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn't update Launch at Login"
            alert.informativeText = error.localizedDescription
            alert.alertStyle = .warning
            alert.runModal()
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
