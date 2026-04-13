import SwiftUI

// MARK: - Theme Protocol

protocol RoamThemeProtocol {
    var colors: RoamColors { get }
    var fonts: RoamFonts { get }
    var spacing: RoamSpacing { get }
    var radius: RoamRadius { get }
    var fog: RoamFogAppearance { get }
    var heatMap: RoamHeatMapAppearance { get }
}

// MARK: - Colors

struct RoamColors {
    // Primary — amber/gold ("Echo" warmth)
    var primary: Color
    var primaryLight: Color
    var primaryDark: Color
    var primaryGlow: Color   // For Echo's orb glow

    // Backgrounds — near-black
    var background: Color
    var surface: Color
    var surfaceSecondary: Color
    var surfaceElevated: Color

    // Text
    var textPrimary: Color
    var textSecondary: Color
    var textTertiary: Color
    var textOnPrimary: Color

    // Semantic
    var success: Color
    var warning: Color
    var error: Color

    // Map — Fog & Heat gradient
    var fogColor: Color
    var heatCool: Color       // Newly walked (cool teal/green)
    var heatWarm: Color       // Well-walked (warm gold)
    var heatMid: Color        // Mid gradient
    var roamRangeStroke: Color

    // Echo orb
    var echoOrbCore: Color
    var echoOrbHalo: Color
    var echoOrbOuter: Color

    // Tab bar
    var tabActive: Color
    var tabInactive: Color

    // Streaks & milestones
    var streakActive: Color
    var milestoneGold: Color
}

// MARK: - Fonts

struct RoamFonts {
    var displayLarge: Font
    var displayMedium: Font
    var headlineLarge: Font
    var headlineMedium: Font
    var headlineSmall: Font
    var bodyLarge: Font
    var bodyMedium: Font
    var bodySmall: Font
    var labelLarge: Font
    var labelMedium: Font
    var labelSmall: Font
    var caption: Font

    // Font family name for customization
    var familyName: String

    static func custom(family: String) -> RoamFonts {
        RoamFonts(
            displayLarge: .custom(family, size: 40, relativeTo: .largeTitle),
            displayMedium: .custom(family, size: 32, relativeTo: .title),
            headlineLarge: .custom(family, size: 24, relativeTo: .title2),
            headlineMedium: .custom(family, size: 20, relativeTo: .title3),
            headlineSmall: .custom(family, size: 17, relativeTo: .headline),
            bodyLarge: .custom(family, size: 17, relativeTo: .body),
            bodyMedium: .custom(family, size: 15, relativeTo: .body),
            bodySmall: .custom(family, size: 13, relativeTo: .footnote),
            labelLarge: .custom(family, size: 15, relativeTo: .subheadline),
            labelMedium: .custom(family, size: 13, relativeTo: .subheadline),
            labelSmall: .custom(family, size: 11, relativeTo: .caption),
            caption: .custom(family, size: 11, relativeTo: .caption2),
            familyName: family
        )
    }

    static var system: RoamFonts {
        RoamFonts(
            displayLarge: .system(size: 40, weight: .bold, design: .serif),
            displayMedium: .system(size: 32, weight: .bold, design: .serif),
            headlineLarge: .system(size: 24, weight: .semibold, design: .default),
            headlineMedium: .system(size: 20, weight: .semibold, design: .default),
            headlineSmall: .system(size: 17, weight: .semibold, design: .default),
            bodyLarge: .system(size: 17, weight: .regular, design: .default),
            bodyMedium: .system(size: 15, weight: .regular, design: .default),
            bodySmall: .system(size: 13, weight: .regular, design: .default),
            labelLarge: .system(size: 15, weight: .medium, design: .default),
            labelMedium: .system(size: 13, weight: .medium, design: .default),
            labelSmall: .system(size: 11, weight: .medium, design: .default),
            caption: .system(size: 11, weight: .regular, design: .default),
            familyName: "System"
        )
    }
}

// MARK: - Spacing

struct RoamSpacing {
    var xxs: CGFloat
    var xs: CGFloat
    var sm: CGFloat
    var md: CGFloat
    var lg: CGFloat
    var xl: CGFloat
    var xxl: CGFloat

    static var `default`: RoamSpacing {
        RoamSpacing(xxs: 2, xs: 4, sm: 8, md: 16, lg: 24, xl: 32, xxl: 48)
    }
}

// MARK: - Corner Radius

struct RoamRadius {
    var small: CGFloat
    var medium: CGFloat
    var large: CGFloat
    var full: CGFloat

    static var `default`: RoamRadius {
        RoamRadius(small: 8, medium: 14, large: 20, full: 999)
    }
}

// MARK: - Fog Appearance

struct RoamFogAppearance {
    var opacity: Double
    var color: Color
    var clearAnimationDuration: Double
    var clearingRadius: Double // meters

