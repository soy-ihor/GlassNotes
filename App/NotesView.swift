import SwiftUI

struct NotesView: View {
    static let size = CGSize(width: 340, height: 420)
    static let glassInsets = NSEdgeInsets(top: 12, left: 24, bottom: 36, right: 24)

    @ObservedObject var model: NotesModel
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            toolbar
            if model.showingList {
                notesList
            } else {
                page
                    .id(model.note.id)
                    .transition(.push(from: model.direction))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .clipped()
                if model.confirmingDelete {
                    deleteBar
                } else {
                    bottomBar
                }
            }
        }
        .padding(16)
        .frame(width: Self.size.width, height: Self.size.height)
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
        .padding(EdgeInsets(top: Self.glassInsets.top, leading: Self.glassInsets.left,
                            bottom: Self.glassInsets.bottom, trailing: Self.glassInsets.right))
        .onChange(of: model.note.id) { model.confirmingDelete = false }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            if model.showingList {
                Text("All Notes")
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.leading, 4)
            } else {
                glassButton("chevron.left", disabled: model.data.current == 0) { model.previous() }
                pageIndicator
                glassButton("chevron.right", disabled: model.data.current == model.data.notes.count - 1) { model.next() }
            }
            Spacer()
            glassButton(model.showingList ? "xmark" : "list.bullet", disabled: false) {
                withAnimation(.smooth(duration: 0.25)) { model.showingList.toggle() }
            }
            glassButton("plus", disabled: model.note.isEmpty && !model.showingList) {
                model.add()
                titleFocused = model.data.showHeader
            }
            menu
        }
    }

    @ViewBuilder
    private var pageIndicator: some View {
        let count = model.data.notes.count
        if count <= 6 {
            HStack(spacing: 6) {
                ForEach(0..<count, id: \.self) { index in
                    Circle()
                        .fill(index == model.data.current ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                        .frame(width: 7, height: 7)
                        .contentShape(.rect.inset(by: -3))
                        .onTapGesture { model.go(to: index) }
                }
            }
        } else {
            Text("\(model.data.current + 1) / \(count)")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private var menu: some View {
        Menu {
            Section("Show on Widget") {
                ForEach(0..<NotesData.slotCount, id: \.self) { slot in
                    Toggle("Glass Notes \(slot + 1)",
                           isOn: Binding(get: { model.isShown(onSlot: slot) }, set: { _ in model.toggleSlot(slot) }))
                }
            }
            Divider()
            Toggle("Show Header", isOn: Binding(get: { model.data.showHeader }, set: { _ in model.toggleHeader() }))
            Button("Delete Note…", role: .destructive) {
                model.showingList = false
                model.confirmingDelete = true
            }
            Divider()
            Toggle("Launch at Login", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
            Button("Quit Glass Notes") { NSApp.terminate(nil) }
        } label: {
            Image(systemName: "ellipsis")
                .frame(width: 16, height: 16)
        }
        .menuIndicator(.hidden)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .fixedSize()
    }

    private var page: some View {
        let note = model.note
        return VStack(alignment: .leading, spacing: 8) {
            if model.data.showHeader {
                TextField("Title", text: Binding(get: { model.note.title }, set: { value in model.edit { $0.title = value } }))
                    .textFieldStyle(.plain)
                    .font(.system(size: note.fontSize * 1.3, weight: .bold))
                    .foregroundStyle(note.color.color)
                    .focused($titleFocused)
                    .onSubmit {
                        if let editor = model.editor { editor.window?.makeFirstResponder(editor) }
                    }
                Divider()
            }
            NoteEditor(model: model, focused: !(model.data.showHeader && note.isEmpty))
                .overlay(alignment: .topLeading) {
                    if note.body.isEmpty {
                        Text("Write a note. Type “- ” or press ⇧⌘L for a checklist item.")
                            .font(.system(size: note.fontSize))
                            .foregroundStyle(.tertiary)
                            .allowsHitTesting(false)
                    }
                }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 6) {
            glassButton("checklist", disabled: false) { model.editor?.toggleChecklist() }
                .help("Checklist (⇧⌘L)")
            Spacer().frame(width: 4)
            glassButton("textformat.size.smaller", disabled: model.note.fontSize <= NotesData.fontSizes.lowerBound) {
                model.changeFontSize(by: -1)
            }
            .help("Smaller text (⌘−)")
            Text("\(Int(model.note.fontSize))")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(minWidth: 18)
            glassButton("textformat.size.larger", disabled: model.note.fontSize >= NotesData.fontSizes.upperBound) {
                model.changeFontSize(by: 1)
            }
            .help("Larger text (⌘+)")
            Spacer()
            HStack(spacing: 5) {
                ForEach(NoteColor.allCases, id: \.self) { color in
                    Circle()
                        .fill(color.color)
                        .frame(width: 12, height: 12)
                        .overlay {
                            if model.note.color == color {
                                Circle().strokeBorder(.primary, lineWidth: 1.5).padding(-3)
                            }
                        }
                        .contentShape(.rect.inset(by: -2))
                        .onTapGesture { model.setColor(color) }
                }
            }
            .padding(.trailing, 4)
        }
    }

    private var notesList: some View {
        List {
            ForEach(model.data.notes) { note in
                noteRow(note)
                    .contentShape(.rect)
                    .onTapGesture { model.open(note.id) }
                    .contextMenu {
                        Button("Delete", role: .destructive) { model.delete(note.id) }
                    }
            }
            .onMove { model.move(from: $0, to: $1) }
            if !model.data.deleted.isEmpty {
                Section("Recently Deleted") {
                    ForEach(model.data.deleted) { item in
                        HStack {
                            Text(item.note.displayTitle)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Button("Restore") { model.restore(item.id) }
                                .buttonStyle(.glass)
                                .controlSize(.small)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func noteRow(_ note: Note) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(note.color.color)
                .frame(width: 9, height: 9)
            Text(note.displayTitle)
                .font(.system(size: 13, weight: note.id == model.note.id ? .semibold : .regular))
                .lineLimit(1)
            Spacer()
            ForEach(model.data.slots(showing: note.id), id: \.self) { slot in
                Image(systemName: "\(slot + 1).square")
                    .foregroundStyle(.secondary)
                    .help("Shown on widget Glass Notes \(slot + 1)")
            }
            if note.openItemCount > 0 {
                Text("\(note.openItemCount)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 12))
        .padding(.vertical, 3)
    }

    private var deleteBar: some View {
        HStack {
            Text("Delete this note?")
                .font(.system(size: 13, weight: .medium))
            Spacer()
            Button("Cancel") { model.confirmingDelete = false }
                .buttonStyle(.glass)
            Button("Delete", role: .destructive) {
                model.deleteCurrent()
            }
            .buttonStyle(.glassProminent)
            .tint(.red)
        }
    }

    private func glassButton(_ symbol: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 16, height: 16)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .disabled(disabled)
    }
}
