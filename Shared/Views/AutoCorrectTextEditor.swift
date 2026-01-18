import SwiftUI

#if os(macOS)
// MARK: - macOS AutoCorrect Text Editor

struct AutoCorrectTextEditor: NSViewRepresentable {
    @Binding var text: String
    let font: NSFont
    let textColor: NSColor
    let lineSpacing: CGFloat
    let corrections: [InlineCorrection]
    let onCorrectionsApplied: ([InlineCorrection]) -> Void
    var shouldFocus: Bool = false
    var aiService: AIService?

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        let textView = AutoCorrectNSTextView()

        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false // We handle this
        textView.isContinuousSpellCheckingEnabled = false
        textView.backgroundColor = .clear
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 0, height: 0)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: scrollView.contentSize.width, height: .greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true

        scrollView.documentView = textView
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        context.coordinator.textView = textView
        textView.aiService = aiService
        textView.onTextChange = { newText in
            context.coordinator.parent.text = newText
        }

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? AutoCorrectNSTextView else { return }

        // Update text if changed externally
        if textView.string != text && !context.coordinator.isUpdating {
            context.coordinator.isUpdating = true
            let selectedRange = textView.selectedRange()
            textView.string = text
            textView.setSelectedRange(selectedRange)
            context.coordinator.isUpdating = false
        }

        // Apply styling
        applyDefaultStyling(to: textView)

        // Process corrections
        context.coordinator.processCorrections(corrections, onApplied: onCorrectionsApplied)

        // Handle focus request
        if shouldFocus && !context.coordinator.hasFocused {
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
                context.coordinator.hasFocused = true
            }
        }
    }

    private func applyDefaultStyling(to textView: NSTextView) {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = lineSpacing

        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: textColor,
            .paragraphStyle: paragraphStyle
        ]

        textView.typingAttributes = attributes

        // Apply to existing text without removing underlines
        if let textStorage = textView.textStorage {
            let fullRange = NSRange(location: 0, length: textStorage.length)
            textStorage.addAttributes(attributes, range: fullRange)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: AutoCorrectTextEditor
        var textView: AutoCorrectNSTextView?
        var isUpdating = false
        var hasFocused = false
        private var appliedCorrectionIDs = Set<UUID>()
        private var underlinedRanges: [NSRange] = []

        init(_ parent: AutoCorrectTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard !isUpdating, let textView = notification.object as? NSTextView else { return }
            isUpdating = true
            parent.text = textView.string
            isUpdating = false
        }

        func processCorrections(_ corrections: [InlineCorrection], onApplied: ([InlineCorrection]) -> Void) {
            guard let textView = textView else { return }

            // Clear old underlines
            clearUnderlines()

            var appliedCorrections: [InlineCorrection] = []
            var suggestedCorrections: [InlineCorrection] = []

            for correction in corrections {
                if appliedCorrectionIDs.contains(correction.id) { continue }

                if correction.shouldAutoCorrect {
                    // Auto-correct with flash
                    if applyCorrection(correction) {
                        appliedCorrections.append(correction)
                        appliedCorrectionIDs.insert(correction.id)
                        showCorrectionFlash(at: correction.range, text: correction.replacement)
                    }
                } else {
                    // Show underline for suggestion
                    suggestedCorrections.append(correction)
                    addUnderline(at: correction.range, correction: correction)
                }
            }

            if !appliedCorrections.isEmpty {
                onApplied(appliedCorrections)
            }

            textView.pendingCorrections = suggestedCorrections
        }

        private func applyCorrection(_ correction: InlineCorrection) -> Bool {
            guard let textView = textView,
                  let textStorage = textView.textStorage else { return false }

            let currentText = textView.string
            guard correction.range.location + correction.range.length <= currentText.count else { return false }

            // Verify the original text is still there
            let startIndex = currentText.index(currentText.startIndex, offsetBy: correction.range.location)
            let endIndex = currentText.index(startIndex, offsetBy: correction.range.length)
            let currentWord = String(currentText[startIndex..<endIndex])

            guard currentWord.lowercased() == correction.original.lowercased() else { return false }

            isUpdating = true
            textStorage.replaceCharacters(in: correction.range, with: correction.replacement)
            parent.text = textView.string
            isUpdating = false

            return true
        }

        private func showCorrectionFlash(at range: NSRange, text: String) {
            guard let textView = textView,
                  let layoutManager = textView.layoutManager,
                  let textContainer = textView.textContainer else { return }

            // Calculate the new range after replacement
            let newRange = NSRange(location: range.location, length: text.count)
            guard newRange.location + newRange.length <= textView.string.count else { return }

            // Get the rect for the corrected text
            var glyphRange = NSRange()
            layoutManager.characterRange(forGlyphRange: newRange, actualGlyphRange: &glyphRange)
            let rect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)

            // Create flash view
            let flashView = NSView(frame: rect.offsetBy(dx: textView.textContainerInset.width, dy: textView.textContainerInset.height))
            flashView.wantsLayer = true
            flashView.layer?.backgroundColor = NSColor.systemGreen.withAlphaComponent(0.3).cgColor
            flashView.layer?.cornerRadius = 3
            textView.addSubview(flashView)

            // Animate flash
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.5
                flashView.animator().alphaValue = 0
            }, completionHandler: {
                flashView.removeFromSuperview()
            })
        }

        private func clearUnderlines() {
            guard let textView = textView,
                  let textStorage = textView.textStorage else { return }

            let fullRange = NSRange(location: 0, length: textStorage.length)
            textStorage.removeAttribute(.underlineStyle, range: fullRange)
            textStorage.removeAttribute(.underlineColor, range: fullRange)
            underlinedRanges.removeAll()
        }

        private func addUnderline(at range: NSRange, correction: InlineCorrection) {
            guard let textView = textView,
                  let textStorage = textView.textStorage,
                  range.location + range.length <= textStorage.length else { return }

            textStorage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: range)
            textStorage.addAttribute(.underlineColor, value: NSColor.orange, range: range)
            underlinedRanges.append(range)
        }
    }
}

