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
        let strengthScore = min(1.0, max(0.35, 0.55 + Double(dailyStore.todayWorkouts.count) * 0.08))
        let speedScore = rx.sprintsAllowed ? 0.85 : 0.45
        let hypertrophyScore = min(1.0, max(0.35, rx.weeklyConsistencyPct / 100.0))

        let pillars: [(label: String, value: Double)] = [
            ("Fuerza", strengthScore),
            ("Velocidad", speedScore),
            ("Hipertrofia", hypertrophyScore),
            ("Columna", spineScore),
        ]

        return AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Radar 4 Pilares")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Canvas { context, size in
                    let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                    let radius = min(size.width, size.height) * 0.36
                    let angles: [Double] = [-Double.pi / 2, 0, Double.pi / 2, Double.pi]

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
                    for (idx, item) in pillars.enumerated() {
                        let angle = angles[idx]
                        let r = radius * CGFloat(item.value)
                        let pt = CGPoint(
                            x: center.x + CGFloat(cos(angle)) * r,
                            y: center.y + CGFloat(sin(angle)) * r
                        )
                        if idx == 0 { dataPath.move(to: pt) } else { dataPath.addLine(to: pt) }
                    }
                    dataPath.closeSubpath()
                    context.fill(dataPath, with: .color(palette.accent.opacity(0.28)))
                    context.stroke(dataPath, with: .color(palette.accent), lineWidth: 2.5)
                }
                .frame(height: 170)

                HStack {
                    ForEach(pillars, id: \.label) { p in
                        VStack(spacing: 2) {
                            Text(p.label)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(palette.textSecondary)
                            Text("\(Int((p.value * 100).rounded()))%")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(palette.textPrimary)
                        }
                        .frame(maxWidth: .infinity)
                    }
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
