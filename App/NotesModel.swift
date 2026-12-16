import Combine
import ServiceManagement
import SwiftUI
import WidgetKit

final class NotesModel: ObservableObject {
    @Published private(set) var data: NotesData
    @Published private(set) var direction: Edge = .trailing
    @Published var confirmingDelete = false
    @Published var showingList = false
    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled
    weak var editor: ChecklistTextView?
    private var saveSubscription: AnyCancellable?
    private var widgetIsStale = false

    init() {
        var data = NotesStore.load() ?? NotesData()
        if data.notes.isEmpty { data.notes = [Note(fontSize: data.fontSize)] }
        data.current = min(max(data.current, 0), data.notes.count - 1)
        data.deleted.removeAll { Date().timeIntervalSince($0.deletedAt) > NotesData.keepDeletedFor }
        self.data = data
        saveSubscription = $data.dropFirst()
            .debounce(for: .milliseconds(400), scheduler: RunLoop.main)
            .sink { NotesStore.save($0) }
    }

    var note: Note { data.currentNote }

    func edit(_ change: (inout Note) -> Void) {
        change(&data.notes[data.current])
        widgetIsStale = true
    }

    func go(to index: Int) {
        guard data.notes.indices.contains(index), index != data.current else { return }
        direction = index > data.current ? .trailing : .leading
        withAnimation(.smooth(duration: 0.3)) { data.current = index }
    }

    func next() { go(to: data.current + 1) }
    func previous() { go(to: data.current - 1) }

    func open(_ id: UUID) {
        if let index = data.notes.firstIndex(where: { $0.id == id }) { go(to: index) }
        showingList = false
    }

    func add() {
        showingList = false
        if note.isEmpty { return }
        data.notes.append(Note(fontSize: data.fontSize))
        go(to: data.notes.count - 1)
    }

    func openSlot(_ slot: Int) {
        guard data.slots.indices.contains(slot) else { return }
        showingList = false
        if let index = data.noteIndex(forSlot: slot) {
            go(to: index)
            return
        }
        let freeEmptyNote = data.notes.indices.first {
            data.notes[$0].isEmpty && data.slots(showing: data.notes[$0].id).isEmpty
        }
        let index = freeEmptyNote ?? {
            data.notes.append(Note(fontSize: data.fontSize))
            return data.notes.count - 1
        }()
        data.slots[slot] = data.notes[index].id
        go(to: index)
        refreshWidget()
    }

    func moveSlot(_ slot: Int, by step: Int) {
        guard data.slots.indices.contains(slot) else { return }
        let index = min(max((data.noteIndex(forSlot: slot) ?? 0) + step, 0), data.notes.count - 1)
        data.slots[slot] = data.notes[index].id
        refreshWidget()
    }

    func toggleItem(onSlot slot: Int, line: Int) {
        guard let index = data.noteIndex(forSlot: slot) else { return }
        var lines = data.notes[index].body.components(separatedBy: .newlines)
        guard lines.indices.contains(line) else { return }
        let raw = lines[line]
        let indent = raw.prefix { $0 == " " || $0 == "\t" }
        let rest = raw.dropFirst(indent.count)
        guard let marker = ChecklistMarker.find(in: String(rest)) else { return }
        lines[line] = indent + (marker.done ? ChecklistMarker.open[0] : ChecklistMarker.done) + rest.dropFirst(marker.length)
        data.notes[index].body = lines.joined(separator: "\n")
        refreshWidget()
    }

    func isShown(onSlot slot: Int) -> Bool {
        data.slots.indices.contains(slot) && data.slots[slot] == note.id
    }

    func toggleSlot(_ slot: Int) {
        guard data.slots.indices.contains(slot) else { return }
        data.slots[slot] = isShown(onSlot: slot) ? nil : note.id
        refreshWidget()
    }

    func move(from source: IndexSet, to destination: Int) {
        let currentID = note.id
        data.notes.move(fromOffsets: source, toOffset: destination)
        data.current = data.notes.firstIndex { $0.id == currentID } ?? 0
        refreshWidget()
    }

    func deleteCurrent() {
        confirmingDelete = false
        direction = .leading
        withAnimation(.smooth(duration: 0.3)) { delete(note.id) }
    }

    func delete(_ id: UUID) {
        guard let index = data.notes.firstIndex(where: { $0.id == id }) else { return }
        let currentID = note.id
        let removed = data.notes.remove(at: index)
        if !removed.isEmpty {
            data.deleted.insert(DeletedNote(note: removed, deletedAt: Date()), at: 0)
        }
        for slot in data.slots(showing: id) { data.slots[slot] = nil }
        if data.notes.isEmpty { data.notes = [Note(fontSize: data.fontSize)] }
        data.current = data.notes.firstIndex { $0.id == currentID } ?? min(index, data.notes.count - 1)
        refreshWidget()
    }

    func restore(_ id: UUID) {
        guard let index = data.deleted.firstIndex(where: { $0.id == id }) else { return }
        data.notes.append(data.deleted.remove(at: index).note)
        open(id)
        refreshWidget()
    }

    func changeFontSize(by step: Double) {
        let size = min(max(note.fontSize + step, NotesData.fontSizes.lowerBound), NotesData.fontSizes.upperBound)
        data.notes[data.current].fontSize = size
        data.fontSize = size
        refreshWidget()
    }

    func setColor(_ color: NoteColor) {
        data.notes[data.current].color = color
        refreshWidget()
    }

    func toggleHeader() {
        data.showHeader.toggle()
        refreshWidget()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        try? enabled ? service.register() : service.unregister()
        launchAtLogin = service.status == .enabled
    }

    func refreshWidgetIfEdited() {
        if widgetIsStale { refreshWidget() }
    }

    private func refreshWidget() {
        widgetIsStale = false
        NotesStore.save(data)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
