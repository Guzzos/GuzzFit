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

                compactEnergyStripCard
                    .padding(.horizontal, layout.horizontalPadding)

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

                whoopReadinessStripCard
                    .padding(.horizontal, layout.horizontalPadding)

                if !dailyStore.derivedState.todayActions.isEmpty {
                    tuDiaSmartCard
                        .padding(.horizontal, layout.horizontalPadding)
                }

                InteractiveBodyMapView(isExpanded: $isBodyMapExpanded)
                    .padding(.horizontal, layout.horizontalPadding)

                sessionDeHoyCard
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

    private var timeGreeting: String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = LogicalClock.buenosAiresTimeZone
        let hr = cal.component(.hour, from: Date())
        let base = hr < 12 ? "Buenos días" : (hr < 20 ? "Buenas tardes" : "Buenas noches")
        let name = dailyStore.userDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? base : "\(base), \(name)"
    }

    private var compactHeaderBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("GUZZFIT")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(palette.textPrimary)
                Text("Objetivo: No ser un fucking panza")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.caption.weight(.bold))
                    Text("\(dailyStore.usageStreakDays)")
                        .font(.caption.weight(.heavy).monospacedDigit())
                }
                .foregroundStyle(dailyStore.usageStreakDays > 0 ? Color.orange : palette.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(dailyStore.usageStreakDays > 0 ? Color.orange.opacity(0.16) : palette.surfaceElevated)
                .clipShape(Capsule())
                .accessibilityLabel("Racha de \(dailyStore.usageStreakDays) días")

                Button {
                    onOpenCoach()
                } label: {
                    Image(systemName: "mic.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(palette.textPrimary)
                        .frame(minWidth: layout.minTapTarget, minHeight: layout.minTapTarget)
                        .background(palette.surfaceElevated)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Abrir Guzzfit Coach por voz")
            }
        }
        .padding(.horizontal, layout.horizontalPadding)
    }

    private var whoopReadinessStripCard: some View {
        let rx = dailyStore.prescription
        let spineColor: Color = {
            switch rx.spineTrafficLight {
            case .green: return palette.trafficGreen
            case .yellow: return palette.trafficYellow
            case .redStop: return palette.trafficRed
            }
        }()
        return AxisCard {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Preparación")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                    Text("\(Int(rx.readinessScore.rounded()))%")
                        .font(.headline.weight(.heavy).monospacedDigit())
                        .foregroundStyle(rx.readinessScore >= 75 ? palette.trafficGreen : (rx.readinessScore >= 55 ? palette.trafficYellow : palette.trafficRed))
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Consistencia")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                    Text("\(weekConsistencyPct)%")
                        .font(.headline.weight(.heavy).monospacedDigit())
                        .foregroundStyle(palette.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    showLumbarCheckIn = true
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Columna L1–S1")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)
                        HStack(spacing: 5) {
                            Circle().fill(spineColor).frame(width: 8, height: 8)
                            Text(rx.spineTrafficLight == .green ? "Óptima" : (rx.spineTrafficLight == .yellow ? "Moderada" : "Descanso"))
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(palette.textPrimary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var tuDiaSmartCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Tu Día")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                ForEach(dailyStore.derivedState.todayActions) { action in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(action.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(palette.accent)
                        Text(action.reason)
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }
        }
    }

    private var compactEnergyStripCard: some View {
        let targets = dailyStore.derivedState.nutritionTargets
        let pct = min(1.0, max(0.0, dailyStore.totalCaloriesToday / max(1.0, targets.targetKcal)))
        return Button {
            onOpenNutrition()
        } label: {
            AxisCard {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .stroke(palette.surfaceElevated, lineWidth: 5)
                        Circle()
                            .trim(from: 0, to: pct)
                            .stroke(
                                LinearGradient(
                                    colors: [palette.trafficGreen, palette.accent],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 5, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                        Text("\(Int((pct * 100).rounded()))%")
                            .font(.caption2.weight(.black).monospacedDigit())
                            .foregroundStyle(palette.textPrimary)
                    }
                    .frame(width: 44, height: 44)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Nutrición Hoy")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("\(Int(dailyStore.totalCaloriesToday.rounded()))")
                                .font(.title3.weight(.bold).monospacedDigit())
                                .foregroundStyle(palette.textPrimary)
                            Text("/ \(Int(targets.targetKcal.rounded())) kcal")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 3) {
                        Text("Proteína")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)
                        Text("\(Int(dailyStore.totalProteinTodayG.rounded())) / \(Int(targets.proteinG.rounded())) g")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(palette.trafficGreen)
                    }

                    Image(systemName: "chevron.right.circle.fill")
                        .font(.title3)
                        .foregroundStyle(palette.textPrimary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var sessionDeHoyCard: some View {
        let rx = dailyStore.prescription
        let isRedStop = rx.spineTrafficLight == .redStop
        let todayKey = WeekdayKey.today()
        let todayPlan = dailyStore.dayPlan(for: todayKey)
        let redMuscles = dailyStore.redMuscles3D
        let blockedBy3DRed = !redMuscles.isEmpty && todayPlan.dayType != .rest
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sesión de Hoy · \(todayKey.fullEs) · \(todayPlan.dayType.rawValue)")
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

                if blockedBy3DRed {
                    Text("Bloqueo 3D activo: \(redMuscles.map { "\($0.group.displayNameEs) (\(Int($0.hoursUntilNotRed.rounded()))h)" }.joined(separator: ", ")) en rojo (reposo sí o sí).")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficRed)
                }

                HStack(spacing: 14) {
                    AxisMetricReadout(
                        label: "Preparación",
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
                    blockedBy3DRed
                    ? "Bloqueado (músculo en rojo)"
                    : (isRedStop
                       ? "Solo Movilidad Suave (STOP Carga)"
                       : (activeWorkoutStore.isActive ? "Reanudar Sesión de Hoy" : "Iniciar Sesión de Hoy")),
                    systemImage: blockedBy3DRed || isRedStop ? "hand.raised.fill" : "play.fill"
                ) {
                    if blockedBy3DRed {
                        return
                    } else if isRedStop {
                        showWarmupSheet = true
                    } else if activeWorkoutStore.isActive {
                        activeWorkoutStore.isPresentingSessionSheet = true
                    } else if todayPlan.dayType == .cardio || todayPlan.dayType == .cycling {
                        onSelectTab(.train)
                    } else {
                        showWarmupSheet = true
                    }
                }
                .disabled(blockedBy3DRed)
                .opacity(blockedBy3DRed ? 0.5 : 1.0)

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
