import SwiftUI

struct AISuggestion: Identifiable, Equatable {
    let id: UUID
    let type: SuggestionType
    let category: SuggestionCategory
    let description: String
    let originalText: String
    let confidence: Double

    init(
        id: UUID = UUID(),
        type: SuggestionType,
        category: SuggestionCategory,
        description: String,
        originalText: String = "",
        confidence: Double = 0.8
    ) {
        self.id = id
        self.type = type
        self.category = category
        self.description = description
        self.originalText = originalText
        self.confidence = confidence
    }

    static func == (lhs: AISuggestion, rhs: AISuggestion) -> Bool {
        lhs.id == rhs.id
    }
}

enum SuggestionType: Equatable {
    case replacement(range: NSRange, newText: String)
    case insertion(position: Int, text: String)
    case style(message: String)
}

enum SuggestionCategory {
    case grammar
    case spelling
    case clarity
    case style
    case wordChoice
    case punctuation

    var displayName: String {
        switch self {
        case .grammar: "Grammar"
        case .spelling: "Spelling"
        case .clarity: "Clarity"
        case .style: "Style"
        case .wordChoice: "Word Choice"
        case .punctuation: "Punctuation"
        }
    }

    var icon: String {
        switch self {
        case .grammar: "textformat"
        case .spelling: "character.textbox"
        case .clarity: "lightbulb"
        case .style: "paintbrush"
        case .wordChoice: "text.word.spacing"
        case .punctuation: "ellipsis"
        }
    }

    var color: Color {
        switch self {
        case .grammar: .orange
        case .spelling: .red
        case .clarity: .blue
        case .style: .purple
        case .wordChoice: .green
        case .punctuation: .gray
        }
    }
}
