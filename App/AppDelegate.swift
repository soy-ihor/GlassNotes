import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = NotesModel()
    private var statusItem: NSStatusItem!
    private var panel: NotesPanel?
    private var lastPanelClose = Date.distantPast
    private var scrollMonitor: Any?
    private var swipe = SwipeTracker()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: "Glass Notes")
            button.toolTip = "Glass Notes"
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "glassnotes" {
            let slot = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "slot" }?.value.flatMap(Int.init) ?? 0
            switch url.host() {
            case "next": model.moveSlot(slot, by: 1)
            case "previous": model.moveSlot(slot, by: -1)
            default:
                model.openSlot(slot)
                showPanel()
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

    private func showPanel() {
        if let panel {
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
        placePanel()
        panel.makeKeyAndOrderFront(nil)
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, event.window === self.panel, !self.model.showingList else { return event }
            let result = self.swipe.handle(event)
            if result.step != 0 { self.model.go(to: self.model.data.current + result.step) }
            return result.consumed ? nil : event
        }
    }

    private func placePanel() {
        let insets = NotesView.glassInsets
        let size = NSSize(width: NotesView.size.width + insets.left + insets.right,
                          height: NotesView.size.height + insets.top + insets.bottom)
        guard let panel, let anchor = statusItem.button?.window?.frame,
              let screen = statusItem.button?.window?.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let x = min(max(anchor.midX - size.width / 2, visible.minX - insets.left + 8),
                    visible.maxX - size.width + insets.right - 8)
        let top = anchor.minY - 6 + insets.top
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
