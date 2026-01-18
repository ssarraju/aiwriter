import SwiftUI
import SwiftData

struct QuickSwitcher: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Note.modifiedAt, order: .reverse) private var notes: [Note]
    @Binding var isPresented: Bool
    @Binding var selectedNote: Note?
    let onCreateNew: () -> Void

    @State private var searchText = ""
    @State private var selectedIndex = 0

    @FocusState private var isSearchFocused: Bool

    private var filteredNotes: [Note] {
        if searchText.isEmpty {
            return Array(notes.prefix(10))
        }
        let lowercased = searchText.lowercased()
        return notes.filter { note in
            note.title.lowercased().contains(lowercased) ||
            note.content.lowercased().contains(lowercased)
        }.prefix(10).map { $0 }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search field
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 16))

                TextField("Search notes or type to create new...", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16))
                    .focused($isSearchFocused)
                    .onSubmit {
                        handleSubmit()
                    }

                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Text("⌘P")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.quaternary)
                    .cornerRadius(4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            // Results list
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        // Create new option
                        if !searchText.isEmpty {
                            QuickSwitcherRow(
                                icon: "plus.circle.fill",
                                iconColor: .green,
                                title: "Create \"\(searchText)\"",
                                subtitle: "New note",
                                isSelected: selectedIndex == 0
                            )
                            .id(-1)
                            .onTapGesture {
                                createNewNote(withTitle: searchText)
                            }
                        }

                        // Notes list
                        ForEach(Array(filteredNotes.enumerated()), id: \.element.id) { index, note in
                            let adjustedIndex = searchText.isEmpty ? index : index + 1
                            QuickSwitcherRow(
                                icon: "doc.text",
                                iconColor: .secondary,
                                title: note.displayTitle,
                                subtitle: formatDate(note.modifiedAt),
                                isSelected: selectedIndex == adjustedIndex
                            )
                            .id(note.id)
                            .onTapGesture {
                                selectNote(note)
                            }
                        }

                        if filteredNotes.isEmpty && searchText.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "doc.text")
                                    .font(.largeTitle)
                                    .foregroundStyle(.tertiary)
                                Text("No notes yet")
                                    .foregroundStyle(.secondary)
                                Text("Start typing to create one")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                        }
                    }
                    .padding(.vertical, 8)
                }
                .onChange(of: selectedIndex) { _, newIndex in
                    if searchText.isEmpty {
                        if let note = filteredNotes[safe: newIndex] {
                            proxy.scrollTo(note.id, anchor: .center)
                        }
                    } else {
                        if newIndex == 0 {
                            proxy.scrollTo(-1, anchor: .center)
                        } else if let note = filteredNotes[safe: newIndex - 1] {
                            proxy.scrollTo(note.id, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(width: 500, height: 400)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.2), radius: 20, y: 10)
        .onAppear {
            isSearchFocused = true
            selectedIndex = 0
        }
        .onChange(of: searchText) { _, _ in
            selectedIndex = 0
        }
        .onKeyPress(.upArrow) {
            moveSelection(by: -1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            moveSelection(by: 1)
            return .handled
        }
        .onKeyPress(.escape) {
            isPresented = false
            return .handled
        }
    }

    private func moveSelection(by delta: Int) {
        let maxIndex = searchText.isEmpty ? filteredNotes.count - 1 : filteredNotes.count
        selectedIndex = max(0, min(maxIndex, selectedIndex + delta))
    }

    private func handleSubmit() {
        if searchText.isEmpty {
            // Select current note
            if let note = filteredNotes[safe: selectedIndex] {
                selectNote(note)
            }
        } else if selectedIndex == 0 {
            // Create new note
            createNewNote(withTitle: searchText)
        } else {
            // Select note from filtered list
            if let note = filteredNotes[safe: selectedIndex - 1] {
                selectNote(note)
            }
        }
    }

    private func selectNote(_ note: Note) {
        selectedNote = note
        isPresented = false
    }

    private func createNewNote(withTitle title: String) {
        let newNote = Note(title: title, content: "")
        modelContext.insert(newNote)
        selectedNote = newNote
        isPresented = false
    }

    private func formatDate(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            return date.formatted(date: .abbreviated, time: .omitted)
        }
    }
}

struct QuickSwitcherRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(iconColor)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isSelected {
                Text("↵")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor.opacity(0.15) : Color.clear)
        .contentShape(Rectangle())
    }
}

// Safe array access
extension Array {
    subscript(safe index: Int) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}
