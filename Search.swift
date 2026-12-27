import AppKit

func panelFrame(_ anchor: NSRect, _ visible: NSRect, _ extra: CGFloat) -> NSRect {
    let width = min(anchor.width, visible.width)
    let x = min(max(anchor.minX, visible.minX), visible.maxX - width)
    let space = visible.maxY - anchor.maxY - 6
    let height = min(60 + extra, max(60, space))
    let y = min(visible.maxY - height, anchor.maxY + 6)
    return NSRect(x: x, y: y, width: width, height: height)
}

func folderMatches(_ folder: URL, _ query: String, cancelled: () -> Bool = { false }) throws -> [URL] {
    let root = folder.standardizedFileURL
    var rootError: Error?
    guard let entries = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [],
                                                      options: [.skipsPackageDescendants], errorHandler: { url, error in
        if url.path != root.path { return true }
        rootError = error
        return false
    }) else {
        throw CocoaError(.fileReadNoPermission)
    }
    let prefix = root.path == "/" ? "/" : root.path + "/"
    let absolute = query.hasPrefix("/")
    let matchPath = query.contains("/")
    var matches: [URL] = []
    for case let entry as URL in entries {
        if cancelled() { return [] }
        var candidate = entry.lastPathComponent
        if matchPath {
            candidate = absolute ? entry.path : String(entry.path.dropFirst(prefix.count))
        }
        if candidate.localizedCaseInsensitiveContains(query) {
            matches.append(entry)
        }
    }
    if let rootError { throw rootError }
    return matches.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
}

func goToTarget(_ query: String, in folder: URL?) -> URL? {
    let target: URL
    if query.hasPrefix("/") || query == "~" || query.hasPrefix("~/") {
        target = URL(fileURLWithPath: (query as NSString).expandingTildeInPath)
    } else if let folder, query.contains("/") || query == "." || query == ".." {
        target = folder.appendingPathComponent(query)
    } else {
        return nil
    }
    return FileManager.default.fileExists(atPath: target.path) ? target : nil
}
