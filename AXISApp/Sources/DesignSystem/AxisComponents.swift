import SwiftUI
import AxisCore

/// Instagram-OLED / Outdoor High-Contrast container card (`14 pt` radius, hairline border).
public struct AxisCard<Content: View>: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout

    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(layout.isCompactWidth ? 14 : 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        palette.isOutdoorHighContrast
                        ? AnyShapeStyle(palette.hairline)
                        : AnyShapeStyle(
                            LinearGradient(
                                colors: [Color.white.opacity(0.14), Color.white.opacity(0.04)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        ),
                        lineWidth: palette.cardStrokeWidth
                    )
            )
    }
}

/// Clinical lumbar traffic light badge mapped directly from `AxisCore.SpineTrafficLight`.
public struct AxisTrafficBadge: View {
    @Environment(\.axisPalette) private var palette

    public let trafficLight: SpineTrafficLight

    public init(trafficLight: SpineTrafficLight) {
        self.trafficLight = trafficLight
    }

    private var label: String {
        switch trafficLight {
        case .green: return "VERDE 0–1"
        case .yellow: return "AMARILLO 2–3 (-30%)"
        case .redStop: return "ROJO STOP (≥4 / Bandera)"
        }
    }

    private var iconName: String {
        switch trafficLight {
        case .green: return "checkmark.shield.fill"
        case .yellow: return "exclamationmark.triangle.fill"
        case .redStop: return "hand.raised.fill"
        }
    }

    private var fillColor: Color {
        switch trafficLight {
        case .green: return palette.trafficGreen
        case .yellow: return palette.trafficYellow
        case .redStop: return palette.trafficRed
        }
    }

    private var inkColor: Color {
        switch trafficLight {
        case .yellow:
            return palette.trafficYellowInk
        case .green:
            return palette.isOutdoorHighContrast ? Color.white : Color.black
        case .redStop:
            return Color.white
        }
    }

    public var body: some View {
        HStack(spacing: 6) {
            Image(systemName: iconName)
                .font(.caption.weight(.bold))
            Text(label)
                .font(.caption.weight(.bold))
                .lineLimit(1)
        }
        .foregroundStyle(inkColor)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(fillColor)
        .clipShape(Capsule())
    }
}

/// Compact tag badge for `"Fase 1"`, `"Casa 7.5 kg"`, `"PII Scrubbed"`, `"TDEE 21d"`, `"Simétrico I=D"`.
public struct AxisPillBadge: View {
    @Environment(\.axisPalette) private var palette

    public let text: String
    public let systemImage: String?
    public let tint: Color?

    public init(_ text: String, systemImage: String? = nil, tint: Color? = nil) {
        self.text = text
        self.systemImage = systemImage
        self.tint = tint
    }

    public var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption2.weight(.semibold))
            }
            Text(text)
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(tint ?? palette.textPrimary)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(palette.surfaceElevated)
        .clipShape(Capsule())
        .overlay(
            Capsule().stroke(palette.hairline, lineWidth: palette.isOutdoorHighContrast ? 1.5 : 1.0)
        )
    }
}

/// Full-width >= 52 pt primary CTA button adhering to >= 44 pt HIG tap target.
public struct AxisPrimaryButton: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout

    public let title: String
    public let systemImage: String?
    public let action: () -> Void

    public init(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
                    .font(palette.isOutdoorHighContrast ? .title3.weight(.bold) : .headline.weight(.bold))
            }
            .foregroundStyle(palette.isOutdoorHighContrast ? Color.white : Color.black)
            .frame(maxWidth: .infinity, minHeight: max(layout.minTapTarget, 52))
            .background(palette.isOutdoorHighContrast ? Color.black : Color.white)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Tabular numeric readout (`monospacedDigit`) with optional `(i)` scientific formula modal trigger.
public struct AxisMetricReadout: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout

    public let label: String
    public let value: String
    public let unit: String?
    public let formula: FormulaInfo?
    public let isHero: Bool

    @State private var presentedFormula: FormulaInfo?

    public init(
        label: String,
        value: String,
        unit: String? = nil,
        formula: FormulaInfo? = nil,
        isHero: Bool = false
    ) {
        self.label = label
        self.value = value
        self.unit = unit
        self.formula = formula
        self.isHero = isHero
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(label)
                    .font(palette.isOutdoorHighContrast ? .subheadline.weight(.bold) : AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
                if let formula {
                    Button {
                        presentedFormula = formula
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.caption)
                            .foregroundStyle(palette.accent)
                            .frame(minWidth: layout.minTapTarget, minHeight: layout.minTapTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Fórmula científica de \(label)")
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(
                        isHero
                        ? AxisTypography.heroMetric(outdoor: palette.isOutdoorHighContrast)
                        : AxisTypography.primaryMetric(outdoor: palette.isOutdoorHighContrast)
                    )
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
                if let unit {
                    Text(unit)
                        .font(
                            palette.isOutdoorHighContrast
                            ? AxisTypography.secondaryMetric(outdoor: true)
                            : AxisTypography.caption
                        )
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .frame(minHeight: layout.minTapTarget, alignment: .leading)
        .sheet(item: $presentedFormula) { info in
            FormulaModal(formula: info)
        }
    }
}
