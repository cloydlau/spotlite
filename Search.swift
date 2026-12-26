import AppKit

func panelFrame(_ anchor: NSRect, _ visible: NSRect, _ extra: CGFloat) -> NSRect {
    let width = min(anchor.width, visible.width)
    let x = min(max(anchor.minX, visible.minX), visible.maxX - width)
    let space = visible.maxY - anchor.maxY - 6
    let height = min(60 + extra, max(60, space))
    let y = min(visible.maxY - height, anchor.maxY + 6)
    return NSRect(x: x, y: y, width: width, height: height)
}

func folderMatches(_ folder: URL, _ query: String) throws -> [URL] {
    let entries = try FileManager.default.contentsOfDirectory(at: folder,
        includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
    return try entries.filter {
        guard $0.lastPathComponent.localizedCaseInsensitiveContains(query) else { return false }
        return try $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory != true
    }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
}
