import SwiftUI

@MainActor
class AppState: ObservableObject {
    @Published var isAIEnabled: Bool = true
    @Published var showSuggestions: Bool = true
    @Published var autoCorrect: Bool = true

    // AI suggestion settings
    @Published var suggestionDelay: Double = 0.5 // seconds
    @Published var maxSuggestions: Int = 3
}
