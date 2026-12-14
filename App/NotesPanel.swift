import AppKit
import Carbon

final class NotesPanel: NSPanel {
    enum Command { case newNote, previous, next, larger, smaller, checklist, close }

    var onCommand: ((Command) -> Void)?

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onCommand?(.close)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if let action = Self.editAction(keyCode: Int(event.keyCode), modifiers: modifiers),
           NSApp.sendAction(action, to: nil, from: self) {
            return true
        }
        if let command = Self.command(keyCode: Int(event.keyCode), modifiers: modifiers) {
            onCommand?(command)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    private static func editAction(keyCode: Int, modifiers: NSEvent.ModifierFlags) -> Selector? {
        switch (keyCode, modifiers) {
        case (kVK_ANSI_X, [.command]): return #selector(NSText.cut(_:))
        case (kVK_ANSI_C, [.command]): return #selector(NSText.copy(_:))
        case (kVK_ANSI_V, [.command]): return #selector(NSText.paste(_:))
        case (kVK_ANSI_A, [.command]): return #selector(NSText.selectAll(_:))
        case (kVK_ANSI_Z, [.command]): return Selector(("undo:"))
        case (kVK_ANSI_Z, [.command, .shift]): return Selector(("redo:"))
        default: return nil
        }
    }

    private static func command(keyCode: Int, modifiers: NSEvent.ModifierFlags) -> Command? {
        guard modifiers == [.command] || modifiers == [.command, .shift] else { return nil }
        switch keyCode {
        case kVK_ANSI_N: return .newNote
        case kVK_ANSI_LeftBracket: return .previous
        case kVK_ANSI_RightBracket: return .next
        case kVK_ANSI_Equal, kVK_ANSI_KeypadPlus: return .larger
        case kVK_ANSI_Minus, kVK_ANSI_KeypadMinus: return .smaller
        case kVK_ANSI_L: return .checklist
        case kVK_ANSI_W: return .close
        default: return nil
        }
    }
}

struct SwipeTracker {
    private var horizontal: Bool?
    private var distance: CGFloat = 0
    private var fired = false

    mutating func handle(_ event: NSEvent) -> (consumed: Bool, step: Int) {
        if event.phase.isEmpty {
            return (horizontal == true && !event.momentumPhase.isEmpty, 0)
        }
        if event.phase.contains(.began) {
            horizontal = nil
            distance = 0
            fired = false
        }
        let dx = event.isDirectionInvertedFromDevice ? event.scrollingDeltaX : -event.scrollingDeltaX
        if horizontal == nil, abs(dx) + abs(event.scrollingDeltaY) > 1 {
            horizontal = abs(dx) > abs(event.scrollingDeltaY)
        }
        guard horizontal == true else { return (false, 0) }
        distance += dx
        if !fired, abs(distance) > 40 {
            fired = true
            return (true, distance < 0 ? 1 : -1)
        }
        return (true, 0)
    }
}
