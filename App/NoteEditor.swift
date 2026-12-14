import AppKit
import SwiftUI

final class ChecklistTextView: NSTextView {
    var onChange: ((String) -> Void)?
    var fontSize: CGFloat = 14 {
        didSet { if fontSize != oldValue { restyle() } }
    }
    var tint: NSColor = .controlAccentColor {
        didSet { if tint != oldValue { needsDisplay = true } }
    }

    private var font_: NSFont { .systemFont(ofSize: fontSize) }
    private var circleSize: CGFloat { (fontSize * 1.1).rounded() }
    private var markerWidth: CGFloat { circleSize + (fontSize * 0.55).rounded() }
    private var lineSpacing: CGFloat { (fontSize * 0.35).rounded() }

    static func make() -> ChecklistTextView {
        let view = ChecklistTextView(usingTextLayoutManager: false)
        view.isRichText = false
        view.allowsUndo = true
        view.drawsBackground = false
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.minSize = .zero
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        return view
    }

    func setText(_ text: String) {
        guard string != text else { return }
        string = text
        restyle()
    }

    override func didChangeText() {
        super.didChangeText()
        restyle()
        onChange?(string)
    }

    private func paragraphs() -> [(range: NSRange, marker: (length: Int, done: Bool)?)] {
        let text = string as NSString
        var result: [(NSRange, (length: Int, done: Bool)?)] = []
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: .byParagraphs) { line, range, _, _ in
            result.append((range, line.flatMap(ChecklistMarker.find)))
        }
        if text.length == 0 || text.hasSuffix("\n") {
            result.append((NSRange(location: text.length, length: 0), nil))
        }
        return result
    }

    func restyle() {
        guard let storage = textStorage, !hasMarkedText() else { return }
        let font = font_
        let plain = NSMutableParagraphStyle()
        plain.paragraphSpacing = lineSpacing
        let item = NSMutableParagraphStyle()
        item.paragraphSpacing = lineSpacing
        item.headIndent = markerWidth
        let base: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor, .paragraphStyle: plain]

        storage.beginEditing()
        storage.setAttributes(base, range: NSRange(location: 0, length: storage.length))
        for paragraph in paragraphs() {
            guard let marker = paragraph.marker else { continue }
            let markerRange = NSRange(location: paragraph.range.location, length: marker.length)
            let natural = (storage.attributedSubstring(from: markerRange).string as NSString).size(withAttributes: [.font: font]).width
            storage.addAttributes([.paragraphStyle: item, .foregroundColor: NSColor.clear], range: markerRange)
            storage.addAttribute(.kern, value: markerWidth - natural, range: NSRange(location: markerRange.upperBound - 1, length: 1))
            let lineRange = NSRange(location: markerRange.location, length: paragraph.range.length)
            storage.addAttribute(.paragraphStyle, value: item, range: lineRange)
            if marker.done {
                let rest = NSRange(location: markerRange.upperBound, length: paragraph.range.length - marker.length)
                storage.addAttributes([.foregroundColor: NSColor.secondaryLabelColor,
                                       .strikethroughStyle: NSUnderlineStyle.single.rawValue], range: rest)
            }
        }
        storage.endEditing()
        typingAttributes = base
        needsDisplay = true
    }

    private func circleRect(for paragraph: NSRange) -> NSRect? {
        guard let layoutManager, paragraph.length > 0 else { return nil }
        let glyph = layoutManager.glyphIndexForCharacter(at: paragraph.location)
        let fragment = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        let baseline = fragment.minY + layoutManager.location(forGlyphAt: glyph).y + textContainerOrigin.y
        let centerY = baseline - font_.capHeight / 2
        let x = fragment.minX + layoutManager.location(forGlyphAt: glyph).x + textContainerOrigin.x
        return NSRect(x: x, y: centerY - circleSize / 2, width: circleSize, height: circleSize)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        for paragraph in paragraphs() {
            guard let marker = paragraph.marker, let rect = circleRect(for: paragraph.range) else { continue }
            if marker.done {
                tint.setFill()
                NSBezierPath(ovalIn: rect).fill()
                let check = NSBezierPath()
                check.move(to: NSPoint(x: rect.minX + rect.width * 0.28, y: rect.minY + rect.height * 0.52))
                check.line(to: NSPoint(x: rect.minX + rect.width * 0.44, y: rect.minY + rect.height * 0.68))
                check.line(to: NSPoint(x: rect.minX + rect.width * 0.73, y: rect.minY + rect.height * 0.34))
                check.lineWidth = max(1.4, rect.width * 0.11)
                check.lineCapStyle = .round
                check.lineJoinStyle = .round
                NSColor.white.setStroke()
                check.stroke()
            } else {
                let ring = NSBezierPath(ovalIn: rect.insetBy(dx: 0.6, dy: 0.6))
                ring.lineWidth = 1.2
                NSColor.tertiaryLabelColor.setStroke()
                ring.stroke()
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        for paragraph in paragraphs() {
            guard let marker = paragraph.marker, let rect = circleRect(for: paragraph.range),
                  rect.insetBy(dx: -4, dy: -4).contains(point) else { continue }
            replace(NSRange(location: paragraph.range.location, length: marker.length),
                    with: marker.done ? ChecklistMarker.open[0] : ChecklistMarker.done)
            return
        }
        super.mouseDown(with: event)
    }

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        var ranges = ranges
        if ranges.count == 1, ranges[0].rangeValue.length == 0 {
            let location = ranges[0].rangeValue.location
            if let paragraph = paragraphs().first(where: { NSLocationInRange(location, $0.range) || location == $0.range.upperBound }),
               let marker = paragraph.marker, location < paragraph.range.location + marker.length {
                ranges = [NSValue(range: NSRange(location: paragraph.range.location + marker.length, length: 0))]
            }
        }
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
    }

    override func insertNewline(_ sender: Any?) {
        let caret = selectedRange()
        guard caret.length == 0,
              let paragraph = paragraphs().first(where: { $0.range.length > 0 && caret.location >= $0.range.location && caret.location <= $0.range.upperBound }),
              let marker = paragraph.marker else {
            super.insertNewline(sender)
            return
        }
        if paragraph.range.length == marker.length {
            replace(NSRange(location: paragraph.range.location, length: marker.length), with: "", moveCaret: true)
        } else {
            insertText("\n" + ChecklistMarker.open[0], replacementRange: caret)
        }
    }

    override func deleteBackward(_ sender: Any?) {
        let caret = selectedRange()
        if caret.length == 0,
           let paragraph = paragraphs().first(where: { $0.marker != nil && caret.location == $0.range.location + $0.marker!.length }),
           let marker = paragraph.marker {
            replace(NSRange(location: paragraph.range.location, length: marker.length), with: "", moveCaret: true)
            return
        }
        super.deleteBackward(sender)
    }

    func toggleChecklist() {
        let selection = selectedRange()
        let touched = paragraphs().filter {
            NSIntersectionRange($0.range, selection).length > 0
                || NSLocationInRange(selection.location, $0.range)
                || selection.location == $0.range.upperBound
        }
        guard !touched.isEmpty else { return }
        let removing = touched.allSatisfy { $0.marker != nil }
        undoManager?.beginUndoGrouping()
        for paragraph in touched.reversed() {
            if removing, let marker = paragraph.marker {
                replace(NSRange(location: paragraph.range.location, length: marker.length), with: "")
            } else if paragraph.marker == nil {
                replace(NSRange(location: paragraph.range.location, length: 0), with: ChecklistMarker.open[0])
            }
        }
        undoManager?.endUndoGrouping()
    }

    private func replace(_ range: NSRange, with replacement: String, moveCaret: Bool = false) {
        guard shouldChangeText(in: range, replacementString: replacement) else { return }
        textStorage?.replaceCharacters(in: range, with: replacement)
        didChangeText()
        if moveCaret {
            setSelectedRange(NSRange(location: range.location + (replacement as NSString).length, length: 0))
        }
    }
}

struct NoteEditor: NSViewRepresentable {
    @ObservedObject var model: NotesModel
    var focused: Bool

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        let textView = ChecklistTextView.make()
        textView.fontSize = model.note.fontSize
        textView.tint = NSColor(model.note.color.color)
        textView.setText(model.note.body)
        textView.restyle()
        textView.onChange = { [weak model] text in model?.edit { $0.body = text } }
        scrollView.documentView = textView
        model.editor = textView
        if focused {
            DispatchQueue.main.async { textView.window?.makeFirstResponder(textView) }
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? ChecklistTextView else { return }
        textView.fontSize = model.note.fontSize
        textView.tint = NSColor(model.note.color.color)
        textView.setText(model.note.body)
        model.editor = textView
    }
}
