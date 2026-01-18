import SwiftUI
import SwiftData

struct SidebarView: View {
    let tags: [Tag]
    @Binding var selectedTag: Tag?
    let allNotesCount: Int

    @Environment(\.modelContext) private var modelContext
    @State private var isAddingTag = false
    @State private var newTagName = ""

    var body: some View {
        VStack(spacing: 0) {
            // App title area
            HStack {
                Text("Writer")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)

            Divider()
                .opacity(0.5)

            // Main sections
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    // All Notes
                    SidebarItem(
                        icon: "doc.text",
                        title: "Notes",
                        count: allNotesCount,
                        isSelected: selectedTag == nil
                    ) {
                        selectedTag = nil
                    }

                    Divider()
                        .padding(.vertical, 8)
                        .opacity(0.5)

                    // Tags header
                    HStack {
                        Text("Tags")
                            .font(Theme.captionFont)
                            .foregroundStyle(Theme.tertiaryText)
                            .textCase(.uppercase)
                        Spacer()
                        Button(action: { isAddingTag = true }) {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Theme.tertiaryText)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 4)

                    // Tag list
                    ForEach(tags) { tag in
                        SidebarItem(
                            icon: "number",
                            title: tag.name,
                            count: tag.notes.count,
                            isSelected: selectedTag == tag,
                            accentColor: tag.displayColor
                        ) {
                            selectedTag = tag
                        }
                    }
                }
                .padding(.top, 8)
            }

            Spacer()
        }
        .background(Theme.sidebarBackground)
        .sheet(isPresented: $isAddingTag) {
            AddTagSheet(isPresented: $isAddingTag) { name in
                let tag = Tag(name: name)
                modelContext.insert(tag)
            }
        }
    }
}

struct SidebarItem: View {
    let icon: String
    let title: String
    let count: Int
    let isSelected: Bool
    var accentColor: Color = Theme.accent
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isSelected ? accentColor : Theme.secondaryText)
                    .frame(width: 18)

                Text(title)
                    .font(Theme.bodyFont)
                    .foregroundStyle(isSelected ? Theme.primaryText : Theme.secondaryText)
                    .lineLimit(1)

                Spacer()

                if count > 0 {
                    Text("\(count)")
                        .font(Theme.captionFont)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, Theme.sidebarItemPadding)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Theme.selectedBackground : (isHovered ? Theme.hoverBackground : Color.clear))
            )
            .padding(.horizontal, 8)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

struct AddTagSheet: View {
    @Binding var isPresented: Bool
    let onCreate: (String) -> Void
    @State private var tagName = ""

    var body: some View {
        VStack(spacing: 16) {
            Text("New Tag")
                .font(Theme.titleFont)

            TextField("Tag name", text: $tagName)
                .textFieldStyle(.roundedBorder)

            HStack {
                Button("Cancel") {
                    isPresented = false
                }
                .buttonStyle(.plain)

                Spacer()

                Button("Create") {
                    if !tagName.isEmpty {
                        onCreate(tagName)
                        isPresented = false
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .disabled(tagName.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 280)
    }
}
