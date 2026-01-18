import Foundation

// MARK: - Inline Correction Model

struct InlineCorrection: Identifiable, Equatable {
    let id = UUID()
    let range: NSRange
    let original: String
    let replacement: String
    let confidence: Double // 1.0 = auto-correct, < 1.0 = suggest

    var shouldAutoCorrect: Bool {
        confidence >= 0.95
    }
}

// MARK: - Correction Flash Animation

struct CorrectionFlash: Identifiable {
    let id = UUID()
    let range: NSRange
    let text: String
}
