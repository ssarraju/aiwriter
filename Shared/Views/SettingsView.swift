import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var aiService = AIService()

    var body: some View {
        TabView {
            generalSettings
                .tabItem {
                    Label("General", systemImage: "gear")
                }

            aiSettings
                .tabItem {
                    Label("AI", systemImage: "sparkles")
                }
        }
        .frame(width: 450, height: 280)
    }

    private var generalSettings: some View {
        Form {
            Section("Editor") {
                Toggle("Show word count", isOn: .constant(true))
                Toggle("Show character count", isOn: .constant(true))
            }

            Section("Typography") {
                HStack {
                    Text("Editor Font")
                    Spacer()
                    if Theme.isCustomFontAvailable {
                        Text("Literata")
                            .foregroundStyle(.secondary)
                    } else {
                        Text("System Serif")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private var aiSettings: some View {
        Form {
            Section("AI Status") {
                HStack {
                    Image(systemName: aiService.availability.statusIcon)
                        .foregroundStyle(aiService.availability.isAvailable ? .green : .orange)
                    Text(aiService.availability.statusMessage)
                        .foregroundStyle(aiService.availability.isAvailable ? .primary : .secondary)
                    Spacer()
                    if aiService.availability.isAvailable {
                        Text("On-device")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(.secondary.opacity(0.1))
                            .clipShape(Capsule())
                    }
                }

                if !aiService.availability.isAvailable {
                    Text("Advanced AI features require macOS 26+/iOS 26+, Apple Silicon, and Apple Intelligence enabled. Basic autocorrect is always available.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Autocorrect") {
                Toggle("Enable autocorrect", isOn: $appState.isAIEnabled)

                HStack {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.secondary)
                    Text("Typos are automatically fixed with a green flash. Uncertain corrections are underlined in orange — click to see suggestions.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}