// MARK: - Custom NSTextView with Click Handling

class AutoCorrectNSTextView: NSTextView {
    var pendingCorrections: [InlineCorrection] = []
    var aiService: AIService?
    var onTextChange: ((String) -> Void)?
    private var popover: NSPopover?
    private var selectionPopover: NSPopover?
    private var selectionObserver: Any?

    convenience init() {
        self.init(frame: .zero)
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupSelectionObserver()
    }

    override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: container)
        setupSelectionObserver()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupSelectionObserver()
    }

    private func setupSelectionObserver() {
        selectionObserver = NotificationCenter.default.addObserver(
            forName: NSTextView.didChangeSelectionNotification,
            object: self,
            queue: .main
        ) { [weak self] _ in
            self?.handleSelectionChange()
        }
    }

    deinit {
        if let observer = selectionObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private func handleSelectionChange() {
        let selectedRange = selectedRange()

        // Dismiss existing selection popover
        selectionPopover?.close()
        selectionPopover = nil

        // Only show for meaningful selections (more than 2 characters)
        guard selectedRange.length > 2 else { return }

        let selectedText = (string as NSString).substring(with: selectedRange)
        guard !selectedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        // Small delay to avoid showing during active selection
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self = self else { return }
            // Verify selection is still the same
            let currentRange = self.selectedRange()
            if currentRange.location == selectedRange.location && currentRange.length == selectedRange.length {
                self.showSelectionPopover(for: selectedText, range: selectedRange)
            }
        }
    }

    private func showSelectionPopover(for text: String, range: NSRange) {
        guard let aiService = aiService else { return }

        selectionPopover?.close()

        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView:
            SelectionActionsPopover(
                selectedText: text,
                aiService: aiService,
                onReplace: { [weak self] newText in
                    self?.replaceSelection(with: newText, range: range)
                    self?.selectionPopover?.close()
                    self?.selectionPopover = nil
                },
                onDismiss: { [weak self] in
                    self?.selectionPopover?.close()
                    self?.selectionPopover = nil
                }
            )
        )

        // Get rect for selection
        guard let layoutManager = layoutManager, let textContainer = textContainer else { return }

        var glyphRange = NSRange()
        layoutManager.characterRange(forGlyphRange: range, actualGlyphRange: &glyphRange)
        var rect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
        rect = rect.offsetBy(dx: textContainerInset.width, dy: textContainerInset.height)

        popover.show(relativeTo: rect, of: self, preferredEdge: .maxY)
        self.selectionPopover = popover
    }

    private func replaceSelection(with newText: String, range: NSRange) {
        guard let textStorage = textStorage else { return }

        // Verify range is still valid
        guard range.location + range.length <= textStorage.length else { return }

        textStorage.replaceCharacters(in: range, with: newText)
        onTextChange?(string)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let characterIndex = characterIndexForInsertion(at: point)

        // Dismiss selection popover on click
        selectionPopover?.close()
        selectionPopover = nil

        // Check if clicked on an underlined word
        if let correction = correctionAt(characterIndex: characterIndex) {
            showSuggestionPopover(for: correction, at: point)
            return
        }

        dismissPopover()
        super.mouseDown(with: event)
    }

    private func correctionAt(characterIndex: Int) -> InlineCorrection? {
        for correction in pendingCorrections {
            if characterIndex >= correction.range.location &&
               characterIndex < correction.range.location + correction.range.length {
                return correction
            }
        }
        return nil
    }

    private func showSuggestionPopover(for correction: InlineCorrection, at point: NSPoint) {
        dismissPopover()

        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView:
            SuggestionPopoverContent(
                original: correction.original,
                suggestion: correction.replacement,
                onAccept: { [weak self] in
                    self?.applyCorrection(correction)
                    self?.dismissPopover()
                },
                onDismiss: { [weak self] in
                    self?.dismissCorrection(correction)
                    self?.dismissPopover()
                }
            )
        )

        // Get rect for the word
        guard let layoutManager = layoutManager,
              let textContainer = textContainer else { return }

        var glyphRange = NSRange()
        layoutManager.characterRange(forGlyphRange: correction.range, actualGlyphRange: &glyphRange)
        var rect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
        rect = rect.offsetBy(dx: textContainerInset.width, dy: textContainerInset.height)

        popover.show(relativeTo: rect, of: self, preferredEdge: .maxY)
        self.popover = popover
    }

    private func applyCorrection(_ correction: InlineCorrection) {
        guard let textStorage = textStorage,
              correction.range.location + correction.range.length <= textStorage.length else { return }

        // Verify original text
        let currentText = string
        let startIndex = currentText.index(currentText.startIndex, offsetBy: correction.range.location)
        let endIndex = currentText.index(startIndex, offsetBy: correction.range.length)
        let currentWord = String(currentText[startIndex..<endIndex])

        guard currentWord.lowercased() == correction.original.lowercased() else { return }

        textStorage.replaceCharacters(in: correction.range, with: correction.replacement)

        // Remove from pending
        pendingCorrections.removeAll { $0.id == correction.id }

        // Clear underline
        let newRange = NSRange(location: correction.range.location, length: correction.replacement.count)
        if newRange.location + newRange.length <= textStorage.length {
            textStorage.removeAttribute(.underlineStyle, range: newRange)
            textStorage.removeAttribute(.underlineColor, range: newRange)
        }
    }

    private func dismissCorrection(_ correction: InlineCorrection) {
        guard let textStorage = textStorage,
              correction.range.location + correction.range.length <= textStorage.length else { return }

        // Remove underline
        textStorage.removeAttribute(.underlineStyle, range: correction.range)
        textStorage.removeAttribute(.underlineColor, range: correction.range)

        // Remove from pending
        pendingCorrections.removeAll { $0.id == correction.id }
    }

    private func dismissPopover() {
        popover?.close()
        popover = nil
    }
}

