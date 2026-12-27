import AppKit
import Carbon

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let finderID = "com.apple.finder"
var hotKey: EventHotKeyRef?
var searching = false

func updateShortcut() {
    let active = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == finderID
    if active && !searching && hotKey == nil {
        let id = EventHotKeyID(signature: 0x46464E44, id: 1)
        let result = RegisterEventHotKey(UInt32(kVK_ANSI_F), UInt32(cmdKey), id,
                                         GetApplicationEventTarget(), 0, &hotKey)
        if result != noErr { NSLog("Spotlite shortcut error %d", result) }
    } else if !active || searching, let key = hotKey {
        UnregisterEventHotKey(key)
        hotKey = nil
    }
}

func finderResult(_ source: String) throws -> NSAppleEventDescriptor {
    var error: NSDictionary?
    let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
    if let error = error {
        throw NSError(domain: "Spotlite", code: 1, userInfo: [
            NSLocalizedDescriptionKey: error["NSAppleScriptErrorMessage"] as? String ?? "无法连接访达"
        ])
    }
    return result ?? NSAppleEventDescriptor.null()
}

func finder(_ source: String) throws -> String {
    try finderResult(source).stringValue ?? ""
}

func windowMatches(_ query: String) throws -> [URL] {
    let urls = try finderResult("""
        tell application "Finder" to get URL of every file of front Finder window
        """)
    return (0..<urls.numberOfItems).compactMap { index -> URL? in
        guard let address = urls.atIndex(index + 1)?.stringValue,
              let url = URL(string: address), url.isFileURL,
              url.lastPathComponent.localizedCaseInsensitiveContains(query) else { return nil }
        return url
    }
}

func currentDirectory() throws -> URL? {
    let location = try finder("""
        tell application "Finder"
            if (count of Finder windows) = 0 then return POSIX path of (desktop as alias)
            try
                set currentFolder to get target of front Finder window
                set folderURL to get URL of currentFolder
                if folderURL is not missing value and folderURL starts with "file://" then return folderURL
            end try
            try
                set currentFolder to get target of front Finder window
                return POSIX path of (currentFolder as alias)
            on error
                return ""
            end try
        end tell
        """)
    if location.hasPrefix("/") { return URL(fileURLWithPath: location, isDirectory: true) }
    guard let url = URL(string: location), url.isFileURL else { return nil }
    return url
}

func windowBounds(_ id: Int) throws -> NSRect? {
    if id == 0 { return nil }
    let bounds = try finderResult("tell application \"Finder\" to get bounds of Finder window id \(id)")
    guard bounds.numberOfItems == 4, let top = NSScreen.screens.first?.frame.maxY else { return nil }
    let a = (1...4).map { CGFloat(bounds.atIndex($0)!.int32Value) }
    return NSRect(x: a[0], y: top - a[3], width: a[2]-a[0], height: a[3]-a[1])
}

struct FinderFrame {
    let id: Int
    let bounds: NSRect

    static func front() throws -> FinderFrame? {
        let data = try finderResult("""
            tell application "Finder"
                if (count of Finder windows) = 0 then return {}
                set w to front Finder window
                return {id of w, bounds of w, collapsed of w}
            end tell
            """)
        guard let number = data.atIndex(1), let rect = data.atIndex(2),
              rect.numberOfItems == 4, let top = NSScreen.screens.first?.frame.maxY else { return nil }
        let a = (1...4).map { CGFloat(rect.atIndex($0)!.int32Value) }
        let bounds = NSRect(x: a[0], y: top-a[3], width: a[2]-a[0], height: a[3]-a[1])
        return FinderFrame(id: Int(number.int32Value), bounds: data.atIndex(3)?.booleanValue == true ? .zero : bounds)
    }

    func setBounds(_ rect: NSRect) throws {
        guard let top = NSScreen.screens.first?.frame.maxY else { return }
        let values = [rect.minX,top-rect.maxY,rect.maxX,top-rect.minY].map { String(Int($0.rounded())) }
        _ = try finder("tell application \"Finder\" to set bounds of Finder window id \(id) to {\(values.joined(separator: ", "))}")
    }
}

final class CloseButton: NSButton {
    private var hovering = false
    private var hoverArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area = hoverArea { removeTrackingArea(area) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        hoverArea = area
        if let window {
            hovering = bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
            needsDisplay = true
        }
    }

