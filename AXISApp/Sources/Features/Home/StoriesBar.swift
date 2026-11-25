import SwiftUI
import AxisCore

/// 4-ring Instagram-style status bar engineered to fit inside `375 pt` width in a single
/// non-scrolling `HStack` (`FM-UX-02`), with Week-1 progressive unlock indicator.
public struct StoriesBar: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(DailyStore.self) private var dailyStore

    public let onOpenSession: () -> Void
    public let onOpenNutrition: () -> Void

    @State private var showLumbarSheet: Bool = false
    @State private var showSleepSheet: Bool = false
    @State private var showWaterUndo: Bool = false
    @State private var waterUndoTask: Task<Void, Never>?

    public init(
        onOpenSession: @escaping () -> Void,
        onOpenNutrition: @escaping () -> Void
    ) {
        self.onOpenSession = onOpenSession
        self.onOpenNutrition = onOpenNutrition
    }

    private var week1Day: Int {
        let baseDays = dailyStore.snapshot.fatigueWeeks * 7 + max(1, dailyStore.recentSleepNightsHours.count)
        return max(1, min(7, baseDays))
    }

    private var spineRingColor: Color {
        switch dailyStore.prescription.spineTrafficLight {
        case .green: return palette.trafficGreen
        case .yellow: return palette.trafficYellow
        case .redStop: return palette.trafficRed
        }
    }

    public var body: some View {
        let completion = dailyStore.storyCompletionTuple
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                quickPillButton(
                    title: "Agua",
                    value: dailyStore.waterIntakeMlToday > 0 ? "\(Int(dailyStore.waterIntakeMlToday)) ml" : "0 / \(Int(dailyStore.prescription.hydrationTargetMl))",
                    systemImage: "drop.fill",
                    tint: palette.accent,
                    isDone: completion.nutrition
                ) {
                    dailyStore.addHydrationMl(250)
                    showWaterUndo = true
                    waterUndoTask?.cancel()
                    waterUndoTask = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 4_000_000_000)
                        if !Task.isCancelled {
                            showWaterUndo = false
                        }
                    }
                }

                quickPillButton(
                    title: "Sueño",
                    value: dailyStore.recentSleepNightsHours.last.flatMap { $0 }.map { String(format: "%.1fh", $0) } ?? "Registrar",
                    systemImage: "moon.fill",
                    tint: completion.sleep ? palette.trafficGreen : palette.trafficYellow,
                    isDone: completion.sleep
                ) {
                    showSleepSheet = true
                }

                quickPillButton(
                    title: "Sesión",
                    value: completion.session ? "Hecha" : "Hoy",
                    systemImage: "flame.fill",
                    tint: completion.session ? palette.trafficGreen : palette.textPrimary,
                    isDone: completion.session
                ) {
                    onOpenSession()
                }
            }
            .padding(.horizontal, layout.horizontalPadding)

            if showWaterUndo {
                HStack(spacing: 10) {
                    Text("+250 ml de agua")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Button("Deshacer") {
                        waterUndoTask?.cancel()
                        dailyStore.addHydrationMl(-250)
                        showWaterUndo = false
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.accent)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(palette.surfaceElevated)
                .clipShape(Capsule())
                .padding(.horizontal, layout.horizontalPadding)
            }
        }
        .sheet(isPresented: $showLumbarSheet) {
            LumbarQuickCheckInSheet()
        }
        .sheet(isPresented: $showSleepSheet) {
            SleepWakeConfirmSheet()
        }
    }

    private func quickPillButton(
        title: String,
        value: String,
        systemImage: String,
        tint: Color,
        isDone: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: systemImage)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(tint)
                    Text(title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                }
                Text(value)
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isDone ? tint.opacity(0.45) : palette.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func storyRingButton(
        title: String,
        subtitle: String,
        systemImage: String,
        ringColor: Color,
        isDone: Bool,
        unlockBadge: String?,
        action: @escaping () -> Void
    ) -> some View {
        let diameter = layout.storyRingDiameter
        return Button(action: action) {
            VStack(spacing: 4) {
                ZStack(alignment: .bottomTrailing) {
                    Circle()
                        .strokeBorder(
                            ringColor.opacity(isDone ? 1.0 : 0.65),
                            lineWidth: isDone ? 3.0 : 2.0
                        )
                        .background(
                            Circle().fill(palette.surfaceElevated)
                        )
                        .frame(width: diameter, height: diameter)
                        .overlay {
                            VStack(spacing: 2) {
                                Image(systemName: systemImage)
                                    .font(.system(size: layout.isCompactWidth ? 16 : 18, weight: .semibold))
                                    .foregroundStyle(ringColor)
                                Text(subtitle)
                                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(1)
                            }
                        }

                    if let unlockBadge {
                        Text(unlockBadge)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(palette.surface)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(palette.hairline, lineWidth: 1)
                            )
                    }
                }
                .frame(minWidth: layout.minTapTarget, minHeight: layout.minTapTarget)

                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title): \(subtitle)")
    }
}

