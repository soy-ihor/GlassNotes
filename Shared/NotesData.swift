import Foundation

enum NoteColor: String, Codable, CaseIterable {
    case blue, orange, green, red, purple, pink, yellow, gray
}

struct Note: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var body = ""
    var color = NoteColor.blue
    var fontSize: Double = 14

    var isEmpty: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var lines: [NoteLine] {
        var result = body.components(separatedBy: .newlines).map(NoteLine.init)
        while result.last == .gap { result.removeLast() }
        return result
    }

    var openItemCount: Int {
        lines.filter { if case .item(_, done: false) = $0 { true } else { false } }.count
    }

    var displayTitle: String {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty { return title }
        for line in lines {
            switch line {
            case .item(let text, _), .text(let text): return text
            case .gap: continue
            }
        }
        return "Empty note"
    }
}

extension Note {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        body = try container.decodeIfPresent(String.self, forKey: .body) ?? ""
        color = (try? container.decodeIfPresent(NoteColor.self, forKey: .color)) ?? .blue
        fontSize = try container.decodeIfPresent(Double.self, forKey: .fontSize) ?? 0
    }
}

enum ChecklistMarker {
    static let open = ["- ", "* ", "• "]
    static let done = "+ "

    static func find(in line: String) -> (length: Int, done: Bool)? {
        if line.hasPrefix(done) { return (done.count, true) }
        for marker in open where line.hasPrefix(marker) { return (marker.count, false) }
        return nil
    }
}

enum NoteLine: Hashable {
    case item(String, done: Bool)
    case text(String)
    case gap

    init(_ raw: String) {
        let line = raw.trimmingCharacters(in: .whitespaces)
        if line.isEmpty {
            self = .gap
        } else if let marker = ChecklistMarker.find(in: line) {
            self = .item(String(line.dropFirst(marker.length)), done: marker.done)
        } else {
            self = .text(line)
        }
    }
}

struct DeletedNote: Codable, Equatable, Identifiable {
    var note: Note
    var deletedAt: Date

    var id: UUID { note.id }
}

struct NotesData: Codable, Equatable {
    static let fontSizes: ClosedRange<Double> = 10...28
    static let slotCount = 3
    static let keepDeletedFor: TimeInterval = 7 * 24 * 60 * 60

    var notes: [Note]
    var current: Int
    var fontSize: Double
    var showHeader: Bool
    var slots: [UUID?]
    var deleted: [DeletedNote]

    init(notes: [Note] = [Note()], current: Int = 0, fontSize: Double = 14, showHeader: Bool = true,
         slots: [UUID?]? = nil, deleted: [DeletedNote] = []) {
        self.notes = notes
        self.current = current
        self.fontSize = fontSize
        self.showHeader = showHeader
        self.slots = slots ?? Self.defaultSlots(for: notes)
        self.deleted = deleted
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fontSize = try container.decodeIfPresent(Double.self, forKey: .fontSize) ?? 14
        var notes = try container.decodeIfPresent([Note].self, forKey: .notes) ?? [Note()]
        for index in notes.indices where notes[index].fontSize == 0 { notes[index].fontSize = fontSize }
        self.init(notes: notes,
                  current: try container.decodeIfPresent(Int.self, forKey: .current) ?? 0,
                  fontSize: fontSize,
                  showHeader: try container.decodeIfPresent(Bool.self, forKey: .showHeader) ?? true,
                  slots: try container.decodeIfPresent([UUID?].self, forKey: .slots),
                  deleted: try container.decodeIfPresent([DeletedNote].self, forKey: .deleted) ?? [])
        while slots.count < Self.slotCount { slots.append(nil) }
    }

    private static func defaultSlots(for notes: [Note]) -> [UUID?] {
        (0..<slotCount).map { notes.indices.contains($0) ? notes[$0].id : nil }
    }

    var currentNote: Note {
        notes.indices.contains(current) ? notes[current] : notes.first ?? Note()
    }

    func noteIndex(forSlot slot: Int) -> Int? {
        guard slots.indices.contains(slot), let id = slots[slot] else { return nil }
        return notes.firstIndex { $0.id == id }
    }

    func slots(showing id: UUID) -> [Int] {
        slots.indices.filter { slots[$0] == id }
    }

    static let sample = NotesData(notes: [Note(
        title: "Today",
        body: "- Reply to the email\n- Review the pull request\n+ Water the plants")])
}

enum NotesStore {
    static let widgetKinds = ["GlassNotes", "GlassNotes.2", "GlassNotes.3"]

    static let directory: URL = {
        let home = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        return URL(fileURLWithPath: home)
            .appending(path: "Library/Application Support/GlassNotes", directoryHint: .isDirectory)
    }()

    static var file: URL { directory.appending(path: "notes.json") }

    static func load() -> NotesData? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(NotesData.self, from: data)
    }

    static func save(_ notes: NotesData) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(notes) else { return }
        try? data.write(to: file, options: .atomic)
    }
}
