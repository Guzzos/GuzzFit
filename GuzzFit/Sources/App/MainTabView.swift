import SwiftUI
import AxisCore

public enum AxisTab: Int, CaseIterable, Sendable {
    case home = 0
    case train = 1
    case lab = 2
}

/// 3-tab floating capsule shell (`Home`, `Train`, `Lab`) with `.safeAreaInset(edge: .bottom)` (`PM-UI-06`),
/// a persistent monotonic `ActiveSessionBar` shown ONLY during active workout/run sessions,
/// and `.interactiveDismissDisabled` on active sheets (`FM-UX-02`).
public struct MainTabView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(ActiveWorkoutStore.self) private var activeWorkoutStore
    @Environment(ActiveRunStore.self) private var activeRunStore

    @State private var selectedTab: AxisTab = .home
    @State private var selectedTrainSegment: TrainHubView.TrainSegment = .strength
    @State private var showQuickActionSheet: Bool = false
    @State private var showNutritionSheet: Bool = false
    @State private var activeQuickModal: QuickActionDestination?
    @State private var pushBackupsRoute: Bool = false

    public init() {}

    private var hasOngoingSession: Bool {
        activeWorkoutStore.isActive || activeRunStore.isRunning
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                palette.canvas.ignoresSafeArea()

                Group {
                    switch selectedTab {
                    case .home:
                        HomeFeedView(
                            onSelectTab: { targetTab in
                                selectedTab = targetTab
                            },
                            onOpenNutrition: {
                                showNutritionSheet = true
                            },
                            onOpenCoach: {
                                activeQuickModal = .coachVoiceText
                            }
                        )
                    case .train:
                        TrainHubView(
                            selectedSegment: $selectedTrainSegment,
                            onOpenLabTab: { selectedTab = .lab }
                        )
                    case .lab:
                        ProfileView(
                            pushBackupsRoute: $pushBackupsRoute,
                            onOpenGuidedExam: {
                                selectedTrainSegment = .exam
                                selectedTab = .train
                            }
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(spacing: 8) {
                        if hasOngoingSession {
                            ActiveSessionBar(
                                onResumeWorkout: {
                                    activeWorkoutStore.isPresentingSessionSheet = true
                                },
                                onResumeRun: {
                                    activeRunStore.isPresentingRunSheet = true
                                }
                            )
                            .padding(.horizontal, 16)
                        }
                        floatingTabBarChrome
                    }
                    .padding(.bottom, 6)
                }
            }
            .environment(\.axisLayout, AxisLayoutMetrics(viewportWidth: geo.size.width))
        }
        .sheet(isPresented: $showQuickActionSheet) {
            QuickActionSheet { destination in
                showQuickActionSheet = false
                if destination == .logMeal {
                    showNutritionSheet = true
                } else if destination != .hydration {
                    activeQuickModal = destination
                }
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showNutritionSheet) {
            NutritionView()
        }
        .sheet(item: $activeQuickModal) { dest in
            QuickActionFeatureModal(destination: dest)
        }
        .sheet(isPresented: Bindable(activeWorkoutStore).isPresentingSessionSheet) {
            StrengthSessionView()
                .interactiveDismissDisabled(activeWorkoutStore.isActive)
        }
        .fullScreenCover(isPresented: Bindable(activeRunStore).isPresentingRunSheet) {
            RunActiveView()
                .interactiveDismissDisabled(activeRunStore.isRunning)
        }
        .onChange(of: container.deepLinkRouter.pendingRoute) { _, route in
            if route == .backups {
                selectedTab = .lab
                pushBackupsRoute = true
                container.deepLinkRouter.pendingRoute = nil
            }
        }
    }

    private var floatingTabBarChrome: some View {
        HStack(spacing: 4) {
            tabButton(.home, label: "Home", icon: "house.fill")
            tabButton(.train, label: "Train", icon: "figure.strengthtraining.traditional")
            tabButton(.lab, label: "Lab", icon: "waveform.path.ecg")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule().stroke(palette.hairline, lineWidth: 0.75)
        )
        .padding(.horizontal, 36)
        .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
    }

    private func tabButton(_ tab: AxisTab, label: String, icon: String) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            selectedTab = tab
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: isSelected ? .bold : .medium))
                Text(label)
                    .font(.system(size: 12, weight: isSelected ? .bold : .semibold))
            }
            .foregroundStyle(isSelected ? (palette.isOutdoorHighContrast ? Color.white : Color.black) : palette.textSecondary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                Group {
                    if isSelected {
                        Capsule().fill(palette.isOutdoorHighContrast ? Color.black : Color.white)
                    } else {
                        Color.clear
                    }
                }
            )
        }
        .buttonStyle(.plain)
    }
}

/// Persistent bar pinned immediately above the 5-slot tab bar while a workout or run is active.
/// Uses `TimelineView(.periodic(from: .now, by: 1.0))` over `restTimerEndsAtEpochMs` so timers
/// never reset across tab switches or `FormulaModal` presentations.
public struct ActiveSessionBar: View {
    @Environment(\.axisPalette) private var palette
    @Environment(ActiveWorkoutStore.self) private var activeWorkoutStore
    @Environment(ActiveRunStore.self) private var activeRunStore