    static var `default`: RoamFogAppearance {
        RoamFogAppearance(
            opacity: 0.92,
            color: Color(red: 0.04, green: 0.04, blue: 0.05),
            clearAnimationDuration: 0.5,
            clearingRadius: 30.0
        )
    }
}

// MARK: - Heat Map Appearance

struct RoamHeatMapAppearance {
    /// Maximum visit count to map to fully warm color.
    var maxVisitsForWarm: Int
    var coolColor: Color   // First visit
    var midColor: Color    // Middle
    var warmColor: Color   // Max visits
    var opacity: Double

    static var `default`: RoamHeatMapAppearance {
        RoamHeatMapAppearance(
            maxVisitsForWarm: 8,
            coolColor: Color(red: 0.20, green: 0.55, blue: 0.55),   // Teal
            midColor: Color(red: 0.85, green: 0.60, blue: 0.25),    // Deep amber
            warmColor: Color(red: 0.96, green: 0.72, blue: 0.15),   // Bright gold
            opacity: 0.75
        )
    }

    /// Interpolate a color for a given visit count.
    func color(for visits: Int) -> Color {
        let capped = min(max(visits, 1), maxVisitsForWarm)
        let t = Double(capped - 1) / Double(maxVisitsForWarm - 1)

        if t < 0.5 {
            return lerp(coolColor, midColor, t * 2)
        } else {
            return lerp(midColor, warmColor, (t - 0.5) * 2)
        }
    }

    private func lerp(_ a: Color, _ b: Color, _ t: Double) -> Color {
        let aUI = UIColor(a)
        let bUI = UIColor(b)
        var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
        var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
        aUI.getRed(&ar, green: &ag, blue: &ab, alpha: &aa)
        bUI.getRed(&br, green: &bg, blue: &bb, alpha: &ba)
        return Color(
            red: Double(ar + (br - ar) * CGFloat(t)),
            green: Double(ag + (bg - ag) * CGFloat(t)),
            blue: Double(ab + (bb - ab) * CGFloat(t))
        )
    }
}

// MARK: - Default Theme (Echo — Dark + Amber)

struct RoamDefaultTheme: RoamThemeProtocol {
    var colors = RoamColors(
        // Amber primary (Echo warmth)
        primary: Color(red: 0.96, green: 0.65, blue: 0.14),       // #F5A623
        primaryLight: Color(red: 1.0, green: 0.76, blue: 0.34),   // #FFC156
        primaryDark: Color(red: 0.80, green: 0.50, blue: 0.08),   // #CC8014
        primaryGlow: Color(red: 1.0, green: 0.67, blue: 0.15).opacity(0.45),

        // Near-black backgrounds
        background: Color(red: 0.04, green: 0.04, blue: 0.05),    // #0A0A0C
        surface: Color(red: 0.07, green: 0.07, blue: 0.09),       // #121216
        surfaceSecondary: Color(red: 0.10, green: 0.10, blue: 0.12), // #1A1A1E
        surfaceElevated: Color(red: 0.13, green: 0.13, blue: 0.15), // #212125

        textPrimary: Color(red: 0.98, green: 0.97, blue: 0.95),
        textSecondary: Color(white: 0.70),
        textTertiary: Color(white: 0.45),
        textOnPrimary: Color(red: 0.04, green: 0.04, blue: 0.05),

        success: Color(red: 0.35, green: 0.78, blue: 0.52),
        warning: Color(red: 0.96, green: 0.65, blue: 0.14),
        error: Color(red: 0.91, green: 0.40, blue: 0.35),

        fogColor: Color(red: 0.04, green: 0.04, blue: 0.05),

        // Heat map gradient: cool teal → amber → warm gold
        heatCool: Color(red: 0.20, green: 0.55, blue: 0.55),
        heatWarm: Color(red: 0.96, green: 0.72, blue: 0.15),
        heatMid: Color(red: 0.85, green: 0.60, blue: 0.25),
        roamRangeStroke: Color(red: 0.96, green: 0.65, blue: 0.14),

        // Echo orb — warm orange glow
        echoOrbCore: Color(red: 1.0, green: 0.65, blue: 0.15),
        echoOrbHalo: Color(red: 0.96, green: 0.55, blue: 0.10),
        echoOrbOuter: Color(red: 0.80, green: 0.38, blue: 0.05),

        tabActive: Color(red: 0.96, green: 0.65, blue: 0.14),
        tabInactive: Color(white: 0.38),

        streakActive: Color(red: 0.96, green: 0.65, blue: 0.14),
        milestoneGold: Color(red: 1.0, green: 0.76, blue: 0.22)
    )

    var fonts: RoamFonts = .system
    var spacing: RoamSpacing = .default
    var radius: RoamRadius = .default
    var fog: RoamFogAppearance = .default
    var heatMap: RoamHeatMapAppearance = .default
}
