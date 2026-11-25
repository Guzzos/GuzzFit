import SwiftUI
import AxisCore

/// Primary Instagram-OLED feed placing the 4-ring `StoriesBar` and `Sesión de Hoy` CTA
/// strictly above the fold on `375×812`, followed by a compact expandable `InteractiveBodyMapView`
/// and non-punitive `80%` weekly consistency + `Modo Mínimo` controls (`FM-UX-02`).
public struct HomeFeedView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(ActiveWorkoutStore.self) private var activeWorkoutStore
    @Environment(SettingsStore.self) private var settingsStore

    public let onSelectTab: (AxisTab) -> Void
    public let onOpenNutrition: () -> Void
    public let onOpenCoach: () -> Void

    @State private var isBodyMapExpanded: Bool = true
    @State private var showWarmupSheet: Bool = false
    @State private var showLumbarCheckIn: Bool = false

    public init(
        onSelectTab: @escaping (AxisTab) -> Void = { _ in },
        onOpenNutrition: @escaping () -> Void = {},
        onOpenCoach: @escaping () -> Void = {}
    ) {
        self.onSelectTab = onSelectTab
        self.onOpenNutrition = onOpenNutrition
        self.onOpenCoach = onOpenCoach
    }

    private var calibrationDay: Int {
        max(1, min(28, dailyStore.snapshot.fatigueWeeks * 7 + max(1, dailyStore.recentSleepNightsHours.count)))
    }

    private var weekConsistencyPct: Int {
        Int(dailyStore.prescription.weeklyConsistencyPct.rounded())
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: layout.cardSpacing) {
                compactHeaderBar

                StoriesBar(
                    onOpenSession: {
                        if activeWorkoutStore.isActive {
                            activeWorkoutStore.isPresentingSessionSheet = true
                        } else {
                            onSelectTab(.train)
                        }
                    },
                    onOpenNutrition: {
                        onOpenNutrition()
                    }
                )

                sessionDeHoyCard
                    .padding(.horizontal, layout.horizontalPadding)

                compactEnergyStripCard
                    .padding(.horizontal, layout.horizontalPadding)

                InteractiveBodyMapView(isExpanded: $isBodyMapExpanded)
                    .padding(.horizontal, layout.horizontalPadding)

                weeklyConsistencyCard
                    .padding(.horizontal, layout.horizontalPadding)
            }
            .padding(.vertical, 10)
        }
        .background(palette.canvas)
        .sheet(isPresented: $showWarmupSheet) {
            SpinalWarmupView {
                activeWorkoutStore.startSession(exerciseId: "split_squat")
            }
        }
        .sheet(isPresented: $showLumbarCheckIn) {
            LumbarQuickCheckInSheet()
        }
    }

    private var compactHeaderBar: some View {
        HStack(spacing: 8) {
            Text("GUASO")
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundStyle(palette.textPrimary)

            Spacer()

            Button {
                onOpenCoach()
            } label: {
                Image(systemName: "mic.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(palette.accent)
                    .frame(minWidth: layout.minTapTarget, minHeight: layout.minTapTarget)
                    .background(palette.surfaceElevated)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Abrir Guaso Coach por voz")

            Button {
                settingsStore.isOutdoorHighContrast.toggle()
            } label: {
                Image(systemName: settingsStore.isOutdoorHighContrast ? "sun.max.fill" : "moon.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                    .frame(minWidth: layout.minTapTarget, minHeight: layout.minTapTarget)
                    .background(palette.surfaceElevated)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Alternar modo exterior alto contraste")

            AxisTrafficBadge(trafficLight: dailyStore.prescription.spineTrafficLight)
        }
        .padding(.horizontal, layout.horizontalPadding)
    }

    private var compactEnergyStripCard: some View {
        let rx = dailyStore.prescription
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Energía Hoy")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Button("Buscar") {
                        onOpenNutrition()
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.accent)
                }

                HStack(spacing: 12) {
                    AxisMetricReadout(
                        label: "Calorías",
                        value: "\(Int(dailyStore.totalCaloriesToday))/\(Int(rx.calorieTarget))",
                        unit: "kcal",
                        formula: FormulaCatalog.adaptiveTDEE
                    )
                    AxisMetricReadout(
                        label: "Proteína",
                        value: "\(Int(dailyStore.totalProteinTodayG))/\(Int(rx.proteinTargetG))",
                        unit: "g"
                    )
                }

                HStack(spacing: 6) {
                    Button("+1 cda aceite") {
                        let snap = MealLogSnapshot(
                            logicalDate: dailyStore.logicalDate,
                            foodName: "+1 cda aceite",
                            kcal100g: 900.0,
                            protein100g: 0.0,
                            carbs100g: 0.0,
                            fat100g: 100.0,
                            weightGrams: 10.0,
                            state: .unknown,
                            trustBadge: .userCustom
                        )
                        try? container.databaseManager.userDatabase?.logMealSnapshot(snap)
                        dailyStore.notifyMealLogged()
                    }
                    .font(.caption2.weight(.bold))
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .buttonStyle(.bordered)

                    Button("Comida Social") {
                        let snap = MealLogSnapshot(
                            logicalDate: dailyStore.logicalDate,
                            foodName: "Comida Social",
                            kcal100g: 250.0,
                            protein100g: 12.6,
                            carbs100g: 25.0,
                            fat100g: 10.0,
                            weightGrams: 300.0,
                            state: .unknown,
                            trustBadge: .userCustom
                        )
                        try? container.databaseManager.userDatabase?.logMealSnapshot(snap)
                        dailyStore.notifyMealLogged()
                    }
                    .font(.caption2.weight(.bold))
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private var sessionDeHoyCard: some View {
        let rx = dailyStore.prescription
        let isRedStop = rx.spineTrafficLight == .redStop
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sesión de Hoy")
                            .font(AxisTypography.sectionTitle)
                            .foregroundStyle(palette.textPrimary)
                        Text(
                            dailyStore.minimalModeEnabled
                            ? "Modo Mínimo (15 min) · Estabilidad L1–S1 + 2 básicos"
                            : "Rampa Fase \(dailyStore.snapshot.phase.rawValue) · \(dailyStore.snapshot.equipmentProfile.name)"
                        )
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    AxisPillBadge(
                        dailyStore.snapshot.equipmentProfile.id == "casa"
                        ? "Barra 7.5 kg"
                        : dailyStore.snapshot.equipmentProfile.name,
                        systemImage: "dumbbell.fill"
                    )
                }

                HStack(spacing: 14) {
                    AxisMetricReadout(
                        label: "Readiness",
                        value: "\(Int(rx.readinessScore.rounded()))%",
                        isHero: false
                    )
                    AxisMetricReadout(
                        label: "Volumen hoy",
                        value: "\(Int((rx.volumeMultiplier * 100).rounded()))%",
                        isHero: false
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Compuertas")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                        Text(rx.plyometricsAllowed ? "Plio/Sprint ON" : "Plio/Sprint OFF")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(rx.plyometricsAllowed ? palette.trafficGreen : palette.trafficYellow)
                    }
                }

                if !rx.clinicalFlags.isEmpty {
                    Text(rx.clinicalFlags.joined(separator: " · "))
                        .font(AxisTypography.caption)
                        .foregroundStyle(isRedStop ? palette.trafficRed : palette.trafficYellow)
                }

                if isRedStop {
                    Text(StringsESAR.redStopMessage)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficRed)
                }

                AxisPrimaryButton(
                    isRedStop
                    ? "Solo Movilidad Suave (STOP Carga)"
                    : (activeWorkoutStore.isActive ? "Reanudar Sesión de Hoy" : "Iniciar Sesión de Hoy"),
                    systemImage: isRedStop ? "hand.raised.fill" : "play.fill"
                ) {
                    if isRedStop {
                        showWarmupSheet = true
                    } else if activeWorkoutStore.isActive {
                        activeWorkoutStore.isPresentingSessionSheet = true
                    } else {
                        showWarmupSheet = true
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        showWarmupSheet = true
                    } label: {
                        Label("Calentamiento 4 min", systemImage: "flame")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        showLumbarCheckIn = true
                    } label: {
                        Label("Check-in 2 taps", systemImage: "waveform.path.ecg")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private var weeklyConsistencyCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Consistencia Semanal · Meta 80%")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text("\(weekConsistencyPct)%")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(weekConsistencyPct >= 80 ? palette.trafficGreen : palette.accent)
                }

                ProgressView(value: min(1.0, Double(weekConsistencyPct) / 100.0))
                    .tint(weekConsistencyPct >= 80 ? palette.trafficGreen : palette.accent)

                Toggle(isOn: Bindable(dailyStore).minimalModeEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Modo Mínimo (adherencia flexible)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        Text("Retomá con 15 min sin penalización ni reinicios punitivos.")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                .tint(palette.accent)
            }
        }
    }

    private var calibrationAndPillarSummaryCard: some View {
        let rx = dailyStore.prescription
        let bioStatus = BiomarkerEngine.coverageStatus(
            completedAreas: dailyStore.snapshot.completedBiomarkerAreas,
            fatigueWeeks: dailyStore.snapshot.fatigueWeeks
        )
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    AxisPillBadge("TDEE en 21d · Tendencia en 28d", systemImage: "chart.line.uptrend.xyaxis")
                    Spacer()
                    Text(StringsESAR.calibratingBaselineBanner(day: calibrationDay))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                }

                HStack(spacing: 12) {
                    AxisMetricReadout(
                        label: "Calorías",
                        value: "\(Int(dailyStore.totalCaloriesToday))/\(Int(rx.calorieTarget))",
                        unit: "kcal",
                        formula: FormulaCatalog.adaptiveTDEE
                    )
                    AxisMetricReadout(
                        label: "Hidratación",
                        value: "\(Int(dailyStore.waterIntakeMlToday))/\(Int(rx.hydrationTargetMl))",
                        unit: "ml",
                        formula: FormulaCatalog.heatIndexHydration
                    )
                }

                Button {
                    onSelectTab(.lab)
                } label: {
                    HStack {
                        Image(systemName: "cross.case.fill")
                            .foregroundStyle(palette.trafficYellow)
                        Text(bioStatus.bannerTitle)
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textPrimary)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                    .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