    override func mouseEntered(with event: NSEvent) { hovering = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovering = false; needsDisplay = true }

    override func draw(_ dirtyRect: NSRect) {
        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let dot = NSBezierPath(ovalIn: NSRect(x:center.x-8,y:center.y-8,width:16,height:16))
        NSColor(srgbRed: isHighlighted ? 0.86 : 1, green: 0.37, blue: 0.34, alpha: 1).setFill()
        dot.fill()
        NSColor.black.withAlphaComponent(0.18).setStroke()
        dot.lineWidth = 0.5
        dot.stroke()
        if hovering || isHighlighted {
            let mark = NSBezierPath()
            for offset: CGFloat in [-3.2,3.2] {
                mark.move(to: NSPoint(x:center.x-3.2,y:center.y+offset))
                mark.line(to: NSPoint(x:center.x+3.2,y:center.y-offset))
            }
            mark.lineWidth = 1.5
            mark.lineCapStyle = .round
            NSColor.black.withAlphaComponent(0.68).setStroke()
            mark.stroke()
        }
    }
}

final class SearchField: NSTextField {
    override func performKeyEquivalent(with e: NSEvent) -> Bool {
        if e.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command && e.charactersIgnoringModifiers == "f" {
            selectText(nil)
            return true
        }
        return super.performKeyEquivalent(with: e)
    }
}

final class SearchPanel: NSPanel, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate, NSTextFieldDelegate {
    let field = SearchField()
    var clearButton: NSButton!
    let scope = NSTextField(labelWithString: "")
    let status = NSTextField(labelWithString: "")
    let scroll = NSScrollView()
    let table = NSTableView()
    let divider = NSBox()
    var files: [URL] = []
    var directory: URL?
    var sourceID = 0
    var anchor = NSRect.zero

