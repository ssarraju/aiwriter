import SwiftUI

struct ChatInputView: View {
    @Binding var text: String
    let onSubmit: (String) -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 12) {
            TextField("Write something...", text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .font(Theme.editorBodyFont)
                .lineLimit(1...5)
                .focused($isFocused)
                .onSubmit {
                    submitText()
                }

            Button(action: submitText) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(text.isEmpty ? Theme.tertiaryText : Theme.accent)
            }
            .buttonStyle(.plain)
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: 24)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 2)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .onAppear {
            isFocused = true
        }
    }

    private func submitText() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        onSubmit(trimmed)
        text = ""

        // Re-focus after submission
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            isFocused = true
        }
    }
}

#Preview {
    VStack {
        Spacer()
        ChatInputView(text: .constant("")) { text in
            print("Submitted: \(text)")
        }
    }
    .frame(width: 600, height: 400)
    .background(Theme.editorBackground)
}
