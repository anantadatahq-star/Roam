import SwiftUI

// MARK: - Theme Manager (Observable, Customizable at Runtime)

@Observable
final class ThemeManager {
    static let shared = ThemeManager()

    private(set) var current: RoamThemeProtocol = RoamDefaultTheme()

    // Customization points — change these at runtime
    var fontFamily: String = "System" {
        didSet { applyFontFamily(fontFamily) }
    }

    var fogOpacity: Double = 0.85
    var fogColor: Color = Color(red: 0.15, green: 0.15, blue: 0.2)

    private init() {}

    func applyTheme(_ theme: RoamThemeProtocol) {
        current = theme
    }

    func applyFontFamily(_ family: String) {
        if family == "System" {
            var theme = RoamDefaultTheme()
            theme.fonts = .system
            current = theme
        } else {
            var theme = RoamDefaultTheme()
            theme.fonts = .custom(family: family)
            current = theme
        }
    }

    // Convenience accessors
    var colors: RoamColors { current.colors }
    var fonts: RoamFonts { current.fonts }
    var spacing: RoamSpacing { current.spacing }
    var radius: RoamRadius { current.radius }
    var fog: RoamFogAppearance { current.fog }
    var heatMap: RoamHeatMapAppearance { current.heatMap }
}

// MARK: - Environment Key

private struct ThemeManagerKey: EnvironmentKey {
    static let defaultValue = ThemeManager.shared
}

extension EnvironmentValues {
    var theme: ThemeManager {
        get { self[ThemeManagerKey.self] }
        set { self[ThemeManagerKey.self] = newValue }
    }
}