/// 2-tap clinical Lumbar Check-In sheet (`0–1` Verde, `2–3` Amarillo -30%, `≥4` Rojo STOP + 5 red flags).
public struct LumbarQuickCheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.axisPalette) private var palette
    @Environment(DailyStore.self) private var dailyStore

    @State private var painScore: Int = 0
    @State private var context: PainContext = .movementPain
    @State private var zone: LumbarZone = .l5s1
    @State private var redFlags = RedFlagChecklist()

    public init() {}

    private var previewTrafficLight: SpineTrafficLight {
        SpineEngine.assessCheckIn(
            pain: painScore,
            context: context,
            zone: zone,
            redFlags: redFlags
        )
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    AxisCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Check-in Lumbar (2 taps)")
                                    .font(AxisTypography.sectionTitle)
                                    .foregroundStyle(palette.textPrimary)
                                Spacer()
                                AxisTrafficBadge(trafficLight: previewTrafficLight)
                            }

                            HStack(spacing: 8) {
                                quickPainPill(label: "0–1 Verde", score: 0, tint: palette.trafficGreen)
                                quickPainPill(label: "2–3 Amarillo", score: 2, tint: palette.trafficYellow)
                                quickPainPill(label: "≥4 Rojo STOP", score: 5, tint: palette.trafficRed)
                            }

                            Stepper(value: $painScore, in: 0...10) {
                                Text("Dolor exacto: \(painScore)/10")
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(palette.textPrimary)
                            }
                        }
                    }

                    AxisCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Zona y Contexto")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.textPrimary)

                            Picker("Zona lumbar", selection: $zone) {
                                Text("L1–L2").tag(LumbarZone.l1l2)
                                Text("L2").tag(LumbarZone.l2)
                                Text("L3–S1").tag(LumbarZone.l3s1)
                                Text("L5–S1").tag(LumbarZone.l5s1)
                                Text("General").tag(LumbarZone.general)
                            }
                            .pickerStyle(.segmented)

                            Picker("Contexto", selection: $context) {
                                Text("Rigidez matinal").tag(PainContext.morningStiffness)
                                Text("Al mover").tag(PainContext.movementPain)
                                Text("En reposo").tag(PainContext.restingPain)
                            }
                            .pickerStyle(.segmented)
                        }
                    }

                    AxisCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("5 Banderas Rojas Radiculares (STOP)")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.trafficRed)
                            Toggle("Dolor irradiado a pierna / glúteo", isOn: $redFlags.radiatingLegPain)
                            Toggle("Hormigueo o parestesias", isOn: $redFlags.paresthesia)
                            Toggle("Debilidad motora en pierna/pie", isOn: $redFlags.motorWeakness)
                            Toggle("Dolor nocturno que despierta", isOn: $redFlags.nocturnalPain)
                            Toggle("Rigidez matinal > 30 minutos", isOn: $redFlags.morningStiffnessOver30Min)
                        }
                    }

                    AxisPrimaryButton("Confirmar Semáforo Lumbar", systemImage: "checkmark.shield.fill") {
                        dailyStore.recordPainCheckIn(
                            pain: painScore,
                            context: context,
                            zone: zone,
                            redFlags: redFlags
                        )
                        dismiss()
                    }
                }
                .padding()
            }
            .background(palette.canvas)
            .navigationTitle("Columna L1–S1")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
            .onAppear {
                painScore = dailyStore.snapshot.latestPainScore
                context = dailyStore.snapshot.painContext
                zone = dailyStore.snapshot.lumbarZone
                redFlags = dailyStore.snapshot.latestRedFlags
            }
        }
    }

    private func quickPainPill(label: String, score: Int, tint: Color) -> some View {
        Button {
            painScore = score
        } label: {
            Text(label)
                .font(.caption.weight(.bold))
                .foregroundStyle(palette.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(painScore == score ? tint.opacity(0.28) : palette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(painScore == score ? tint : palette.hairline, lineWidth: 1.5)
                )
        }
        .buttonStyle(.plain)
    }
}
