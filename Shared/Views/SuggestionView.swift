import SwiftUI

struct SuggestionView: View {
    let suggestions: [AISuggestion]
    let onAccept: (AISuggestion) -> Void
    let onDismiss: (AISuggestion) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerView

            Divider()

            if suggestions.isEmpty {
                emptyStateView
            } else {
                suggestionList
            }
        }
        .background(.background)
    }

    private var headerView: some View {
        HStack {
            Image(systemName: "sparkles")
                .foregroundStyle(.purple)
            Text("Suggestions")
                .font(.headline)
            Spacer()
        }
        .padding()
    }

    private var emptyStateView: some View {
        VStack(spacing: 8) {
            Image(systemName: "text.badge.checkmark")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("Looking good!")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var suggestionList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(suggestions) { suggestion in
                    SuggestionCard(
                        suggestion: suggestion,
                        onAccept: { onAccept(suggestion) },
                        onDismiss: { onDismiss(suggestion) }
                    )
                }
            }
            .padding()
        }
    }
}

struct SuggestionCard: View {
    let suggestion: AISuggestion
    let onAccept: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Category badge
            HStack {
                Label(suggestion.category.displayName, systemImage: suggestion.category.icon)
                    .font(.caption)
                    .foregroundStyle(suggestion.category.color)
                Spacer()
            }

            // Suggestion content
            Text(suggestion.description)
                .font(.subheadline)
                .foregroundStyle(.primary)

            // Original vs suggested (for replacements)
            if case .replacement(_, let newText) = suggestion.type {
                VStack(alignment: .leading, spacing: 4) {
                    Text(suggestion.originalText)
                        .font(.caption)
                        .strikethrough()
                        .foregroundStyle(.secondary)
                    Text(newText)
                        .font(.caption)
                        .foregroundStyle(.green)
                }
                .padding(8)
                .background(.quaternary)
                .cornerRadius(6)
            }

            // Action buttons
            HStack {
                Button(action: onAccept) {
                    Label("Accept", systemImage: "checkmark")
                        .font(.caption)
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)

                Button(action: onDismiss) {
                    Label("Dismiss", systemImage: "xmark")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(.background)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 2, y: 1)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(.quaternary, lineWidth: 1)
        )
    }
}
