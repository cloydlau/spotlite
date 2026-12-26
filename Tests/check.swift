import AppKit

@main
struct SpotLiteChecks {
    static func main() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        let subfolder = folder.appendingPathComponent("clip471")
        try fm.createDirectory(at: subfolder, withIntermediateDirectories: false)
        for name in ["Clip471-2.mp4", "clip471-10.mp4", "other.mp4", ".clip471", "clip471/clip471.txt"] {
            try Data().write(to: folder.appendingPathComponent(name))
        }
        let files = try folderMatches(folder, "CLIP471")
        precondition(files.map(\.lastPathComponent) == ["Clip471-2.mp4", "clip471-10.mp4"])
        let screen = NSRect(x: 0, y: 40, width: 1440, height: 830)
        let finder = NSRect(x: 80, y: 100, width: 920, height: 480)
        let bar = panelFrame(finder, screen, 0)
        let results = panelFrame(finder, screen, 440)
        precondition(results.width == finder.width && results.minX == finder.minX)
        precondition(results.minY == bar.minY && results.minY > finder.maxY && screen.contains(results))
    }
}
