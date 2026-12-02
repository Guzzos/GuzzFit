import Foundation
import AxisCore
#if canImport(UIKit)
import UIKit
#endif

public struct ClinicalPDFReportInput: Sendable, Equatable {
    public let generatedAt: Date
    public let snapshot: DailySnapshot
    public let prescription: DailyPrescription
    public let obliquityGuidance: PelvicObliquityGuidance
    public let recentPainEntries: [String]
    public let longitudinalTCRatioNote: String?

    public init(
        generatedAt: Date = Date(),
        snapshot: DailySnapshot,
        prescription: DailyPrescription,
        obliquityGuidance: PelvicObliquityGuidance = SpineEngine.pelvicObliquityGuidance(),
        recentPainEntries: [String] = [],
        longitudinalTCRatioNote: String? = nil
    ) {
        self.generatedAt = generatedAt
        self.snapshot = snapshot
        self.prescription = prescription
        self.obliquityGuidance = obliquityGuidance
        self.recentPainEntries = recentPainEntries
        self.longitudinalTCRatioNote = longitudinalTCRatioNote
    }
}

/// Generates a single-page clinical/kinesiologist PDF summary (`No Diagnóstico`) via `UIGraphicsPDFRenderer`.
/// Contains zero personal identifiers and writes temporary exports with `NSFileProtectionComplete`.
public struct PDFReportService: Sendable {
    public init() {}

    #if canImport(UIKit)
    public func renderSinglePageReportData(input: ClinicalPDFReportInput) -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 595, height: 842) // A4
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        let biomarkerCoverage = BiomarkerEngine.coverageStatus(
            completedAreas: input.snapshot.completedBiomarkerAreas,
            fatigueWeeks: input.snapshot.fatigueWeeks
        )
        let level1Count = BiomarkerEngine.level1Checklist().count
        let level2Count = BiomarkerEngine.level2Checklist().count

        return renderer.pdfData { context in
            context.beginPage()
            let margin: CGFloat = 36
            var y: CGFloat = margin
            let contentWidth = pageRect.width - (margin * 2)

            y = drawText(
                "GuzzFit — Resumen Clínico-Deportivo (No Diagnóstico)",
                font: .boldSystemFont(ofSize: 16),
                color: .black,
                rect: CGRect(x: margin, y: y, width: contentWidth, height: 24)
            ) + 6

            let subtitle = "Fecha lógica: \(input.prescription.logicalDate) · Fase \(input.snapshot.phase.rawValue) · Semáforo: \(input.prescription.spineTrafficLight.rawValue.uppercased())"
            y = drawText(
                subtitle,
                font: .systemFont(ofSize: 10, weight: .medium),
                color: .darkGray,
                rect: CGRect(x: margin, y: y, width: contentWidth, height: 18)
            ) + 10

            let phaseLine = """
            Compuertas activas: Pliometría=\(input.prescription.plyometricsAllowed ? "Habilitada" : "Bloqueada") · Sprints=\(input.prescription.sprintsAllowed ? "Habilitados" : "Bloqueados") · Multiplicador volumen=\(Int(input.prescription.volumeMultiplier * 100))%
            Antropometría anónima: \(String(format: "%.1f", input.snapshot.massKg)) kg · \(Int(input.snapshot.heightCm)) cm · Edad \(input.snapshot.ageYears) años
            """
            y = drawText(
                phaseLine,
                font: .systemFont(ofSize: 10),
                color: .black,
                rect: CGRect(x: margin, y: y, width: contentWidth, height: 34)
            ) + 10

            y = drawSectionHeader("1. Perfil Lumbar y Oblicuidad Pélvica", y: y, margin: margin, width: contentWidth)
            let spineText = """
            Último dolor reportado: \(input.snapshot.latestPainScore)/10 (\(input.snapshot.lumbarZone.rawValue.uppercased())) · Check-in 24 h: \(input.snapshot.delayed24hPainScore.map { "\($0)/10" } ?? "Sin registro")
            Oblicuidad pélvica observada: \(input.obliquityGuidance.clinicalNote)
            Banderas clínicas: \(input.prescription.clinicalFlags.isEmpty ? "Sin banderas rojas ni brotes activos." : input.prescription.clinicalFlags.joined(separator: " | "))
            """
            y = drawText(
                spineText,
                font: .systemFont(ofSize: 9.5),
                color: .black,
                rect: CGRect(x: margin, y: y, width: contentWidth, height: 64)
            ) + 10

            y = drawSectionHeader("2. Línea Temporal Dolor vs Carga", y: y, margin: margin, width: contentWidth)
            let painSummary = input.recentPainEntries.isEmpty
                ? "Consistencia semanal: \(Int(input.prescription.weeklyConsistencyPct))% (objetivo ≥ \(Int(input.prescription.weeklyConsistencyTargetPct))%)."
                : input.recentPainEntries.prefix(4).joined(separator: "\n")
            y = drawText(
                painSummary,
                font: .systemFont(ofSize: 9.5),
                color: .black,
                rect: CGRect(x: margin, y: y, width: contentWidth, height: 52)
            ) + 10

            y = drawSectionHeader("3. Explorador de Biomarcadores (No Diagnóstico)", y: y, margin: margin, width: contentWidth)
            let bioSummary = """
            \(biomarkerCoverage.bannerTitle)
            Checklists clínicos disponibles: Nivel 1 (\(level1Count) determinaciones) · Nivel 2 (\(level2Count) determinaciones).
            \(input.longitudinalTCRatioNote ?? "Índice molar T/C utilizado exclusivamente como tendencia longitudinal (sin descarga automática).")
            """
            y = drawText(
                bioSummary,
                font: .systemFont(ofSize: 9.5),
                color: .black,
                rect: CGRect(x: margin, y: y, width: contentWidth, height: 58)
            ) + 14

            let footer = "Documento generado localmente en el dispositivo. No constituye diagnóstico médico ni prescripción farmacológica."
            _ = drawText(
                footer,
                font: .italicSystemFont(ofSize: 8.5),
                color: .gray,
                rect: CGRect(x: margin, y: pageRect.height - 44, width: contentWidth, height: 22)
            )
        }
    }

    public func writeProtectedTemporaryPDF(input: ClinicalPDFReportInput) throws -> URL {
        let data = renderSinglePageReportData(input: input)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("axis-resumen-clinico-\(input.prescription.logicalDate).pdf")
        // NSFileProtectionComplete: protected whenever iPhone is locked.
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    private func drawSectionHeader(_ title: String, y: CGFloat, margin: CGFloat, width: CGFloat) -> CGFloat {
        drawText(
            title,
            font: .boldSystemFont(ofSize: 11.5),
            color: .black,
            rect: CGRect(x: margin, y: y, width: width, height: 18)
        ) + 4
    }

    private func drawText(_ text: String, font: UIFont, color: UIColor, rect: CGRect) -> CGFloat {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2.5
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph,
        ]
        NSString(string: text).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil)
        return rect.maxY
    }
    #endif
}
