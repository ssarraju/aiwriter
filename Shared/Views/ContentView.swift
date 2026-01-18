import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var appState: AppState
    @Query(sort: \Note.modifiedAt, order: .reverse) private var notes: [Note]

    @State private var selectedNote: Note?
    @State private var showQuickSwitcher = false
    @State private var showSettings = false
    @State private var chatInputText = ""

    var body: some View {
        ZStack {
            // Main editor area with chat input
            VStack(spacing: 0) {
                if let note = selectedNote {
                    NoteEditorView(note: note)
                        .id(note.id)
                } else {
                    EmptyEditorView(onNewNote: createNote)
                }

                Spacer(minLength: 0)

                // Chat input bar
                if selectedNote != nil {
                    ChatInputView(text: $chatInputText) { submittedText in
                        appendTextToNote(submittedText)
                    }
                }

                // Bottom shortcut bar
                ShortcutBar(
                    onQuickSwitcher: { showQuickSwitcher = true },
                    onNewNote: createNote,
                    onSettings: { showSettings = true }
                )
            }
            .background(Theme.editorBackground)

            // Quick switcher overlay
            if showQuickSwitcher {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture {
                        showQuickSwitcher = false
                    }

                QuickSwitcher(
                    isPresented: $showQuickSwitcher,
                    selectedNote: $selectedNote,
                    onCreateNew: createNote
                )
            }
        }
        .onAppear {
            // Auto-select most recent note on launch
            if selectedNote == nil, let firstNote = notes.first {
                selectedNote = firstNote
            }
        }
        #if os(macOS)
        .onReceive(NotificationCenter.default.publisher(for: .showQuickSwitcher)) { _ in
            showQuickSwitcher = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .newNote)) { _ in
            createNote()
        }
        #endif
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .frame(minWidth: 450, minHeight: 400)
        }
    }

    private func createNote() {
        let note = Note()
        modelContext.insert(note)
        selectedNote = note
        showQuickSwitcher = false
    }

    private func appendTextToNote(_ text: String) {
        guard let note = selectedNote else { return }

        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        // Add paragraph with proper spacing
        if note.content.isEmpty {
            note.content = trimmedText
        } else {
            let existingContent = note.content.trimmingCharacters(in: .whitespacesAndNewlines)
            note.content = existingContent + "\n\n" + trimmedText
        }

        // Touch the note to update modified date
        note.touch()
    }
}

struct EmptyEditorView: View {
    let onNewNote: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 48, weight: .thin))
                .foregroundStyle(Theme.tertiaryText)

            Text("No Note Selected")
                .font(Theme.titleFont)
                .foregroundStyle(Theme.secondaryText)

            Text("Press ⌘P to find notes or ⌘N to create one")
                .font(Theme.captionFont)
                .foregroundStyle(Theme.tertiaryText)

            Button(action: onNewNote) {
                Text("Create Note")
                    .font(Theme.bodyFont)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Theme.accent)
            .foregroundStyle(.white)
            .cornerRadius(8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.editorBackground)
    }
}