    let dismissButton = CloseButton()
    let scopeIcon = NSImageView()
    let lensIcon = NSImageView()
    var searchOperation: BlockOperation?
    var revision = 0 {
        didSet { searchOperation?.cancel() }
    }
    var extra: CGFloat = 0
    var tracker: Timer?
    override var canBecomeKey: Bool { true }

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 650, height: 98),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        becomesKeyOnlyIfNeeded = false
        initialFirstResponder = field
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        delegate = self
        hasShadow = true
        isOpaque = false
        backgroundColor = .clear
        isMovable = false
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        let surface = NSVisualEffectView()
        surface.material = .popover
        surface.state = .active
        surface.wantsLayer = true
        surface.layer?.cornerRadius = 18
        surface.layer?.masksToBounds = true
        surface.layer?.borderWidth = 0.5
        surface.layer?.borderColor = NSColor.gray.withAlphaComponent(0.3).cgColor
        contentView = surface
        let icon = scopeIcon
        icon.image = NSImage(systemSymbolName: "folder.fill", accessibilityDescription: "范围")
        icon.contentTintColor = .controlAccentColor
        icon.symbolConfiguration = .init(pointSize: 18, weight: .medium)
        scope.font = .systemFont(ofSize: 16, weight: .medium)
        scope.lineBreakMode = .byTruncatingMiddle
        status.font = .systemFont(ofSize: 13)
        status.textColor = .secondaryLabelColor
        status.lineBreakMode = .byTruncatingTail
        status.alignment = .right
        let dismiss = dismissButton
        dismiss.title = ""
        dismiss.toolTip = "关闭搜索（Esc）"
        dismiss.setAccessibilityLabel("关闭")
        dismiss.setAccessibilitySubrole(.closeButton)
        dismiss.target = self
        dismiss.action = #selector(performClose(_:))
        dismiss.isBordered = false
        dismiss.contentTintColor = .secondaryLabelColor
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.font = .systemFont(ofSize: 20)
        field.placeholderString = "搜索名称或输入路径前往"
        field.focusRingType = .none
        field.delegate = self
        let lens = lensIcon
        lens.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)
        lens.symbolConfiguration = .init(pointSize: 19, weight: .medium)
        lens.contentTintColor = .secondaryLabelColor
        let clear = NSButton(image: NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "清空搜索")!, target: self, action: #selector(clearQuery))
        clear.symbolConfiguration = .init(pointSize: 16, weight: .medium)
        clear.isBordered = false
        clear.contentTintColor = .secondaryLabelColor
        clearButton = clear
        field.target = self
        field.action = #selector(submit)
        field.cell?.sendsActionOnEndEditing = false
        field.controlSize = .large
        divider.boxType = .separator
        table.headerView = nil
        table.rowHeight = 54
        table.intercellSpacing = .zero
        table.backgroundColor = .clear
        table.selectionHighlightStyle = .regular
        table.dataSource = self
        table.delegate = self
        let col = NSTableColumn(identifier: .init("files"))
        col.minWidth = 1
        col.resizingMask = [.autoresizingMask]
        table.addTableColumn(col)
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        func place(_ view: NSView, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ mask: NSView.AutoresizingMask) {
            surface.addSubview(view)
            view.frame = NSRect(x: x, y: 98-y-h, width: w, height: h)
            view.autoresizingMask = mask
        }
        surface.frame = NSRect(x: 0,y: 0,width:650,height:98)
        place(icon,20,14,16,16,[.minYMargin])
        place(scope,42,14,340,18,[.minYMargin,.width])
        place(status,390,14,205,18,[.minYMargin,.minXMargin])
        place(dismiss,6,8,24,24,[.minYMargin])
        place(lens,18,52,23,23,[.minYMargin])
        place(field,49,50,546,31,[.minYMargin,.width])
        place(clear,610,53,22,22,[.minYMargin,.minXMargin])
        place(divider,16,94,618,1,[.minYMargin,.width])
        place(scroll,8,98,634,0,[.width,.height])
        initialFirstResponder = field
    }

    override func performClose(_ sender: Any?) { close() }
    override func cancelOperation(_ sender: Any?) { close() }
    func windowWillClose(_ notification: Notification) {
        tracker?.invalidate()
        tracker = nil
        restoreSpace()
        revision += 1
        files = []
        table.reloadData()
        NSRunningApplication.runningApplications(withBundleIdentifier: finderID).first?.activate()
    }

    func layoutPanel() {
        guard let screen = NSScreen.screens.max(by: { screenArea($0) < screenArea($1) }) else { return }
        let visible = screen.visibleFrame
        let width = min(anchor.width, visible.width)
        let compact = width < 400
        let usable = width - 12 - NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
        let columns = max(1, Int(usable / 222))
        let changed = columns != columnCount
        let first = max(0, table.rows(in: table.visibleRect).location) * columnCount
        columnCount = columns
        table.rowHeight = 60
        let extent = extra > 0 ? CGFloat(min(8, numberOfRows(in: table))) * table.rowHeight + 10 : 0
        let next = panelFrame(anchor, visible, extent)
        if frame.size == next.size && !changed && field.frame.minX != 42 {
            if frame.origin != next.origin { setFrameOrigin(next.origin) }
            return
        }
        setFrame(next, display: true)
        let w = next.width
        let h = next.height
        let scopeWidth = min(210, max(143, w * 0.26))
        let start = scopeWidth + 52
        scopeIcon.frame = NSRect(x: 43, y: h-41, width: 22, height: 22)
        scope.frame = NSRect(x: 71, y: h-42, width: scopeWidth-71, height: 22)
        let statusWidth = compact || status.stringValue.isEmpty ? 0 : min(108, ceil(status.fittingSize.width))
        status.isHidden = statusWidth == 0
        status.frame = NSRect(x: w - 14 - statusWidth, y: h-40, width: statusWidth, height: 18)
        let clearX = status.isHidden ? w - 36 : status.frame.minX - 32
        dismissButton.frame = NSRect(x:6,y:h-45,width:30,height:30)
        field.font = .systemFont(ofSize: compact ? 15 : 18)
        lensIcon.frame = NSRect(x:start-29,y:h-40,width:20,height:20)
        let lineHeight = ceil(field.fittingSize.height)
        field.frame = NSRect(x: start, y: (lensIcon.frame.midY - lineHeight / 2).rounded(),
                             width: max(20, clearX - start - 4), height: lineHeight)
        clearButton.frame = NSRect(x:clearX,y:h-44,width:28,height:28)
        divider.frame = NSRect(x:12,y:h-60,width:w-24,height:1)
        scroll.frame = NSRect(x:6,y:0,width:w-12,height:h-60)
        table.sizeLastColumnToFit()
        if changed {
            table.reloadData()
            if !files.isEmpty {
                let row = min(first, files.count-1) / columns
                scroll.contentView.scroll(to: NSPoint(x: 0, y: table.rect(ofRow: row).minY))
            }
        }
    }

    func screenArea(_ screen: NSScreen) -> CGFloat {
        let rect = screen.frame.intersection(anchor)
        return rect.width * rect.height
    }

    private var reservation: (original: NSRect, adjusted: NSRect)?
    private var lastCheck: TimeInterval = 0


    private func restoreSpace() {
        guard let saved = reservation else { return }
        reservation = nil
        guard let actual = try? windowBounds(sourceID), actual == saved.adjusted else { return }
        try? FinderFrame(id: sourceID, bounds: actual).setBounds(saved.original)
        anchor = saved.original
    }

    private func reserveSpace() {
        guard sourceID != 0, reservation == nil,
              NSEvent.pressedMouseButtons == 0,
              let screen = NSScreen.screens.max(by: { screenArea($0) < screenArea($1) }),
              anchor.maxY <= screen.visibleFrame.maxY + 1 else { return }
        let room = screen.visibleFrame.maxY - anchor.maxY
        guard room < 154 else { return }
        var adjusted = anchor
        let shift = min(260 - room, max(0, anchor.minY - screen.visibleFrame.minY))
        adjusted.origin.y -= shift
        adjusted.size.height -= min(260 - room - shift, max(0, anchor.height - 245))
        guard adjusted != anchor else { return }
        let original = anchor
        do {
            try FinderFrame(id: sourceID, bounds: anchor).setBounds(adjusted)
            if let actual = try windowBounds(sourceID), actual != original {
                reservation = (original, actual)
                anchor = actual
            }
        } catch { NSLog("Spotlite could not reserve space: %@", error.localizedDescription) }
    }

    private var trackingDrag = false

    // WindowServer reports live drag frames, including moves made while the panel has focus.
    private func liveBounds() -> NSRect? {
        guard sourceID != 0, let top = NSScreen.screens.first?.frame.maxY,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], 0) as? [[String: Any]] else { return nil }
        for info in windows where info[kCGWindowNumber as String] as? Int == sourceID {
            guard let data = info[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = data["X"], let y = data["Y"], let w = data["Width"], let h = data["Height"],
                  w >= 250, h >= 90 else { return nil }
            return NSRect(x: x, y: top - y - h, width: w, height: h)
        }
        return nil
    }

    private func hideForSource() {
        guard isVisible else { return }
        orderOut(nil)
        restoreSpace()
    }

    func follow(force: Bool = false) {
        guard tracker != nil else { return }
        let active = NSWorkspace.shared.frontmostApplication
        guard active?.bundleIdentifier == finderID || active?.processIdentifier == ProcessInfo.processInfo.processIdentifier else {
            hideForSource()
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        let dragging = NSEvent.pressedMouseButtons & 1 != 0
        let wasDragging = trackingDrag
        trackingDrag = dragging
        if dragging, isVisible, let live = liveBounds() {
            if anchor != live {
                reservation = nil
                anchor = live
                layoutPanel()
            }
            return
        }
        if !force && !wasDragging && now - lastCheck < (dragging ? 0.04 : 0.13) { return }
        lastCheck = now
        do {
            let current = try FinderFrame.front()
            guard (current?.id ?? 0) == sourceID, current?.bounds.isEmpty != true else {
                hideForSource()
                return
            }
            let bounds = current?.bounds ?? anchor
            guard NSScreen.screens.contains(where: { $0.frame.intersects(bounds) }) else {
                hideForSource()
                return
            }
            if bounds == anchor && isVisible && !force && !wasDragging { return }
            if bounds != anchor {
                reservation = nil
                anchor = bounds
            }
            if !dragging { reserveSpace() }
            layoutPanel()
            if !isVisible { orderFrontRegardless() }
        } catch {
            orderOut(nil)
        }
    }

    func begin() throws {
        tracker?.invalidate()
        tracker = nil
        restoreSpace()
        trackingDrag = false
        let current = try FinderFrame.front()
        sourceID = current?.id ?? 0
        anchor = current?.bounds ?? (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        directory = try currentDirectory()
        reserveSpace()
        scope.stringValue = try directory?.lastPathComponent ?? finder("tell application \"Finder\" to get name of front Finder window")
        scope.toolTip = directory?.path ?? scope.stringValue
        field.stringValue = ""
        reset()
        showAndFocus()
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            self?.follow()
        }
        tracker = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func showAndFocus() {
        makeKeyAndOrderFront(nil)
        makeFirstResponder(field)
        field.selectText(nil)
    }

    func reset() {
        revision += 1
        files = []
        clearButton.isHidden = field.stringValue.isEmpty
        table.reloadData()
        status.stringValue = ""
        status.toolTip = nil
        extra = 0
        divider.isHidden = true
        scroll.isHidden = true
        layoutPanel()
    }

    @objc func clearQuery() {
        field.stringValue = ""
        reset()
        makeFirstResponder(field)
    }

    func controlTextDidChange(_ obj: Notification) { reset() }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        if selector == #selector(NSResponder.cancelOperation(_:)) { close(); return true }
        if selector == #selector(NSResponder.insertNewline(_:)) { submit(); return true }
        return false
    }

    @objc func submit() {
        let query = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { reset(); return }
        revision += 1
        let token = revision
        clearButton.isHidden = false
        status.stringValue = "正在搜索…"
        layoutPanel()
        let folder = directory
        if let target = goToTarget(query, in: folder) {
            if NSWorkspace.shared.open(target) {
                close()
            } else {
                status.stringValue = "无法打开此项"
            layoutPanel()
                layoutPanel()
            }
            return
        }
        let id = sourceID
        let complete: (Result<[URL], Error>) -> Void = { [weak self] outcome in
            guard let self, token == self.revision else { return }
            do {
                self.files = try outcome.get()
                self.status.stringValue = self.files.isEmpty ? "没有匹配项" : "找到 \(self.files.count) 项"
                self.extra = CGFloat(min(8,self.files.count)) * 54 + (self.files.isEmpty ? 0 : 10)
                self.scroll.isHidden = self.files.isEmpty
                self.divider.isHidden = self.files.isEmpty
                self.layoutPanel()
                self.table.reloadData()
                self.scroll.contentView.scroll(to: .zero)
            } catch {
                self.status.stringValue = error.localizedDescription
                self.status.toolTip = error.localizedDescription
                self.layoutPanel()
            }
        }
        if let folder {
            let operation = BlockOperation()
            operation.addExecutionBlock { [weak operation] in
                guard let operation else { return }
                let outcome = Result { try folderMatches(folder, query) { operation.isCancelled } }
                DispatchQueue.main.async { complete(outcome) }
            }
            searchOperation = operation
            DispatchQueue.global(qos: .userInitiated).async { operation.start() }
        } else {
            complete(Result {
                guard try finder("tell application \"Finder\" to get id of front Finder window as text") == String(id) else {
                    throw NSError(domain: "Spotlite", code: 2, userInfo: [NSLocalizedDescriptionKey: "窗口已切换，请重新按 ⌘F"])
                }
                return try windowMatches(query)
            })
        }
    }

    var columnCount = 1

    func numberOfRows(in tableView: NSTableView) -> Int {
        (files.count + columnCount - 1) / columnCount
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let grid = (tableView.makeView(withIdentifier: .init("grid"), owner: nil) as? ResultRow) ?? ResultRow()
        let first = row * columnCount
        grid.configure(columns: columnCount, count: min(columnCount, files.count - first))
        for (offset, cell) in grid.cells.enumerated() {
            configure(cell, index: first + offset)
        }
        return grid
    }

    func configure(_ cell: HitCell, index: Int) {
        let url = files[index]
        cell.nameLabel.stringValue = url.lastPathComponent
        cell.detail.stringValue = url.deletingLastPathComponent().path
        cell.toolTip = url.path
        cell.icon.image = NSWorkspace.shared.icon(forFile: url.path)
        for button in [cell.reveal,cell.open] {
            button.tag = index
            button.target = self
            button.setAccessibilityLabel((button.toolTip ?? "") + " " + url.lastPathComponent)
        }
    }

    @objc func act(_ sender: NSButton) {
        guard files.indices.contains(sender.tag) else { return }
        let url = files[sender.tag]
        guard FileManager.default.fileExists(atPath: url.path) else {
            status.stringValue = "项目已移动或无法访问"
            layoutPanel()
            return
        }
        if sender.identifier?.rawValue == "reveal" {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else if !NSWorkspace.shared.open(url) {
            status.stringValue = "无法打开此项"
            layoutPanel()
        }
    }
}

final class ResultRow: NSView {
    private(set) var cells: [HitCell] = []
    private var columns = 1

    init() {
        super.init(frame: .zero)
        identifier = .init("grid")
    }
    required init?(coder: NSCoder) { return nil }

    func configure(columns: Int, count: Int) {
        self.columns = columns
        while cells.count > count { cells.removeLast().removeFromSuperview() }
        while cells.count < count {
            let cell = HitCell()
            cells.append(cell)
            addSubview(cell)
        }
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let width = bounds.width / CGFloat(columns)
        for (i, cell) in cells.enumerated() {
            let left = (CGFloat(i)*width).rounded()
            let right = (CGFloat(i+1)*width).rounded()
            cell.frame = NSRect(x:left,y:0,width:right-left,height:bounds.height)
        }
    }
}

final class HitCell: NSTableCellView {
    let icon = NSImageView()
    let nameLabel = NSTextField(labelWithString: "")
    let detail = NSTextField(labelWithString: "")
    let reveal = NSButton(title: "前往定位", target: nil, action: #selector(SearchPanel.act(_:)))
    let open = NSButton(title: "直接打开", target: nil, action: #selector(SearchPanel.act(_:)))

    init() {
        super.init(frame: NSRect(x: 0,y: 0,width: 620,height: 54))
        identifier = .init("hit")
        icon.frame = NSRect(x: 10, y: 11, width: 32, height: 32)
        icon.imageScaling = .scaleProportionallyUpOrDown
        addSubview(icon)
        nameLabel.font = .systemFont(ofSize: 14, weight: .medium)
        detail.font = .systemFont(ofSize: 11)
        detail.textColor = .secondaryLabelColor
        for label in [nameLabel,detail] {
            label.lineBreakMode = .byTruncatingMiddle
            addSubview(label)
        }
        reveal.identifier = .init("reveal")
        for (button, symbol) in [(reveal, "scope"), (open, "arrow.up.forward.square")] {
            button.toolTip = button.title
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: button.title)
            button.image?.isTemplate = true
            button.symbolConfiguration = .init(pointSize: 15, weight: .medium)
            button.imagePosition = .imageOnly
            button.isBordered = false
            button.showsBorderOnlyWhileMouseInside = true
            button.contentTintColor = .controlAccentColor
            addSubview(button)
        }
    }

    override func layout() {
        super.layout()
        let w = bounds.width
        icon.isHidden = w < 260
        let x: CGFloat = icon.isHidden ? 8 : 44
        let available = max(1, w - x - 72)
        icon.frame = NSRect(x:8,y:15,width:28,height:30)
        nameLabel.frame = NSRect(x:x,y:31,width:available,height:19)
        detail.frame = NSRect(x:x,y:11,width:available,height:17)
        reveal.frame = NSRect(x:w-66,y:15,width:30,height:30)
        open.frame = NSRect(x:w-34,y:15,width:30,height:30)
    }
    required init?(coder: NSCoder) { return nil }
}

let panel = SearchPanel()

func searchFolder() {
    guard !searching, NSWorkspace.shared.frontmostApplication?.bundleIdentifier == finderID else { return }
    searching = true
    updateShortcut()
    defer { searching = false; updateShortcut() }
    do { try panel.begin() }
    catch {
        panel.anchor = NSScreen.main?.visibleFrame ?? NSRect(x: 0,y: 0,width: 800,height: 600)
        panel.reset()
        panel.scope.stringValue = "无法读取访达窗口"
        panel.status.stringValue = error.localizedDescription
        panel.status.toolTip = error.localizedDescription
        panel.showAndFocus()
    }
}

var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
    DispatchQueue.main.async { searchFolder() }
    return noErr
}, 1, &event, nil, nil)
let observer = NSWorkspace.shared.notificationCenter.addObserver(
    forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
) { _ in updateShortcut(); panel.follow(force: true) }
let spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
    forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
) { _ in panel.follow(force: true) }
updateShortcut()
app.run()
