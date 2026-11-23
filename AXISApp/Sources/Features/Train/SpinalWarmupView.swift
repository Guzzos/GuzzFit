import SwiftUI
import AxisCore

/// Guided 4-minute spinal protection warmup (`0.0` fatigue credit, `0.0` hypertrophy set credit):
/// 1. Aplastando la pared (60 s)
/// 2. Levantando el cielo (60 s)
/// 3. Gato-Vaca en rango medio (60 s)
/// 4. McGill Big 3 (60 s)
public struct SpinalWarmupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container

    public let onComplete: () -> Void

    private let routine: SpinalWarmupRoutine = SpineEngine.spinalWarmupRoutine()

    @State private var currentDrillIndex: Int = 0
    @State private var drillEndsAtEpochMs: Int64?
    @State private var isRunningTimer: Bool = false

    public init(onComplete: @escaping () -> Void = {}) {
        self.onComplete = onComplete
    }

    private var currentDrill: SpinalWarmupDrill {
        let idx = min(max(0, currentDrillIndex), max(0, routine.drills.count - 1))
        return routine.drills[idx]
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    AxisCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(StringsESAR.warmupTitle)
                                .font(AxisTypography.sectionTitle)
                                .foregroundStyle(palette.textPrimary)

                            HStack(spacing: 8) {
                                AxisPillBadge(
                                    String(format: "Fatiga: %.1f", routine.fatigueCredit),
                                    systemImage: "waveform.path.ecg",
                                    tint: palette.trafficGreen
                                )
                                AxisPillBadge(
                                    String(format: "Hipertrofia: %.1f", routine.hypertrophySetCredit),
                                    systemImage: "shield.checkmark.fill",
                                    tint: palette.accent
                                )
                            }

                            Text("Duración total: \(routine.totalDurationSeconds / 60) min. No suma fatiga ni volumen al MRV ni al EWMA.")
                                .font(AxisTypography.caption)
                                .foregroundStyle(palette.textSecondary)
                        }
                    }

                    TimelineView(.periodic(from: .now, by: 1.0)) { context in
                        let remaining = remainingSeconds(at: context.date)
                        AxisCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("Bloque \(currentDrillIndex + 1)/\(routine.drills.count)")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(palette.accent)
                                    Spacer()
                                    Text(formatSeconds(remaining))
                                        .font(AxisTypography.heroMetric(outdoor: palette.isOutdoorHighContrast))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.textPrimary)
                                }

                                Text(currentDrill.name)
                                    .font(AxisTypography.sectionTitle)
                                    .foregroundStyle(palette.textPrimary)

                                Text(currentDrill.coachingCue)
                                    .font(AxisTypography.body)
                                    .foregroundStyle(palette.textSecondary)

                                HStack(spacing: 10) {
                                    Button {
                                        startCurrentDrillTimer()
                                    } label: {
                                        Label(isRunningTimer ? "Reiniciar 60 s" : "Iniciar 60 s", systemImage: "play.fill")
                                            .frame(maxWidth: .infinity, minHeight: layout.minTapTarget)
                                    }
                                    .buttonStyle(.borderedProminent)

                                    Button {
                                        advanceDrill()
                                    } label: {
                                        Label(
                                            currentDrillIndex < routine.drills.count - 1 ? "Siguiente" : "Finalizar",
                                            systemImage: "forward.fill"
                                        )
                                        .frame(maxWidth: .infinity, minHeight: layout.minTapTarget)
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        }
                    }

                    AxisCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Secuencia Completa (4 × 60 s)")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.textPrimary)

                            // Explicit reference strings for clear display & clinical audit
                            ForEach(Array(routine.drills.enumerated()), id: \.element.id) { idx, drill in
                                Button {
                                    currentDrillIndex = idx
                                    startCurrentDrillTimer()
                                } label: {
                                    HStack {
                                        Image(systemName: idx < currentDrillIndex ? "checkmark.circle.fill" : (idx == currentDrillIndex ? "record.circle" : "circle"))
                                            .foregroundStyle(idx == currentDrillIndex ? palette.accent : palette.trafficGreen)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(drill.name)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(palette.textPrimary)
                                            Text(drill.coachingCue)
                                                .font(.caption2)
                                                .foregroundStyle(palette.textSecondary)
                                        }
                                        Spacer()
                                        Text("\(drill.durationSeconds)s")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(palette.textSecondary)
                                    }
                                    .padding(.vertical, 4)
                                    .frame(minHeight: layout.minTapTarget)
                                }
                                .buttonStyle(.plain)
                            }

                            Text("Incluye: Aplastando la pared · Levantando el cielo · Gato-Vaca · McGill Big 3")
                                .font(.caption2)
                                .foregroundStyle(palette.textSecondary)
                        }
                    }

                    AxisPrimaryButton("Completar calentamiento e ir a entrenar", systemImage: "checkmark.circle.fill") {
                        dismiss()
                        onComplete()
                    }
                }
                .padding()
            }
            .background(palette.canvas)
            .navigationTitle("Calentamiento 4 min")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }

    private func remainingSeconds(at date: Date) -> Int {
        guard isRunningTimer, let endsAt = drillEndsAtEpochMs else {
            return currentDrill.durationSeconds
        }
        let nowMs = Int64(date.timeIntervalSince1970 * 1000.0)
        return max(0, Int((endsAt - nowMs) / 1000))
    }

    private func startCurrentDrillTimer() {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
        drillEndsAtEpochMs = nowMs + Int64(currentDrill.durationSeconds * 1000)
        isRunningTimer = true
        container.audioCoachService.speakCue("\(currentDrill.name). \(currentDrill.coachingCue)")
    }

    private func advanceDrill() {
        if currentDrillIndex < routine.drills.count - 1 {
            currentDrillIndex += 1
            startCurrentDrillTimer()
        } else {
            dismiss()
            onComplete()
        }
    }

    private func formatSeconds(_ total: Int) -> String {
        String(format: "%02d:%02d", total / 60, total % 60)
    }
}
