import SwiftUI
import Observation
import AxisCore

@main
public struct GuzzFitApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var container = AppContainer()

    public init() {}

    public var body: some Scene {
        WindowGroup {
            rootView
                .preferredColorScheme(container.settingsStore.isOutdoorHighContrast ? .light : .dark)
                .environment(container)
                .environment(container.dailyStore)
                .environment(container.activeWorkoutStore)
                .environment(container.activeRunStore)
                .environment(container.settingsStore)
                .environment(
                    \.axisPalette,
                    container.settingsStore.isOutdoorHighContrast ? .outdoorHighContrast : .oledDark
                )
                .onOpenURL { url in
                    container.handleOpenURL(url)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        Task { @MainActor in
                            await container.handleDidBecomeActive()
                        }
                    } else if newPhase == .background {
                        container.handleDidEnterBackground()
                    }
                }
                .sheet(item: Bindable(container.deepLinkRouter).activeSheet) { sheet in
                    switch sheet {
                    case .sleepWakeConfirm:
                        SleepWakeConfirmSheet()
                            .environment(container.dailyStore)
                    case .spineCheckIn24h:
                        Delayed24hSpineSheet(dailyStore: container.dailyStore)
                    }
                }
        }
    }

    @ViewBuilder
    private var rootView: some View {
        if let recoveryState = container.databaseRecovery {
            DatabaseRecoveryView(
                state: recoveryState,
                cryptoBackupService: container.cryptoBackupService,
                onRetry: { container.retryDatabaseBoot() },
                onRollbackBak: { container.rollbackDatabaseFromBackup() },
                onResetConfirmed: { container.resetUserDatabaseFromScratch() }
            )
        } else if !container.settingsStore.hasCompletedOnboarding && !CommandLine.arguments.contains("-SkipOnboarding") {
            OnboardingFlow(
                dailyStore: container.dailyStore,
                settingsStore: container.settingsStore
            )
        } else {
            MainTabView()
        }
    }
}

private struct Delayed24hSpineSheet: View {
    @Environment(\.dismiss) private var dismiss
    let dailyStore: DailyStore
    @State private var pain24h: Int = 0
    @State private var redFlags = RedFlagChecklist()

    var body: some View {
        NavigationStack {
            Form {
                Section("Check-in lumbar 24 h") {
                    Stepper("Dolor diferido: \(pain24h)/10", value: $pain24h, in: 0...10)
                    Toggle("Dolor irradiado a pierna", isOn: $redFlags.radiatingLegPain)
                    Toggle("Hormigueo / parestesias", isOn: $redFlags.paresthesia)
                    Toggle("Debilidad motora", isOn: $redFlags.motorWeakness)
                }
                Section {
                    Button("Guardar check-in 24 h") {
                        dailyStore.recordDelayed24hCheckIn(pain24h: pain24h, redFlags: redFlags)
                        dismiss()
                    }
                }
            }
            .navigationTitle("Check-in 24 h")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
}
