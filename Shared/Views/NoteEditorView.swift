import SwiftUI

struct NoteEditorView: View {
    @Bindable var note: Note
    @EnvironmentObject var appState: AppState
    @StateObject private var aiService = AIService()

    @FocusState private var isTitleFocused: Bool
    @FocusState private var isContentFocused: Bool

    @State private var titleGenerationTask: Task<Void, Never>?
    @State private var generatedTitleForNoteID: UUID?
    @State private var shouldFocusContent = false
    @State private var newParagraphID: UUID?

    private var formattedDate: String {
        note.modifiedAt.formatted(date: .abbreviated, time: .shortened)
    }

    private var shouldGenerateTitle: Bool {
        let titleIsEmpty = note.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasContent = note.content.trimmingCharacters(in: .whitespacesAndNewlines).count >= 20
        let notAlreadyGenerated = generatedTitleForNoteID != note.id
        // Title generation works even without AI enabled (uses local fallback)
        return titleIsEmpty && hasContent && notAlreadyGenerated
    }

    var body: some View {
        editorPane
            .background(Theme.editorBackground)
            .onChange(of: note.content) { _, newValue in
                note.touch()
                if appState.isAIEnabled {
                    aiService.analyzeText(newValue)
                }

                // Auto-generate title if empty
                if shouldGenerateTitle {
                    generateTitleFromContent()
                }
            }
            .onChange(of: note.id) { _, _ in
                // Reset when switching notes
                titleGenerationTask?.cancel()
                generatedTitleForNoteID = nil

                // Focus content area for new notes
                let isNewNote = note.title.isEmpty && note.content.isEmpty
                shouldFocusContent = isNewNote
            }
            .onAppear {
                // Focus content area if this is a new note on initial appear
                let isNewNote = note.title.isEmpty && note.content.isEmpty
                shouldFocusContent = isNewNote
            }
            .onDisappear {
                titleGenerationTask?.cancel()
            }
    }

    private func generateTitleFromContent() {
        titleGenerationTask?.cancel()

        let currentNoteID = note.id
        let currentContent = note.content

        titleGenerationTask = Task {
            // Debounce - wait for user to pause typing
            try? await Task.sleep(for: .seconds(1.0))

            guard !Task.isCancelled else { return }

            // Double-check conditions
            let titleStillEmpty = await MainActor.run { note.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            guard titleStillEmpty else { return }

            if let generatedTitle = await aiService.generateTitle(from: currentContent) {
                guard !Task.isCancelled else { return }

                await MainActor.run {
                    // Only set if title is still empty and same note
                    if note.id == currentNoteID && note.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        note.title = generatedTitle
                        generatedTitleForNoteID = currentNoteID
                    }
                }
            }
        }
    }

    private var editorPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Title
                TextField("Title", text: $note.title, axis: .vertical)
                    .font(Theme.editorTitleFont)
                    .foregroundStyle(Theme.primaryText)
                    .textFieldStyle(.plain)
                    .focused($isTitleFocused)
                    .lineLimit(1...3)
                    .onSubmit {
                        isContentFocused = true
                    }

                // Metadata bar
                HStack(spacing: 16) {
                    Label(formattedDate, systemImage: "clock")
                    Label("\(note.wordCount) words", systemImage: "text.word.spacing")

                    if !note.tags.isEmpty {
                        HStack(spacing: 4) {
                            ForEach(note.tags) { tag in
                                Text("#\(tag.name)")
                                    .foregroundStyle(tag.displayColor)
                            }
                        }
                    }

                    Spacer()

                    if appState.isAIEnabled {
                        HStack(spacing: 4) {
                            if aiService.availability.isAvailable {
                                Label("On-device AI", systemImage: "sparkles")
                                    .foregroundStyle(Theme.accent)
                            } else {
                                Label("Autocorrect", systemImage: "textformat.abc")
                                    .foregroundStyle(Theme.accent)
                            }
                            if aiService.isAnalyzing {
                                ProgressView()
                                    .scaleEffect(0.6)
                            }
                        }
                    }
                }
                .font(Theme.captionFont)
                .foregroundStyle(Theme.tertiaryText)
                .padding(.top, 8)
                .padding(.bottom, 24)

                // Content with inline autocorrect
                #if os(macOS)
                AutoCorrectTextEditor(
                    text: $note.content,
                    font: editorFont,
                    textColor: .labelColor,
                    lineSpacing: Theme.lineSpacing,
                    corrections: appState.isAIEnabled ? aiService.inlineCorrections : [],
                    onCorrectionsApplied: { corrections in
                        for correction in corrections {
                            aiService.markCorrectionApplied(correction)
                        }
                    },
                    shouldFocus: shouldFocusContent,
                    aiService: aiService
                )
                .frame(minHeight: 400)
                #else
                TextEditor(text: $note.content)
                    .font(Theme.editorBodyFont)
                    .foregroundStyle(Theme.primaryText)
                    .scrollContentBackground(.hidden)
                    .focused($isContentFocused)
                    .lineSpacing(Theme.lineSpacing)
                    .frame(minHeight: 400)
                #endif
            }
            .padding(.horizontal, Theme.editorPadding)
            .padding(.top, 32)
            .padding(.bottom, 100)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    #if os(macOS)
    private var editorFont: NSFont {
        if Theme.isCustomFontAvailable {
            return NSFont(name: "Literata", size: 17) ?? NSFont.systemFont(ofSize: 17)
        }
        return NSFont.systemFont(ofSize: 17, weight: .regular)
    }
    #endif

    /// Appends a new paragraph to the note content
    func appendParagraph(_ text: String) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        // Add paragraph with proper spacing
        if note.content.isEmpty {
            note.content = trimmedText
        } else {
            // Ensure there's a double newline for paragraph separation
            let existingContent = note.content.trimmingCharacters(in: .whitespacesAndNewlines)
            note.content = existingContent + "\n\n" + trimmedText
        }

        // Mark for animation
        newParagraphID = UUID()

        // Touch the note to update modified date
        note.touch()

        // Trigger AI analysis if enabled
        if appState.isAIEnabled {
            aiService.analyzeText(note.content)
        }

        // Auto-generate title if needed
        if shouldGenerateTitle {
            generateTitleFromContent()
        }
    }
}

// MARK: - Markdown Formatting Helpers

extension NoteEditorView {
    func toggleBold() {
        // TODO: Implement markdown bold toggle
    }

    func toggleItalic() {
        // TODO: Implement markdown italic toggle
    }

    func insertHeading() {
        note.content = "# " + note.content
    }
}
