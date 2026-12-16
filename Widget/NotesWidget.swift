import SwiftUI
import WidgetKit

struct NotesEntry: TimelineEntry {
    let date: Date
    let data: NotesData?
    let slot: Int

    var noteIndex: Int? {
        guard let data, let index = data.noteIndex(forSlot: slot), !data.notes[index].isEmpty else { return nil }
        return index
    }
}

struct NotesProvider: TimelineProvider {
    let slot: Int

    func placeholder(in context: Context) -> NotesEntry {
        NotesEntry(date: .now, data: .sample, slot: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (NotesEntry) -> Void) {
        let entry = NotesEntry(date: .now, data: NotesStore.load(), slot: slot)
        completion(context.isPreview && entry.noteIndex == nil ? placeholder(in: context) : entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NotesEntry>) -> Void) {
        completion(Timeline(entries: [NotesEntry(date: .now, data: NotesStore.load(), slot: slot)], policy: .never))
    }
}

struct NotesWidgetView: View {
    let entry: NotesEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let data = entry.data, let index = entry.noteIndex {
                content(data, index: index)
            } else {
                emptyState(entry.data)
            }
        }
        .containerBackground(.background, for: .widget)
        .widgetURL(url("open"))
    }

    private func url(_ action: String) -> URL {
        URL(string: "glassnotes://\(action)?slot=\(entry.slot)")!
    }

    private func content(_ data: NotesData, index: Int) -> some View {
        let note = data.notes[index]
        let size = note.fontSize
        return VStack(alignment: .leading, spacing: size * 0.55) {
            if data.showHeader, !note.title.isEmpty {
                header(note, size: size)
            }
            NoteLinesView(lines: note.lines, size: size, tint: note.color.color) { line in
                URL(string: "glassnotes://toggle?slot=\(entry.slot)&line=\(line)")!
            }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
            if family != .systemSmall, data.notes.count > 1 {
                pager(data, index: index)
            }
        }
    }

    private func header(_ note: Note, size: Double) -> some View {
        VStack(alignment: .leading, spacing: size * 0.45) {
            HStack(alignment: .firstTextBaseline) {
                Text(note.title)
                    .font(.system(size: size * 1.3, weight: .bold))
                    .foregroundStyle(note.color.color)
                    .lineLimit(1)
                    .widgetAccentable()
                Spacer(minLength: 4)
                if note.openItemCount > 0 {
                    Text("\(note.openItemCount)")
                        .font(.system(size: size * 1.3, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
            Divider()
        }
    }

    private func pager(_ data: NotesData, index: Int?) -> some View {
        HStack(spacing: 10) {
            Spacer()
            Link(destination: url("previous")) {
                Image(systemName: "chevron.left")
            }
            Text("\(index.map { $0 + 1 } ?? 0) / \(data.notes.count)")
                .monospacedDigit()
            Link(destination: url("next")) {
                Image(systemName: "chevron.right")
            }
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(.secondary)
    }

    private func emptyState(_ data: NotesData?) -> some View {
        VStack(spacing: 6) {
            Spacer()
            Image(systemName: "note.text")
                .font(.system(size: 22))
                .foregroundStyle(.tint)
            Text("Click to write a note")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer()
            if let data, family != .systemSmall, data.notes.count > 1 {
                pager(data, index: data.noteIndex(forSlot: entry.slot))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

func notesWidget(slot: Int) -> some WidgetConfiguration {
    let name: String = "Glass Notes \(slot + 1)"
    return StaticConfiguration(kind: NotesStore.widgetKinds[slot], provider: NotesProvider(slot: slot)) { entry in
        NotesWidgetView(entry: entry)
    }
    .configurationDisplayName(name)
    .description("Shows its own note. Pick it with ‹ › on the widget or in the app’s ⋯ menu.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
}

struct NotesWidget1: Widget {
    var body: some WidgetConfiguration { notesWidget(slot: 0) }
}

struct NotesWidget2: Widget {
    var body: some WidgetConfiguration { notesWidget(slot: 1) }
}

struct NotesWidget3: Widget {
    var body: some WidgetConfiguration { notesWidget(slot: 2) }
}

@main
struct NotesWidgetBundle: WidgetBundle {
    var body: some Widget {
        NotesWidget1()
        NotesWidget2()
        NotesWidget3()
    }
}
