import AppKit

// MARK: - ClipboardItem

/// A single captured clipboard entry. Holds text, an image, and/or file URLs
/// depending on what was on the pasteboard when it changed.
struct ClipboardItem: Identifiable, Equatable {
    let id = UUID()
    let timestamp: Date
    var text: String?
    var image: NSImage?
    var fileURLs: [URL]?

    /// Short one-line preview for the list row.
    var preview: String {
        if let text, !text.isEmpty {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.count > 120 ? String(trimmed.prefix(120)) + "…" : trimmed
        }
        if let urls = fileURLs, !urls.isEmpty {
            if urls.count == 1 { return urls[0].lastPathComponent }
            return "\(urls.count) files: \(urls[0].lastPathComponent)…"
        }
        if image != nil { return "📷 Image" }
        return "(unknown content)"
    }

    var imageDimensions: String? {
        guard let image else { return nil }
        return "\(Int(image.size.width))×\(Int(image.size.height))"
    }

    static func == (lhs: ClipboardItem, rhs: ClipboardItem) -> Bool {
        lhs.text == rhs.text && lhs.fileURLs == rhs.fileURLs
            && lhs.image?.tiffRepresentation == rhs.image?.tiffRepresentation
    }
}

// MARK: - HistoryStore

/// In-memory history. Dedupes consecutive copies of identical content and
/// moves re-copied items to the top. Cleared when the app quits (by design).
final class HistoryStore: ObservableObject {
    @Published private(set) var items: [ClipboardItem] = []

    private let maxItems = 200

    func add(_ item: ClipboardItem) {
        // Don't store empty captures.
        guard item.text != nil || item.image != nil || item.fileURLs != nil else { return }

        // If identical to an existing entry, bump that entry to the top instead of duplicating.
        if let existing = items.firstIndex(where: { $0 == item }) {
            let bumped = items.remove(at: existing)
            items.insert(bumped, at: 0)
            return
        }

        items.insert(item, at: 0)
        if items.count > maxItems {
            items.removeLast(items.count - maxItems)
        }
    }

    func remove(_ item: ClipboardItem) {
        items.removeAll { $0.id == item.id }
    }

    func clear() {
        items.removeAll()
    }

    func filtered(by query: String) -> [ClipboardItem] {
        guard !query.isEmpty else { return items }
        let q = query.lowercased()
        return items.filter { item in
            if let text = item.text, text.lowercased().contains(q) { return true }
            if let urls = item.fileURLs,
               urls.contains(where: { $0.lastPathComponent.lowercased().contains(q) }) { return true }
            return false
        }
    }
}
