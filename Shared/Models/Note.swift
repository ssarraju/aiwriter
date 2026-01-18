import SwiftUI
import SwiftData

@Model
final class Note {
    var id: UUID
    var title: String
    var content: String
    var createdAt: Date
    var modifiedAt: Date
    var isPinned: Bool
    var isArchived: Bool

    @Relationship(inverse: \Tag.notes)
    var tags: [Tag]

    init(
        title: String = "",
        content: String = ""
    ) {
        self.id = UUID()
        self.title = title
        self.content = content
        self.createdAt = Date()
        self.modifiedAt = Date()
        self.isPinned = false
        self.isArchived = false
        self.tags = []
    }

    var preview: String {
        let text = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            return "No additional text"
        }
        let lines = text.components(separatedBy: .newlines)
        let previewText = lines.prefix(2).joined(separator: " ")
        return String(previewText.prefix(100))
    }

    var displayTitle: String {
        if title.isEmpty {
            let firstLine = content.components(separatedBy: .newlines).first ?? ""
            return firstLine.isEmpty ? "New Note" : String(firstLine.prefix(50))
        }
        return title
    }

    var wordCount: Int {
        content.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }

    func touch() {
        modifiedAt = Date()
    }
}

@Model
final class Tag {
    var id: UUID
    var name: String
    var color: String
    var notes: [Note]

    init(name: String, color: String = "red") {
        self.id = UUID()
        self.name = name
        self.color = color
        self.notes = []
    }

    var displayColor: Color {
        switch color {
        case "red": return Theme.accent
        case "orange": return .orange
        case "yellow": return .yellow
        case "green": return .green
        case "blue": return .blue
        case "purple": return .purple
        default: return Theme.accent
        }
    }
}