    public let onResumeWorkout: () -> Void
    public let onResumeRun: () -> Void

    public init(onResumeWorkout: @escaping () -> Void, onResumeRun: @escaping () -> Void) {
        self.onResumeWorkout = onResumeWorkout
        self.onResumeRun = onResumeRun
    }

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            HStack(spacing: 10) {
                if activeRunStore.isRunning {
                    Image(systemName: "figure.run")
                        .foregroundStyle(palette.trafficGreen)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(activeRunStore.isPausedByMotion ? "Carrera en pausa automática" : "Carrera activa")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(palette.textPrimary)
                        Text(String(format: "%.2f km · %d pts", activeRunStore.distanceKm, activeRunStore.acceptedPointsCount))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    Button("Volver", action: onResumeRun)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                } else if activeWorkoutStore.isActive {
                    Image(systemName: "dumbbell.fill")
                        .foregroundStyle(palette.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(activeWorkoutStore.restTimerLabel ?? "Sesión de fuerza activa")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(palette.textPrimary)
                        Text(restCountdownLabel(now: context.date))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    Button("Volver", action: onResumeWorkout)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(palette.surfaceElevated)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(palette.hairline)
                    .frame(height: 1)
            }
        }
    }

    private func restCountdownLabel(now: Date) -> String {
        guard let endsAtMs = activeWorkoutStore.restTimerEndsAtEpochMs else {
            return "\(activeWorkoutStore.loggedSetsCount) series registradas"
        }
        let nowMs = Int64(now.timeIntervalSince1970 * 1000.0)
        let remainingSec = max(0, Int((endsAtMs - nowMs) / 1000))
        if remainingSec == 0 {
            return "Descanso listo · \(activeWorkoutStore.loggedSetsCount) series"
        }
        let mins = remainingSec / 60
        let secs = remainingSec % 60
        return String(format: "Descanso %02d:%02d · %d series", mins, secs, activeWorkoutStore.loggedSetsCount)
    }
}

public enum QuickActionDestination: String, Identifiable, Sendable {
    case logMeal
    case coachVoiceText
    case lumbarCheckIn
    case hydration
    case fastedWeight

    public var id: String { rawValue }
}

/// Center `[+]` 5-action Instagram-style modal.
public struct QuickActionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.axisPalette) private var palette
    @Environment(DailyStore.self) private var dailyStore

    public let onSelect: (QuickActionDestination) -> Void

    public init(onSelect: @escaping (QuickActionDestination) -> Void) {
        self.onSelect = onSelect
    }

    public var body: some View {
        NavigationStack {
            List {
                Button {
                    onSelect(.logMeal)
                } label: {
                    Label("Registrar Comida / +1 cda aceite", systemImage: "fork.knife")
                }

                Button {
                    onSelect(.coachVoiceText)
                } label: {
                    Label("Coach por Voz / Texto Rioplatense", systemImage: "mic.fill")
                }

                Button {
                    onSelect(.lumbarCheckIn)
                } label: {
                    Label("Check-in Lumbar (2 taps)", systemImage: "figure.stand")
                }

                Button {
                    dailyStore.addHydrationMl(500)
                    dismiss()
                } label: {
                    Label("Hidratación rápida (+500 ml)", systemImage: "drop.fill")
                }

                Button {
                    onSelect(.fastedWeight)
                } label: {
                    Label("Pesaje en Ayunas (kg)", systemImage: "scalemass.fill")
                }
            }
            .navigationTitle("Acción Rápida")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
}

private struct QuickActionFeatureModal: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.axisPalette) private var palette
    @Environment(DailyStore.self) private var dailyStore

    let destination: QuickActionDestination
    @State private var weightInputKg: Double = 70.0

    var body: some View {
        switch destination {
        case .coachVoiceText:
            CoachView()
        case .lumbarCheckIn:
            LumbarQuickCheckInSheet()
        case .fastedWeight:
            NavigationStack {
                VStack(spacing: 16) {
                    AxisCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Pesaje en Ayunas")
                                .font(AxisTypography.sectionTitle)
                                .foregroundStyle(palette.textPrimary)
                            Stepper(
                                "Peso actual: \(String(format: "%.1f", weightInputKg)) kg",
                                value: $weightInputKg,
                                in: 35...180,
                                step: 0.1
                            )
                            .monospacedDigit()
                            Text("Alimenta la tendencia EMA (28d) y el TDEE Adaptativo (21d).")
                                .font(AxisTypography.caption)
                                .foregroundStyle(palette.textSecondary)
                        }
                    }

                    AxisPrimaryButton("Guardar pesaje", systemImage: "scalemass.fill") {
                        dailyStore.logFastedWeightKg(weightInputKg)
                        dismiss()
                    }
                    Spacer()
                }
                .padding()
                .background(palette.canvas)
                .navigationTitle("Pesaje en Ayunas")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cerrar") { dismiss() }
                    }
                }
                .onAppear {
                    weightInputKg = dailyStore.latestFastedWeightKg ?? dailyStore.snapshot.massKg
                }
            }
        case .logMeal, .hydration:
            EmptyView()
        }
    }
}
