import AppKit

/// Polls NSPasteboard for changes (macOS has no change-notification API, so
/// `changeCount` polling is what every clipboard manager does).
final class ClipboardMonitor {
    private let pasteboard = NSPasteboard.general
    private var lastChangeCount: Int
    private var timer: Timer?

    /// When the user picks an item from history, the app itself writes to the
    /// pasteboard. We mark that write so the monitor doesn't re-capture it.
    private var ignoreNextChange = false

    /// Pasteboard type password managers use to mark sensitive copies.
    /// We never store those.
    private let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    /// Some apps (e.g. 1Password 8+) use auto-generated transient types too.
    private let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    var onNewItem: ((ClipboardItem) -> Void)?

    init() {
        lastChangeCount = pasteboard.changeCount
    }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkPasteboard()
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Call before the app writes its own content to the pasteboard.
    func ignoreNextPasteboardChange() {
        ignoreNextChange = true
    }

    private func checkPasteboard() {
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount

        if ignoreNextChange {
            ignoreNextChange = false
            return
        }

        // Never capture password-manager / sensitive copies.
        guard pasteboard.types?.contains(concealedType) != true,
              pasteboard.types?.contains(transientType) != true else { return }

        let item = captureCurrentContents()
        onNewItem?(item)
    }

    private func captureCurrentContents() -> ClipboardItem {
        var text: String? = pasteboard.string(forType: .string)
        var image: NSImage? = nil
        var fileURLs: [URL]? = nil

        // Files copied in Finder.
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL], !urls.isEmpty {
            fileURLs = urls
            // Finder also puts the file path as plain text — that's fine, keep both.
        }

        // Images (screenshots, copied photos, etc.)
        if text == nil, fileURLs == nil {
            if let img = NSImage(pasteboard: pasteboard) {
                image = img
            }
        }

        // Avoid capturing whitespace-only "text".
        if let t = text, t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            text = nil
        }

        return ClipboardItem(timestamp: Date(), text: text, image: image, fileURLs: fileURLs)
    }
}
