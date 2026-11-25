import SwiftUI
import AxisCore

/// Athlete Profile hub displaying the 4-Pillar `Canvas` Radar, FFMI/WHtR summary,
/// and navigation to FaceID-protected `ProgressPhotosView` & `StudiesView`,
/// `EquipmentView`, `BackupsView`, `SettingsView`, and `CoachView`.
public struct ProfileView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(SettingsStore.self) private var settingsStore

    @Binding public var pushBackupsRoute: Bool

    @State private var showCoachSheet: Bool = false
    @State private var selectedAxisIndex: Int = 0
    @State private var selectedHistoryMetric: Int = 0

    public init(pushBackupsRoute: Binding<Bool> = .constant(false)) {
        self._pushBackupsRoute = pushBackupsRoute
    }

    private var ffmi: FFMIResult {
        HypertrophyEngine.normalizedFFMI(
            weightKg: dailyStore.snapshot.massKg,
            heightM: dailyStore.snapshot.heightCm / 100.0,
            bodyFatPct: 14.0,
            method: .usNavy
        )
    }

    private var whtr: Double {
        HypertrophyEngine.whtr(waistCm: 76.0, heightCm: dailyStore.snapshot.heightCm)
    }

    private var biomarkerStatus: BiomarkerCoverageStatus {
        BiomarkerEngine.coverageStatus(
            completedAreas: dailyStore.snapshot.completedBiomarkerAreas,
            fatigueWeeks: dailyStore.snapshot.fatigueWeeks
        )
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: layout.cardSpacing) {
                    athleteHeaderCard
                    fourPillarRadarCard
                    progressHistoryCard
                    bodyMeasurements3DCard
                    navigationSectionsCard
                }
                .padding(.horizontal, layout.horizontalPadding)
                .padding(.vertical, 10)
            }
            .background(palette.canvas)
            .navigationTitle("Lab")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $pushBackupsRoute) {
                BackupsView()
            }
            .sheet(isPresented: $showCoachSheet) {
                CoachView()
            }
        }
    }

    private var athleteHeaderCard: some View {
        let rx = dailyStore.prescription
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Perfil Atlético Anónimo")
                            .font(AxisTypography.sectionTitle)
                            .foregroundStyle(palette.textPrimary)
                        Text("Fase \(dailyStore.snapshot.phase.rawValue) · \(String(format: "%.1f", dailyStore.snapshot.massKg)) kg · \(Int(dailyStore.snapshot.heightCm)) cm · \(dailyStore.snapshot.ageYears) años")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                    AxisTrafficBadge(trafficLight: rx.spineTrafficLight)
                }

                HStack(spacing: 14) {
                    AxisMetricReadout(
                        label: "FFMI Norm",
                        value: String(format: "%.1f ± %.1f", ffmi.ffmiNormalized, ffmi.uncertaintyBand),
                        formula: FormulaCatalog.ffmiKouri
                    )
                    AxisMetricReadout(
                        label: "WHtR",
                        value: String(format: "%.2f", whtr)
                    )
                    AxisMetricReadout(
                        label: "Consistencia",
                        value: "\(Int(rx.weeklyConsistencyPct.rounded()))%",
                        unit: "/ 80%"
                    )
                }
            }
        }
    }

    private var fourPillarRadarCard: some View {
        let rx = dailyStore.prescription
        let spineScore = rx.spineTrafficLight == .green ? 0.90 : (rx.spineTrafficLight == .yellow ? 0.60 : 0.25)
        let strengthScore = min(1.0, max(0.35, 0.62 + Double(dailyStore.todayWorkouts.count) * 0.08))
        let muscleScore = min(1.0, max(0.40, ffmi.ffmiNormalized / 25.0))
        let speedScore = rx.sprintsAllowed ? 0.85 : 0.45
        let jumpScore = rx.plyometricsAllowed ? 0.82 : 0.42
        let enduranceScore = min(1.0, max(0.35, rx.weeklyConsistencyPct / 100.0))

        let axes: [(label: String, value: Double, detail: String)] = [
            ("Fuerza", strengthScore, "Fuerza relativa (e1RM) y progresión semanal"),
            ("Músculo", muscleScore, "Masa magra (FFMI \(String(format: "%.1f", ffmi.ffmiNormalized)) / límite natural)"),
            ("Velocidad", speedScore, rx.sprintsAllowed ? "Sprint 20m y Vmax desbloqueados" : "Base aeróbica · Sprints en Fase 2"),
            ("Salto", jumpScore, rx.plyometricsAllowed ? "Potencia vertical CMJ (240 fps)" : "Fuerza base · Pliometría en Fase 2"),
            ("Resistencia", enduranceScore, "Capacidad aeróbica y consistencia semanal"),
            ("Columna", spineScore, "Estabilidad y tolerancia lumbar L1–S1"),
        ]

        let activeAxis = axes[min(max(0, selectedAxisIndex), axes.count - 1)]

        return AxisCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Perfil de Capacidades")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text("\(Int((activeAxis.value * 100).rounded()))%")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(palette.accent)
                }

                Canvas { context, size in
                    let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                    let radius = min(size.width, size.height) * 0.34
                    let count = axes.count
                    let angles: [Double] = (0..<count).map { i in
                        -Double.pi / 2.0 + (Double(i) * 2.0 * Double.pi / Double(count))
                    }

                    for ring in [0.25, 0.5, 0.75, 1.0] {
                        var ringPath = Path()
                        for (idx, angle) in angles.enumerated() {
                            let pt = CGPoint(
                                x: center.x + CGFloat(cos(angle) * Double(radius) * ring),
                                y: center.y + CGFloat(sin(angle) * Double(radius) * ring)
                            )
                            if idx == 0 { ringPath.move(to: pt) } else { ringPath.addLine(to: pt) }
                        }
                        ringPath.closeSubpath()
                        context.stroke(ringPath, with: .color(palette.hairline), lineWidth: 1)
                    }

                    for angle in angles {
                        var axis = Path()
                        axis.move(to: center)
                        axis.addLine(to: CGPoint(
                            x: center.x + CGFloat(cos(angle)) * radius,
                            y: center.y + CGFloat(sin(angle)) * radius
                        ))
                        context.stroke(axis, with: .color(palette.hairline), lineWidth: 1)
                    }

                    var dataPath = Path()
                    for (idx, item) in axes.enumerated() {
                        let angle = angles[idx]
                        let r = radius * CGFloat(item.value)
                        let pt = CGPoint(
                            x: center.x + CGFloat(cos(angle)) * r,
                            y: center.y + CGFloat(sin(angle)) * r
                        )
                        if idx == 0 { dataPath.move(to: pt) } else { dataPath.addLine(to: pt) }
                    }
                    dataPath.closeSubpath()
                    context.fill(dataPath, with: .color(palette.accent.opacity(0.24)))
                    context.stroke(dataPath, with: .color(palette.accent), lineWidth: 2.2)

                    for (idx, item) in axes.enumerated() {
                        let angle = angles[idx]
                        let r = radius * CGFloat(item.value)
                        let pt = CGPoint(
                            x: center.x + CGFloat(cos(angle)) * r,
                            y: center.y + CGFloat(sin(angle)) * r
                        )
                        let dotRect = CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8)
                        context.fill(
                            Path(ellipseIn: dotRect),
                            with: .color(idx == selectedAxisIndex ? Color.white : palette.accent)
                        )
                    }
                }
                .frame(height: 195)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(Array(axes.enumerated()), id: \.offset) { idx, item in
                        Button {
                            selectedAxisIndex = idx
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.label)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(idx == selectedAxisIndex ? palette.textPrimary : palette.textSecondary)
                                Text("\(Int((item.value * 100).rounded()))%")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(idx == selectedAxisIndex ? palette.accent : palette.textPrimary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(idx == selectedAxisIndex ? palette.surfaceElevated : palette.canvas.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(idx == selectedAxisIndex ? palette.accent.opacity(0.6) : palette.hairline, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text("\(activeAxis.label): \(activeAxis.detail)")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private var progressHistoryCard: some View {
        let metrics: [(title: String, value: String, series: [Double])] = [
            ("Fuerza", "1.15× BW", [0.58, 0.62, 0.65, 0.68, 0.72, 0.75]),
            ("Salto", "38.4 cm", [0.46, 0.49, 0.52, 0.53, 0.56, 0.58]),
            ("Peso", String(format: "%.1f kg", dailyStore.snapshot.massKg), [0.68, 0.69, 0.69, 0.70, 0.70, 0.70]),
            ("Columna", dailyStore.prescription.spineTrafficLight == .green ? "Óptima" : "Cuidado", [0.65, 0.72, 0.78, 0.84, 0.88, 0.92]),
        ]
        let cur = metrics[min(max(0, selectedHistoryMetric), metrics.count - 1)]

        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Historial de Progreso")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text(cur.value)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(palette.accent)
                }

                HStack(spacing: 6) {
                    ForEach(Array(metrics.enumerated()), id: \.offset) { idx, item in
                        Button {
                            selectedHistoryMetric = idx
                        } label: {
                            Text(item.title)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(idx == selectedHistoryMetric ? Color.white : palette.textSecondary)
                                .frame(maxWidth: .infinity, minHeight: 32)
                                .background(idx == selectedHistoryMetric ? palette.accent : palette.surfaceElevated)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Canvas { context, size in
                    let pts = cur.series
                    guard pts.count >= 2 else { return }
                    var line = Path()
                    for (idx, val) in pts.enumerated() {
                        let x = size.width * CGFloat(idx) / CGFloat(pts.count - 1)
                        let y = size.height * (1.0 - CGFloat(val)) * 0.8 + size.height * 0.1
                        if idx == 0 { line.move(to: CGPoint(x: x, y: y)) }
                        else { line.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    context.stroke(line, with: .color(palette.accent), lineWidth: 2.5)
                }
                .frame(height: 82)
            }
        }
    }

    private var bodyMeasurements3DCard: some View {
        @Bindable var settings = settingsStore
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Medidas Corporales (Cuerpo 3D)")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(
                        settings.bodyMeasurements.isCustom ? "Calibrado" : "Genérico",
                        systemImage: "figure.stand",
                        tint: settings.bodyMeasurements.isCustom ? palette.trafficGreen : palette.textSecondary
                    )
                }

                Stepper("Altura: \(Int(settings.bodyMeasurements.heightCm)) cm", value: $settings.bodyMeasurements.heightCm, in: 145...210, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Pecho: \(Int(settings.bodyMeasurements.chestCm)) cm", value: $settings.bodyMeasurements.chestCm, in: 75...135, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Cintura: \(Int(settings.bodyMeasurements.waistCm)) cm", value: $settings.bodyMeasurements.waistCm, in: 60...120, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Brazo: \(Int(settings.bodyMeasurements.armCm)) cm", value: $settings.bodyMeasurements.armCm, in: 22...52, step: 1)
                    .font(.caption.weight(.semibold))
                Stepper("Muslo: \(Int(settings.bodyMeasurements.thighCm)) cm", value: $settings.bodyMeasurements.thighCm, in: 38...78, step: 1)
                    .font(.caption.weight(.semibold))

                HStack(spacing: 8) {
                    Button("Aplicar al 3D") {
                        settings.bodyMeasurements.isCustom = true
                    }
                    .buttonStyle(.borderedProminent)
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity, minHeight: 40)

                    Button("Usar Genérico") {
                        settings.bodyMeasurements = .genericMaleDefault
                    }
                    .buttonStyle(.bordered)
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity, minHeight: 40)
                }
            }
        }
    }

    private var navigationSectionsCard: some View {
        AxisCard {
            VStack(spacing: 4) {
                NavigationLink {
                    AthleticsLabView()
                } label: {
                    navRow(
                        title: "Athletics Lab · 240 fps & SNC",
                        subtitle: "MyJump 2 · Sargent · MySprint · Finger-Tap 10s",
                        systemImage: "video.badge.waveform.fill",
                        tint: palette.accent
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                NavigationLink {
                    StudiesView()
                } label: {
                    navRow(
                        title: "Estudios y Biomarcadores (\(biomarkerStatus.completed)/\(biomarkerStatus.total))",
                        subtitle: "FaceID · No Diagnóstico · PDF 1-tap",
                        systemImage: "cross.case.fill",
                        tint: palette.trafficYellow
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                NavigationLink {
                    ProgressPhotosView()
                } label: {
                    navRow(
                        title: "Fotos de Progreso (FaceID + Ghost)",
                        subtitle: "PrivateVaultStorage · Silueta guía",
                        systemImage: "person.crop.rectangle.stack.fill",
                        tint: palette.accent
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                NavigationLink {
                    EquipmentView()
                } label: {
                    navRow(
                        title: "Equipamiento (\(settingsStore.selectedEquipmentProfile.name))",
                        subtitle: "Casa 7.5–67.5 kg · Gimnasio · Parque",
                        systemImage: "dumbbell.fill",
                        tint: palette.trafficGreen
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                NavigationLink {
                    BackupsView()
                } label: {
                    navRow(
                        title: "Backups Cifrados (.axisbackup) y SideStore",
                        subtitle: "AES-256-GCM · Bookmark carpeta · 7d refresh",
                        systemImage: "externaldrive.badge.checkmark",
                        tint: palette.accent
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                NavigationLink {
                    SettingsView()
                } label: {
                    navRow(
                        title: "Ajustes (04:00 AM Cutoff · BYOK Gemini)",
                        subtitle: "Keychain seguro · Tema exterior · Onboarding",
                        systemImage: "gearshape.fill",
                        tint: palette.textSecondary
                    )
                }
                .buttonStyle(.plain)

                Divider().background(palette.hairline)

                Button {
                    showCoachSheet = true
                } label: {
                    navRow(
                        title: "Abrir AXIS Coach",
                        subtitle: "Dictado Rioplatense · Undo 8s · PII Scrubbed",
                        systemImage: "bubble.left.and.text.bubble.right.fill",
                        tint: palette.accent
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func navRow(title: String, subtitle: String, systemImage: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Text(subtitle)
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.vertical, 8)
        .frame(minHeight: layout.minTapTarget)
    }
}