// MARK: - Suggestion Popover Content

struct SuggestionPopoverContent: View {
    let original: String
    let suggestion: String
    let onAccept: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(original)
                    .strikethrough()
                    .foregroundStyle(.secondary)

                Image(systemName: "arrow.right")
                    .foregroundStyle(.secondary)
                    .font(.caption)

                Text(suggestion)
                    .foregroundStyle(.primary)
                    .fontWeight(.medium)
            }
            .font(.system(size: 13))

            HStack(spacing: 8) {
                Button(action: onAccept) {
                    Label("Fix", systemImage: "checkmark")
                        .font(.caption)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .controlSize(.small)

                Button(action: onDismiss) {
                    Label("Ignore", systemImage: "xmark")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(12)
    }
}

// MARK: - Selection Actions Popover

struct SelectionActionsPopover: View {
    let selectedText: String
    let aiService: AIService
    let onReplace: (String) -> Void
    let onDismiss: () -> Void

    @State private var isLoading = true
    @State private var rewrittenText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header
            HStack {
                Image(systemName: "sparkles")
                    .font(.system(size: 11))
                    .foregroundStyle(.blue)

                Text("Rewrite")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)

                Spacer()

                if isLoading {
                    ProgressView()
                        .scaleEffect(0.6)
                }

                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            if isLoading {
                // Loading state
                HStack {
                    Spacer()
                    Text("Generating...")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    Spacer()
                }
                .padding(.vertical, 12)
            } else if let rewritten = rewrittenText, rewritten != selectedText {
                // Show rewritten text
                VStack(alignment: .leading, spacing: 8) {
                    Text(rewritten)
                        .font(.system(size: 13))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 8) {
                        Button(action: { onReplace(rewritten) }) {
                            Label("Replace", systemImage: "checkmark")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)
                        .controlSize(.small)

                        Button(action: onDismiss) {
                            Text("Cancel")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            } else {
                // No changes
                Text("No improvements suggested")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
        }
        .padding(12)
        .frame(width: 300)
        .onAppear {
            generateRewrite()
        }
    }

    private func generateRewrite() {
        Task {
            let result = await aiService.rewriteSelection(selectedText, style: .rewrite)
            await MainActor.run {
                rewrittenText = result
                isLoading = false
            }
        }
    }
}

#else
// MARK: - iOS Fallback (simplified)

struct AutoCorrectTextEditor: View {
    @Binding var text: String
    let font: Font
    let textColor: Color
    let lineSpacing: CGFloat
    let corrections: [InlineCorrection]
    let onCorrectionsApplied: ([InlineCorrection]) -> Void

    var body: some View {
        TextEditor(text: $text)
            .font(font)
            .foregroundStyle(textColor)
            .lineSpacing(lineSpacing)
    }
}
#endif
