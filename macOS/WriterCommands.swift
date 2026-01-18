import SwiftUI

struct WriterCommands: Commands {
    var body: some Commands {
        // File menu additions
        CommandGroup(replacing: .newItem) {
            Button("New Note") {
                NotificationCenter.default.post(name: .newNote, object: nil)
            }
            .keyboardShortcut("n", modifiers: [.command])
        }

        CommandGroup(after: .newItem) {
            Button("Quick Switcher") {
                NotificationCenter.default.post(name: .showQuickSwitcher, object: nil)
            }
            .keyboardShortcut("p", modifiers: [.command])
        }

        // AI menu
        CommandMenu("AI") {
            Button("Toggle AI Assistance") {
                NotificationCenter.default.post(name: .toggleAI, object: nil)
            }
            .keyboardShortcut("\\", modifiers: [.command])

            Button("Show Suggestions") {
                NotificationCenter.default.post(name: .showSuggestions, object: nil)
            }
            .keyboardShortcut("s", modifiers: [.command, .shift])

            Divider()

            Button("Accept Current Suggestion") {
                NotificationCenter.default.post(name: .acceptSuggestion, object: nil)
            }
            .keyboardShortcut(.return, modifiers: [.command])

            Button("Dismiss Current Suggestion") {
                NotificationCenter.default.post(name: .dismissSuggestion, object: nil)
            }
            .keyboardShortcut(.escape, modifiers: [])
        }

        // Edit menu additions
        CommandGroup(after: .textEditing) {
            Divider()

            Button("Rewrite Selection...") {
                NotificationCenter.default.post(name: .rewriteSelection, object: nil)
            }
            .keyboardShortcut("r", modifiers: [.command, .option])
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let newNote = Notification.Name("newNote")
    static let showQuickSwitcher = Notification.Name("showQuickSwitcher")
    static let toggleAI = Notification.Name("toggleAI")
    static let showSuggestions = Notification.Name("showSuggestions")
    static let acceptSuggestion = Notification.Name("acceptSuggestion")
    static let dismissSuggestion = Notification.Name("dismissSuggestion")
    static let rewriteSelection = Notification.Name("rewriteSelection")
}
