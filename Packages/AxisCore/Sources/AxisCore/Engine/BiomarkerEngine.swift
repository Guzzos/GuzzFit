import Foundation

/// Non-Diagnostic Fatigue & Biomarker Explorer (`0/6` coverage bar):
/// - Explicit Level 1 & Level 2 checklists
/// - Pre-draw protocol & Ferritin inflammation confounder audit
/// - Argentine lab unit conversions + plausibility sanity checks
/// - Vermeulen (1999) quadratic Free Testosterone & longitudinal molar T/C ratio
public enum BiomarkerEngine: Sendable {
    public static func coverageStatus(
        completedAreas: Set<BiomarkerArea>,
        fatigueWeeks: Int = 0
    ) -> BiomarkerCoverageStatus {
        let completed = completedAreas.count
        let total = BiomarkerArea.allCases.count
        let allowsReassurance = (completed == total)
        let suggestsWorkup = (fatigueWeeks >= 2 && completed < total)

        return BiomarkerCoverageStatus(
            completed: completed,
            total: total,
            allowsReassurance: allowsReassurance,
            suggestsMedicalWorkup: suggestsWorkup,
            bannerTitle: StringsESAR.biomarkerBanner(completed: completed, total: total)
        )
    }

    public static func level1Checklist() -> [String] {
        [
            "Hemograma completo",
            "Ferritina + Hierro sérico + Sat. Transferrina + PCR ultrasensible / VSG",
            "Vitamina D (25-OH)",
            "Vitamina B12 + Ácido Fólico",
            "TSH + T4 Libre + T3 Libre",
            "Glucemia + Insulina basal (HOMA-IR)",
            "Metabolismo Óseo (Calcio, Fósforo, PTH, FAL)",
            "Serología Celíaca (Anti-tTG IgA + IgA total)",
            "Perfil Lipídico completo",
            "Creatinina / Cistatina C (si suplementa creatina)",
            "Hepatograma + GGT (diferencia origen muscular vs hepático)",
            "Orina completa",
        ]
    }

    public static func level2Checklist() -> [String] {
        [
            "Testosterona Total + SHBG + Albúmina (Fórmula Vermeulen)",
            "Cortisol sérico 8:00 AM",
            "LH / FSH / Prolactina",
            "CPK (Creatina Fosfoquinasa)",
            "Magnesio sérico/eritrocitario",
            "Zinc sérico",
            "ECG / Ergometría de valoración cardiológica",
            "Screening de Apnea del Sueño (STOP-BANG / Epworth)",
        ]
    }

    public static func convertGlucoseToMgDl(value: Double, unit: GlucoseUnit) -> Double {
        switch unit {
        case .gramsPerLiter: return value * 100.0
        case .mgPerDl: return value
        }
    }

    public static func convertTestosteroneToNmolL(value: Double, unit: TestosteroneUnit) -> Double {
        switch unit {
        case .ngPerMl: return value * 3.467
        case .ngPerDl: return value * 0.03467
        case .nmolPerL: return value
        }
    }

    public static func convertVitaminDToNgMl(value: Double, unit: VitaminDUnit) -> Double {
        switch unit {
        case .nmolPerL: return value / 2.496
        case .ngPerMl: return value
        }
    }

    public static func convertCortisolToNmolL(value: Double, unit: CortisolUnit) -> Double {
        switch unit {
        case .ugPerDl: return value * 27.59
        case .nmolPerL: return value
        }
    }

    public static func convertVitaminB12ToPmolL(value: Double, unit: VitaminB12Unit) -> Double {
        switch unit {
        case .pgPerMl: return value * 0.7378
        case .pmolPerL: return value
        }
    }

    public static func vermeulenFreeTestosteroneNmolL(
        totalTNmolL: Double,
        shbgNmolL: Double,
        albuminGL: Double = 43.0
    ) -> Double {
        guard totalTNmolL > 0, shbgNmolL >= 0, albuminGL > 0 else { return 0.0 }
        // Vermeulen et al. (1999):
        // K_t = 1.0 L/nmol (1e9 L/mol), K_a = 3.6e4 L/mol, MW_alb = 69000 g/mol
        // N = 1 + (K_a / MW_alb) * Alb(g/L)
        // K_t * N * FT^2 + (N + K_t * (SHBG - TT)) * FT - TT = 0
        let kT = 1.0
        let kAlbOverMW = 3.6e4 / 69000.0
        let n = 1.0 + kAlbOverMW * albuminGL
        let a = kT * n
        let b = n + kT * (shbgNmolL - totalTNmolL)
        let c = -totalTNmolL
        let discriminant = max(0.0, b * b - 4.0 * a * c)
        return max(0.0, (-b + sqrt(discriminant)) / (2.0 * a))
    }

