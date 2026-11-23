import SwiftUI
import UniformTypeIdentifiers
import LocalAuthentication
import AxisCore
#if canImport(UIKit)
import UIKit
#endif

/// FaceID-protected (`LAContext`) Non-Diagnostic Biomarker & Fatigue Explorer (`0/6` bar),
/// Level 1 / Level 2 checklists, mandatory `48–72 h` rest + `8–12 h` fast + `7:30–9:00 AM` pre-draw compliance,
/// Argentine unit conversions (`g/L`, `ng/mL`, `ng/dL`, `µg/dL`), Vermeulen Free T,
/// longitudinal molar T/C (`triggersAutoDeload: false`), OCR lab import, and 1-tap `PDFReportService` export.
public struct StudiesView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore

    // Pre-draw protocol inputs
    @State private var hoursSinceLastHardSession: Int = 48
    @State private var fastingHours: Int = 10
    @State private var drawHour24: Int = 8

    // Argentine Lab Unit Converter & Vermeulen / Ferritin / T/C
    @State private var glucoseInput: Double = 0.90
    @State private var glucoseUnit: GlucoseUnit = .gramsPerLiter
    @State private var testosteroneInput: Double = 5.5
    @State private var testosteroneUnit: TestosteroneUnit = .ngPerMl
    @State private var shbgNmolL: Double = 35.0
    @State private var useCustomAlbumin: Bool = false
    @State private var albuminGL: Double = 43.0
    @State private var cortisolInput: Double = 14.0
    @State private var cortisolUnit: CortisolUnit = .ugPerDl
    @State private var vitaminDInput: Double = 32.0
    @State private var vitaminDUnit: VitaminDUnit = .ngPerMl
    @State private var ferritinNgMl: Double = 45.0
    @State private var hasPCRorESR: Bool = false

    // OCR & 1-Tap PDF Export
    @State private var showLabImageImporter: Bool = false
    @State private var ocrCandidates: [ParsedLabAnalyteCandidate] = []
    @State private var exportedPDFURL: URL?
    @State private var exportStatusMessage: String?

    public init() {}

    private var coverageStatus: BiomarkerCoverageStatus {
        BiomarkerEngine.coverageStatus(
            completedAreas: dailyStore.snapshot.completedBiomarkerAreas,
            fatigueWeeks: dailyStore.snapshot.fatigueWeeks
        )
    }

    private var preDrawAudit: PreDrawComplianceAudit {
        BiomarkerEngine.auditPreDrawCompliance(
            hoursSinceLastHardSession: hoursSinceLastHardSession,
            fastingHours: fastingHours,
            drawHour24: drawHour24
        )
    }

    private var convertedGlucoseMgDl: Double {
        BiomarkerEngine.convertGlucoseToMgDl(value: glucoseInput, unit: glucoseUnit)
    }

    private var convertedTestosteroneNmolL: Double {
        BiomarkerEngine.convertTestosteroneToNmolL(value: testosteroneInput, unit: testosteroneUnit)
    }

    private var convertedCortisolNmolL: Double {
        BiomarkerEngine.convertCortisolToNmolL(value: cortisolInput, unit: cortisolUnit)
    }

    private var convertedVitaminDNgMl: Double {
        BiomarkerEngine.convertVitaminDToNgMl(value: vitaminDInput, unit: vitaminDUnit)
    }

    private var freeTResult: VermeulenFreeTestosteroneResult {
        BiomarkerEngine.vermeulenFreeTestosterone(
            totalTNmolL: convertedTestosteroneNmolL,
            shbgNmolL: shbgNmolL,
            albuminGL: useCustomAlbumin ? albuminGL : nil
        )
    }

    private var molarTCResult: MolarTCRatioResult {
        BiomarkerEngine.molarTCRatio(
            testosteroneNmolL: convertedTestosteroneNmolL,
            cortisolNmolL: convertedCortisolNmolL
        )
    }

    private var ferritinAudit: FerritinContextAudit {
        BiomarkerEngine.auditFerritinContext(ferritinNgMl: ferritinNgMl, hasPCRorESR: hasPCRorESR)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: layout.cardSpacing) {
                if container.biometricAuthService.isUnlocked {
                    coverageBannerCard
                    preDrawProtocolCard
                    unitConversionsAndVermeulenCard
                    checklistsCard
                    pdfExportAndOCRCard
                } else {
                    lockedStudiesFaceIDCard
                }
            }
            .padding(.horizontal, layout.horizontalPadding)
            .padding(.vertical, 10)
        }
        .background(palette.canvas)
        .navigationTitle("Estudios (No Diagnóstico)")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $showLabImageImporter,
            allowedContentTypes: [.image],
            allowsMultipleSelection: false
        ) { result in
            handleLabOCRImport(result)
        }
    }

    private var lockedStudiesFaceIDCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "faceid")
                        .font(.largeTitle)
                        .foregroundStyle(palette.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Estudios Protegidos con FaceID")
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                        Text(coverageStatus.bannerTitle)
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                AxisPrimaryButton("Desbloquear Estudios con FaceID / Código", systemImage: "faceid") {
                    Task {
                        _ = await container.biometricAuthService.authenticate(
                            reason: "Desbloquear explorador de biomarcadores y reportes médicos."
                        )
                    }
                }
            }
        }
    }

    private var coverageBannerCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(coverageStatus.bannerTitle)
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge("\(coverageStatus.completed)/\(coverageStatus.total)", systemImage: "checklist")
                }

                ProgressView(value: Double(coverageStatus.completed) / Double(max(1, coverageStatus.total)))
                    .tint(coverageStatus.allowsReassurance ? palette.trafficGreen : palette.trafficYellow)

                Text("Herramienta educativa (No Diagnóstico). Con cobertura < 6/6 no se puede concluir normalidad bioquímica.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                Stepper("Semanas de fatiga reportada: \(dailyStore.snapshot.fatigueWeeks)", value: Binding(
                    get: { dailyStore.snapshot.fatigueWeeks },
                    set: { dailyStore.updateBiomarkerAreas(dailyStore.snapshot.completedBiomarkerAreas, fatigueWeeks: $0) }
                ), in: 0...24)

                ForEach(BiomarkerArea.allCases, id: \.self) { area in
                    let isOn = dailyStore.snapshot.completedBiomarkerAreas.contains(area)
                    Toggle(areaDisplayName(area), isOn: Binding(
                        get: { isOn },
                        set: { enabled in
                            var updated = dailyStore.snapshot.completedBiomarkerAreas
                            if enabled { updated.insert(area) } else { updated.remove(area) }
                            dailyStore.updateBiomarkerAreas(updated)
                        }
                    ))
                }
            }
        }
    }

    private var preDrawProtocolCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Protocolo Pre-Extracción (48–72 h)")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(
                        preDrawAudit.isCompliant ? "Cumple" : "Revisar",
                        systemImage: preDrawAudit.isCompliant ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
                        tint: preDrawAudit.isCompliant ? palette.trafficGreen : palette.trafficYellow
                    )
                }

                Text("Requisitos obligatorios: 48–72 h sin sesión intensa ni carrera exigente, ayuno 8–12 h, extracción 7:30–9:00 AM.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                Stepper("Horas desde última carga intensa: \(hoursSinceLastHardSession) h", value: $hoursSinceLastHardSession, in: 0...120, step: 6)
                Stepper("Horas de ayuno: \(fastingHours) h", value: $fastingHours, in: 0...18)
                Stepper("Hora de extracción: \(drawHour24):00 h", value: $drawHour24, in: 6...16)

                ForEach(preDrawAudit.violations, id: \.self) { msg in
                    Text("• \(msg)")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficYellow)
                }
            }
        }
    }

    private var unitConversionsAndVermeulenCard: some View {
        let testPlausibility = BiomarkerEngine.validatePlausibility(
            analyte: .testosteroneTotal,
            value: testosteroneInput,
            unitLabel: testosteroneUnit.rawValue
        )
        let glucPlausibility = BiomarkerEngine.validatePlausibility(
            analyte: .glucose,
            value: glucoseInput,
            unitLabel: glucoseUnit.rawValue
        )

        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Conversión Unidades Argentinas & Vermeulen")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                HStack {
                    Text("Glucemia: \(String(format: "%.2f", glucoseInput))")
                        .monospacedDigit()
                    Stepper("", value: $glucoseInput, in: 0.3...400.0, step: glucoseUnit == .gramsPerLiter ? 0.05 : 5.0)
                        .labelsHidden()
                    Picker("U", selection: $glucoseUnit) {
                        ForEach(GlucoseUnit.allCases, id: \.self) { u in Text(u.rawValue).tag(u) }
                    }
                    .pickerStyle(.segmented)
                }
                Text(String(format: "Equivalente: %.0f mg/dL", convertedGlucoseMgDl))
                    .font(AxisTypography.caption.monospacedDigit())
                    .foregroundStyle(glucPlausibility.isPlausible ? palette.textSecondary : palette.trafficRed)

                HStack {
                    Text("Testo Total: \(String(format: "%.2f", testosteroneInput))")
                        .monospacedDigit()
                    Stepper("", value: $testosteroneInput, in: 0.2...1500.0, step: testosteroneUnit == .ngPerDl ? 25.0 : 0.5)
                        .labelsHidden()
                    Picker("U", selection: $testosteroneUnit) {
                        ForEach(TestosteroneUnit.allCases, id: \.self) { u in Text(u.rawValue).tag(u) }
                    }
                    .pickerStyle(.segmented)
                }
                if !testPlausibility.isPlausible, let reason = testPlausibility.reason {
                    Text(reason)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficRed)
                }

                Stepper(value: $shbgNmolL, in: 5...150, step: 1.0) {
                    Text("SHBG: \(Int(shbgNmolL)) nmol/L").monospacedDigit()
                }
                Toggle("Ingresar Albúmina medida (si no, 43 g/L)", isOn: $useCustomAlbumin)
                if useCustomAlbumin {
                    Stepper(value: $albuminGL, in: 25...60, step: 0.5) {
                        Text(String(format: "Albúmina: %.1f g/L", albuminGL)).monospacedDigit()
                    }
                }

                HStack(spacing: 14) {
                    AxisMetricReadout(
                        label: "Testo Libre (Vermeulen)",
                        value: String(format: "%.3f", freeTResult.freeTNmolL),
                        unit: "nmol/L",
                        formula: FormulaCatalog.vermeulenFreeT
                    )
                    AxisMetricReadout(
                        label: "Ratio Molar T/C",
                        value: String(format: "%.3f", molarTCResult.ratio)
                    )
                }
                if let warn = freeTResult.warning {
                    Text(warn)
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                }
                Text(molarTCResult.note)
                    .font(.caption2)
                    .foregroundStyle(palette.textSecondary)

                Divider().background(palette.hairline)

                Toggle("Ferritina evaluada con PCR ultrasensible / VSG", isOn: $hasPCRorESR)
                Text(ferritinAudit.note)
                    .font(AxisTypography.caption)
                    .foregroundStyle(ferritinAudit.requiresInflammationMarker ? palette.trafficYellow : palette.trafficGreen)
                Text(String(format: "Vitamina D: %.1f %@ → %.1f ng/mL", vitaminDInput, vitaminDUnit.rawValue, convertedVitaminDNgMl))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private var checklistsCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Checklists Médicos (Nivel 1 y Nivel 2)")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Text("Nivel 1 (12 determinaciones):")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.accent)
                ForEach(BiomarkerEngine.level1Checklist(), id: \.self) { item in
                    Text("• \(item)")
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                }

                Text("Nivel 2 (8 determinaciones):")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.trafficYellow)
                    .padding(.top, 4)
                ForEach(BiomarkerEngine.level2Checklist(), id: \.self) { item in
                    Text("• \(item)")
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
    }

    private var pdfExportAndOCRCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("OCR de Laboratorio & Reporte PDF 1-Tap")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                HStack(spacing: 8) {
                    Button {
                        showLabImageImporter = true
                    } label: {
                        Label("Escanear Foto Lab (OCR)", systemImage: "text.viewfinder")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        generateSinglePagePDF()
                    } label: {
                        Label("Generar PDF 1 Página", systemImage: "doc.richtext.fill")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }

                if !ocrCandidates.isEmpty {
                    ForEach(ocrCandidates) { candidate in
                        Text("\(candidate.analyte.rawValue): \(String(format: "%.2f", candidate.value)) \(candidate.unitLabel) (\(candidate.plausibility.isPlausible ? "Plausible" : (candidate.plausibility.reason ?? "Revisar")))")
                            .font(.caption2)
                            .foregroundStyle(candidate.plausibility.isPlausible ? palette.trafficGreen : palette.trafficYellow)
                    }
                }

                if let pdfURL = exportedPDFURL {
                    ShareLink(item: pdfURL) {
                        Label("Compartir Resumen Clínico PDF", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }

                if let exportStatusMessage {
                    Text(exportStatusMessage)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficGreen)
                }
            }
        }
    }

    private func areaDisplayName(_ area: BiomarkerArea) -> String {
        switch area {
        case .hematologyIron: return "1. Hematología y Hierro (Hemograma + Ferritina/PCR)"
        case .vitaminsMinerals: return "2. Vitaminas y Minerales (D, B12, Folato, Mg, Zn)"
        case .metabolicBone: return "3. Metabólico y Óseo (Glucemia/Insulina, Ca, P, PTH)"
        case .endocrineHormonal: return "4. Endócrino / Hormonal (TSH/T4L, TT/SHBG, Cortisol)"
        case .renalHepaticLipids: return "5. Renal, Hepático y Lípidos"
        case .cardioSleep: return "6. Cardiológico y Sueño (ECG + STOP-BANG)"
        }
    }

    private func generateSinglePagePDF() {
        #if canImport(UIKit)
        let input = ClinicalPDFReportInput(
            snapshot: dailyStore.snapshot,
            prescription: dailyStore.prescription,
            obliquityGuidance: SpineEngine.pelvicObliquityGuidance(leftDeltaMm: 8.0),
            recentPainEntries: ["Último check-in lumbar: \(dailyStore.snapshot.latestPainScore)/10 (\(dailyStore.snapshot.lumbarZone.rawValue.uppercased()))"],
            longitudinalTCRatioNote: String(format: "Ratio molar T/C actual: %.3f (solo tendencia longitudinal)", molarTCResult.ratio)
        )
        do {
            exportedPDFURL = try container.pdfReportService.writeProtectedTemporaryPDF(input: input)
            exportStatusMessage = "PDF clínico de 1 página generado con NSFileProtectionComplete."
        } catch {
            exportStatusMessage = "No se pudo generar el PDF."
        }
        #else
        exportStatusMessage = "Generación PDF disponible en iOS."
        #endif
    }

    private func handleLabOCRImport(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let url = urls.first else { return }
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        #if canImport(UIKit)
        guard let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else { return }
        Task {
            if let lines = try? await container.ocrService.recognizeTextLines(from: image) {
                ocrCandidates = await container.ocrService.parseLabReportAnalytes(lines: lines)
                exportStatusMessage = "OCR de estudio procesado (\(ocrCandidates.count) analitos detectados)."
            }
        }
        #endif
    }
}
