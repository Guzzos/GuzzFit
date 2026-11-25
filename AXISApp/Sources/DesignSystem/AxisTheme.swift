import SwiftUI
import Observation

/// Pure OLED Dark (`#000000` / `Color.black`) and Daylight Outdoor High-Contrast (`#FFFFFF` / `Color.white`)
/// color tokens engineered for iPhone 13 60 Hz OLED and direct sunlight readability.
public struct AxisPalette: Sendable, Equatable {
    public let isOutdoorHighContrast: Bool
    public let canvas: Color
    public let surface: Color
    public let surfaceElevated: Color
    public let hairline: Color
    public let textPrimary: Color
    public let textSecondary: Color
    public let accent: Color
    public let trafficGreen: Color
    public let trafficYellow: Color
    public let trafficYellowInk: Color
    public let trafficRed: Color
    public let cardStrokeWidth: CGFloat

    public static let oledDark = AxisPalette(
        isOutdoorHighContrast: false,
        canvas: Color(hex: "000000"),          // Pure OLED Black (Color.black)
        surface: Color(hex: "101013"),
        surfaceElevated: Color(hex: "1A1A1F"),
        hairline: Color.white.opacity(0.09),
        textPrimary: Color(hex: "FFFFFF"),     // Color.white
        textSecondary: Color(hex: "9898A0"),
        accent: Color(hex: "0A84FF"),
        trafficGreen: Color(hex: "30D158"),
        trafficYellow: Color(hex: "FFD60A"),
        trafficYellowInk: Color.black,
        trafficRed: Color(hex: "FF453A"),
        cardStrokeWidth: 0.5
    )

    public static let outdoorHighContrast = AxisPalette(
        isOutdoorHighContrast: true,
        canvas: Color(hex: "FFFFFF"),          // Pure White (Color.white) eliminating sunlight glare
        surface: Color(hex: "F2F2F7"),
        surfaceElevated: Color(hex: "FFFFFF"),
        hairline: Color(hex: "000000"),        // Color.black high-contrast frame
        textPrimary: Color(hex: "000000"),     // Color.black ink
        textSecondary: Color(hex: "1C1C1E"),
        accent: Color(hex: "0040DD"),
        trafficGreen: Color(hex: "006B26"),
        trafficYellow: Color(hex: "FFD60A"),
        trafficYellowInk: Color(hex: "000000"),
        trafficRed: Color(hex: "B00020"),
        cardStrokeWidth: 2.0
    )
}

/// Responsive layout metrics calibrated for `375x812` (iPhone SE/mini/Display Zoom)
/// through `390x844` (iPhone 13) and larger Pro displays.
public struct AxisLayoutMetrics: Sendable, Equatable {
    public let viewportWidth: CGFloat
    public let isCompactWidth: Bool
    public let horizontalPadding: CGFloat
    public let cardSpacing: CGFloat
    public let storyRingDiameter: CGFloat
    public let minTapTarget: CGFloat

    public init(viewportWidth: CGFloat = 390.0) {
        self.viewportWidth = viewportWidth
        let compact = viewportWidth <= 378.0
        self.isCompactWidth = compact
        self.horizontalPadding = compact ? 12.0 : 16.0
        self.cardSpacing = compact ? 10.0 : 12.0
        self.storyRingDiameter = compact ? 58.0 : 64.0
        self.minTapTarget = 44.0
    }
}

public enum AxisTypography {
    public static func heroMetric(outdoor: Bool) -> Font {
        outdoor
            ? .system(size: 48, weight: .heavy, design: .rounded)
            : .system(size: 34, weight: .bold, design: .rounded)
    }

    public static func primaryMetric(outdoor: Bool) -> Font {
        outdoor
            ? .system(size: 36, weight: .bold, design: .rounded)
            : .system(size: 22, weight: .bold, design: .rounded)
    }

    public static func secondaryMetric(outdoor: Bool) -> Font {
        outdoor
            ? .system(size: 28, weight: .bold, design: .rounded)
            : .system(size: 16, weight: .semibold, design: .rounded)
    }

    public static let sectionTitle: Font = .system(size: 20, weight: .bold)
    public static let cardTitle: Font = .system(size: 16, weight: .semibold)
    public static let body: Font = .system(size: 15, weight: .regular)
    public static let caption: Font = .system(size: 12, weight: .medium)
}

private struct AxisPaletteEnvironmentKey: EnvironmentKey {
    static let defaultValue: AxisPalette = .oledDark
}

private struct AxisLayoutEnvironmentKey: EnvironmentKey {
    static let defaultValue: AxisLayoutMetrics = AxisLayoutMetrics(viewportWidth: 390.0)
}

public extension EnvironmentValues {
    var axisPalette: AxisPalette {
        get { self[AxisPaletteEnvironmentKey.self] }
        set { self[AxisPaletteEnvironmentKey.self] = newValue }
    }

    var axisLayout: AxisLayoutMetrics {
        get { self[AxisLayoutEnvironmentKey.self] }
        set { self[AxisLayoutEnvironmentKey.self] = newValue }
    }
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b, a) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF, 255)
        case 8:
            (r, g, b, a) = ((int >> 24) & 0xFF, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b, a) = (0, 0, 0, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }
}
