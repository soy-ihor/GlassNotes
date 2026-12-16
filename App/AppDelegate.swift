import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = NotesModel()
    private var statusItem: NSStatusItem!
    private var panel: NotesPanel?
    private var lastPanelClose = Date.distantPast
    private var scrollMonitor: Any?
    private var swipe = SwipeTracker()
    private var pendingURLs: [URL]? = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: "Glass Notes")
            button.toolTip = "Glass Notes"
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        let urls = pendingURLs ?? []
        pendingURLs = nil
        DispatchQueue.main.async { self.handle(urls) }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if pendingURLs != nil {
            pendingURLs?.append(contentsOf: urls)
        } else {
            handle(urls)
        }
    }

    private func handle(_ urls: [URL]) {
        for url in urls where url.scheme == "glassnotes" {
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func number(_ name: String) -> Int? { query.first { $0.name == name }?.value.flatMap(Int.init) }
            let slot = number("slot") ?? 0
            switch url.host() {
            case "next": model.moveSlot(slot, by: 1)
            case "previous": model.moveSlot(slot, by: -1)
            case "toggle": model.toggleItem(onSlot: slot, line: number("line") ?? -1)
            default:
                model.openSlot(slot)
                showPanel(near: NSEvent.mouseLocation)
            }
        }
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            closePanel()
            let menu = NSMenu()
            menu.addItem(withTitle: "Quit Glass Notes", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else if panel != nil {
            closePanel()
        } else if Date().timeIntervalSince(lastPanelClose) > 0.3 {
            showPanel()
        }
    }

    private func showPanel(near point: NSPoint? = nil) {
        if let panel {
            placePanel(near: point)
            panel.makeKeyAndOrderFront(nil)
            return
        }
        let panel = NotesPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: NotesView(model: model))
        panel.onCommand = { [weak self] command in self?.perform(command) }
        self.panel = panel
        placePanel(near: point)
        panel.makeKeyAndOrderFront(nil)
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, event.window === self.panel, !self.model.showingList else { return event }
            let result = self.swipe.handle(event)
            if result.step != 0 { self.model.go(to: self.model.data.current + result.step) }
            return result.consumed ? nil : event
        }
    }

    private func placePanel(near point: NSPoint?) {
        let insets = NotesView.glassInsets
        let size = NSSize(width: NotesView.size.width + insets.left + insets.right,
                          height: NotesView.size.height + insets.top + insets.bottom)
        guard let panel else { return }
        let icon = statusItem.button?.window.flatMap { window in
            window.screen.map { (frame: window.frame, screen: $0) }
        }
        let anchor: NSRect
        let screen: NSScreen
        if let point, let pointScreen = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) {
            anchor = NSRect(x: point.x, y: point.y + 6, width: 0, height: 0)
            screen = pointScreen
        } else if let icon, icon.frame.height > 0 {
            anchor = icon.frame
            screen = icon.screen
        } else if let main = NSScreen.main {
            anchor = NSRect(x: main.visibleFrame.maxX - size.width / 2, y: main.visibleFrame.maxY + 6, width: 0, height: 0)
            screen = main
        } else {
            return
        }
        let visible = screen.visibleFrame
        let x = min(max(anchor.midX - size.width / 2, visible.minX - insets.left + 8),
                    visible.maxX - size.width + insets.right - 8)
        let top = min(max(anchor.minY - 6 + insets.top, visible.minY + size.height - insets.bottom + 8),
                      visible.maxY + insets.top)
        panel.setFrame(NSRect(x: x, y: top - size.height, width: size.width, height: size.height), display: true)
    }

    private func perform(_ command: NotesPanel.Command) {
        switch command {
        case .newNote: model.add()
        case .previous: model.previous()
        case .next: model.next()
        case .larger: model.changeFontSize(by: 1)
        case .smaller: model.changeFontSize(by: -1)
        case .checklist: model.editor?.toggleChecklist()
        case .close: closePanel()
        }
    }

    private func closePanel() {
        guard let panel else { return }
        self.panel = nil
        if let scrollMonitor { NSEvent.removeMonitor(scrollMonitor) }
        scrollMonitor = nil
        lastPanelClose = Date()
        panel.close()
        model.refreshWidgetIfEdited()
    }

    func windowDidResignKey(_ notification: Notification) {
        closePanel()
    }
}
