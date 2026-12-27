import AppKit

@main
struct SpotliteChecks {
    static func main() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        let subfolder = folder.appendingPathComponent("clip471")
        try fm.createDirectory(at: subfolder, withIntermediateDirectories: false)
        try fm.createDirectory(at: folder.appendingPathComponent(".secret"), withIntermediateDirectories: false)
        for name in ["Clip471-2.mp4", "clip471-10.mp4", "other.mp4", ".clip471", "clip471/clip471.txt", ".secret/note.txt"] {
            try Data().write(to: folder.appendingPathComponent(name))
        }
        precondition(goToTarget("clip471", in: folder) == nil)
        precondition(goToTarget("clip471/", in: folder)?.path == subfolder.path)
        precondition(goToTarget(".secret/note.txt", in: folder)?.lastPathComponent == "note.txt")
        precondition(goToTarget(subfolder.path, in: nil)?.path == subfolder.path)
        precondition(goToTarget("~/", in: nil)?.path == NSHomeDirectory())
        precondition(goToTarget("clip471/missing", in: folder) == nil)
        let files = try folderMatches(folder, "CLIP471")
        precondition(Set(files.map(\.lastPathComponent)) == [".clip471", "clip471", "clip471.txt", "Clip471-2.mp4", "clip471-10.mp4"])
        let nested = try folderMatches(folder, ".secret/note")
        precondition(nested.map(\.lastPathComponent) == ["note.txt"])
        let absolute = try folderMatches(folder, subfolder.appendingPathComponent("clip471.txt").path)
        precondition(absolute.map(\.lastPathComponent) == ["clip471.txt"])
        let cancelled = try folderMatches(folder, "clip") { true }
        precondition(cancelled.isEmpty)
        let screen = NSRect(x: 0, y: 40, width: 1440, height: 830)
        let finder = NSRect(x: 80, y: 100, width: 920, height: 480)
        let bar = panelFrame(finder, screen, 0)
        let results = panelFrame(finder, screen, 440)
        precondition(results.width == finder.width && results.minX == finder.minX)
        precondition(results.minY == bar.minY && results.minY > finder.maxY && screen.contains(results))
    }
}