    public static func vermeulenFreeTestosterone(
        totalTNmolL: Double,
        shbgNmolL: Double,
        albuminGL: Double?
    ) -> VermeulenFreeTestosteroneResult {
        let usedDefault = (albuminGL == nil)
        let alb = albuminGL ?? 43.0
        let ft = vermeulenFreeTestosteroneNmolL(
            totalTNmolL: totalTNmolL,
            shbgNmolL: shbgNmolL,
            albuminGL: alb
        )
        return VermeulenFreeTestosteroneResult(
            freeTNmolL: ft,
            usedDefaultAlbumin: usedDefault,
            albuminUsedGL: alb,
            warning: usedDefault
                ? "Albúmina no ingresada: se usó valor de referencia 43 g/L."
                : nil
        )
    }

    public static func molarTCRatio(
        testosteroneNmolL: Double,
        cortisolNmolL: Double
    ) -> MolarTCRatioResult {
        let ratio = cortisolNmolL > 0 ? max(0.0, testosteroneNmolL / cortisolNmolL) : 0.0
        return MolarTCRatioResult(
            ratio: ratio,
            triggersAutoDeload: false,
            note: "Índice molar T/C exclusivamente para tendencia longitudinal; nunca gatilla descarga automática por una muestra aislada."
        )
    }

    public static func validatePlausibility(
        analyte: BiomarkerAnalyte,
        value: Double,
        unitLabel: String
    ) -> BiomarkerPlausibilityResult {
        guard value >= 0, value.isFinite else {
            return BiomarkerPlausibilityResult(isPlausible: false, reason: "Valor negativo inválido.")
        }
        let u = unitLabel.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch analyte {
        case .testosteroneTotal:
            if u == "ng/dl" && (value < 20.0 || value > 2000.0) {
                return BiomarkerPlausibilityResult(
                    isPlausible: false,
                    reason: "Valor \(value) ng/dL implausible (posible confusión con ng/mL o nmol/L)."
                )
            }
            if u == "ng/ml" && (value < 0.2 || value > 25.0) {
                return BiomarkerPlausibilityResult(
                    isPlausible: false,
                    reason: "Valor \(value) ng/mL fuera de rango esperado."
                )
            }
            if u == "nmol/l" && (value < 0.5 || value > 87.0) {
                return BiomarkerPlausibilityResult(
                    isPlausible: false,
                    reason: "Valor \(value) nmol/L fuera de rango fisiológico esperado (0.5–87.0 nmol/L)."
                )
            }
        case .glucose:
            if u == "mg/dl" && (value < 20.0 || value > 600.0) {
                return BiomarkerPlausibilityResult(
                    isPlausible: false,
                    reason: "Glucemia \(value) mg/dL implausible (¿ingresado en g/L?)."
                )
            }
            if u == "g/l" && (value < 0.2 || value > 6.0) {
                return BiomarkerPlausibilityResult(
                    isPlausible: false,
                    reason: "Glucemia \(value) g/L fuera de rango esperado."
                )
            }
        default:
            break
        }
        return BiomarkerPlausibilityResult(isPlausible: true, reason: nil)
    }

    public static func auditFerritinContext(
        ferritinNgMl: Double,
        hasPCRorESR: Bool
    ) -> FerritinContextAudit {
        FerritinContextAudit(
            requiresInflammationMarker: !hasPCRorESR,
            note: hasPCRorESR
                ? "Ferritina evaluada junto a marcador inflamatorio."
                : "Ferritina es reactante de fase aguda: requiere PCR ultrasensible / VSG para descartar falsa normalidad."
        )
    }

    public static func auditPreDrawCompliance(
        hoursSinceLastHardSession: Int,
        fastingHours: Int,
        drawHour24: Int
    ) -> PreDrawComplianceAudit {
        var violations: [String] = []
        if hoursSinceLastHardSession < 48 {
            violations.append("Menos de 48–72 h de reposo previo (confunde CPK, GOT y perfil hormonal).")
        }
        if !(8...12).contains(fastingHours) {
            violations.append("Ayuno fuera de ventana recomendada (8–12 h).")
        }
        if !(7...9).contains(drawHour24) {
            violations.append("Horario de extracción fuera de ventana matinal (7:30–9:00 AM).")
        }
        return PreDrawComplianceAudit(
            isCompliant: violations.isEmpty,
            violations: violations
        )
    }
}
