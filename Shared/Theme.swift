import SwiftUI

enum Theme {
    // MARK: - Colors (Bear-inspired warm palette)

    static var accent: Color {
        Color(red: 0.85, green: 0.35, blue: 0.35) // Bear's signature red
    }

    static var background: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemBackground)
        #endif
    }

    static var sidebarBackground: Color {
        #if os(macOS)
        Color(nsColor: .controlBackgroundColor).opacity(0.5)
        #else
        Color(uiColor: .secondarySystemBackground)
        #endif
    }

    static var listBackground: Color {
        #if os(macOS)
        Color(nsColor: .textBackgroundColor)
        #else
        Color(uiColor: .systemBackground)
        #endif
    }

    static var editorBackground: Color {
        #if os(macOS)
        Color(nsColor: .textBackgroundColor)
        #else
        Color(uiColor: .systemBackground)
        #endif
    }

    static var divider: Color {
        Color.gray.opacity(0.2)
    }

    static var primaryText: Color {
        #if os(macOS)
        Color(nsColor: .labelColor)
        #else
        Color(uiColor: .label)
        #endif
    }

    static var secondaryText: Color {
        #if os(macOS)
        Color(nsColor: .secondaryLabelColor)
        #else
        Color(uiColor: .secondaryLabel)
        #endif
    }

    static var tertiaryText: Color {
        #if os(macOS)
        Color(nsColor: .tertiaryLabelColor)
        #else
        Color(uiColor: .tertiaryLabel)
        #endif
    }

    static var notePreview: Color {
        Color.gray.opacity(0.7)
    }

    static var selectedBackground: Color {
        accent.opacity(0.15)
    }

    static var hoverBackground: Color {
        Color.gray.opacity(0.08)
    }

    // MARK: - Typography (Bear-inspired)

    // Custom font name - Literata (variable font with optical sizing)
    private static let customFontName = "Literata"

    // Check if custom font is available, fallback to system serif
    private static var useCustomFont: Bool {
        #if os(macOS)
        return NSFont(name: customFontName, size: 16) != nil
        #else
        return UIFont(name: customFontName, size: 16) != nil
        #endif
    }

    static var titleFont: Font {
        .system(size: 15, weight: .semibold, design: .default)
    }

    static var bodyFont: Font {
        .system(size: 14, weight: .regular, design: .default)
    }

    static var editorTitleFont: Font {
        if useCustomFont {
            return .custom(customFontName, size: 28, relativeTo: .title)
                .weight(.bold)
        }
        return .system(size: 28, weight: .bold, design: .serif)
    }

    static var editorBodyFont: Font {
        if useCustomFont {
            return .custom(customFontName, size: 17, relativeTo: .body)
        }
        return .system(size: 16, weight: .regular, design: .serif)
    }

    static var captionFont: Font {
        .system(size: 12, weight: .regular, design: .default)
    }

    static var tagFont: Font {
        .system(size: 13, weight: .medium, design: .rounded)
    }

    // MARK: - Font Availability

    /// Returns whether the custom Literata font is available
    static var isCustomFontAvailable: Bool {
        useCustomFont
    }

    // MARK: - Spacing

    static let sidebarItemPadding: CGFloat = 8
    static let listItemPadding: CGFloat = 12
    static let editorPadding: CGFloat = 40
    static let lineSpacing: CGFloat = 6
}
