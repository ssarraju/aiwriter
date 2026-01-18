import SwiftUI

struct ShortcutBar: View {
    let onQuickSwitcher: () -> Void
    let onNewNote: () -> Void
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: 24) {
            ShortcutItem(
                icon: "magnifyingglass",
                label: "Find",
                shortcut: "⌘P",
                action: onQuickSwitcher
            )

            ShortcutItem(
                icon: "plus",
                label: "New",
                shortcut: "⌘N",
                action: onNewNote
            )

            Spacer()

            ShortcutItem(
                icon: "gear",
                label: "Settings",
                shortcut: "⌘,",
                action: onSettings
            )
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }
}

struct ShortcutItem: View {
    let icon: String
    let label: String
    let shortcut: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13))

                Text(label)
                    .font(.system(size: 12))

                Text(shortcut)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(.quaternary)
                    .cornerRadius(3)
            }
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }
}
