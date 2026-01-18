import SwiftUI

struct NotesListView: View {
    let notes: [Note]
    @Binding var selectedNote: Note?
    @Binding var searchText: String
    let onNewNote: () -> Void
    let onDelete: (Note) -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Search bar
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.tertiaryText)

                TextField("Search", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(Theme.bodyFont)

                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.tertiaryText)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.hoverBackground)
            .cornerRadius(8)
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 8)

            // New note button
            Button(action: onNewNote) {
                HStack {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 13, weight: .medium))
                    Text("New Note")
                        .font(Theme.bodyFont)
                    Spacer()
                }
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)

            Divider()
                .opacity(0.5)

            // Notes list
            if notes.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(notes) { note in
                            NoteRowView(
                                note: note,
                                isSelected: selectedNote == note
                            ) {
                                selectedNote = note
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    onDelete(note)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .background(Theme.listBackground)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "note.text")
                .font(.system(size: 36, weight: .thin))
                .foregroundStyle(Theme.tertiaryText)
            Text("No Notes")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.secondaryText)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

struct NoteRowView: View {
    let note: Note
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered = false

    private var formattedDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: note.modifiedAt, relativeTo: Date())
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                // Title
                Text(note.displayTitle)
                    .font(Theme.titleFont)
                    .foregroundStyle(Theme.primaryText)
                    .lineLimit(1)

                // Preview + date
                HStack(spacing: 0) {
                    Text(formattedDate)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.tertiaryText)

                    Text("  ")

                    Text(note.preview)
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.notePreview)
                        .lineLimit(1)
                }

                // Tags
                if !note.tags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(note.tags.prefix(3)) { tag in
                            Text("#\(tag.name)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(tag.displayColor)
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, Theme.listItemPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Theme.selectedBackground : (isHovered ? Theme.hoverBackground : Color.clear))
            )
            .padding(.horizontal, 8)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
