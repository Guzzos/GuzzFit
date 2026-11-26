import Foundation

public enum MeasurementKind: String, Codable, Sendable, CaseIterable {
    case weightKg = "weight"
    case heightCm = "height"
    case neckCm = "neck"
    case chestCm = "chest"
    case shouldersCm = "shoulders"
    case waistCm = "waist"
    case hipsCm = "hips"
    case armCm = "arm"
    case thighCm = "thigh"
    case calfCm = "calf"
    case wristCm = "wrist"
    case ankleCm = "ankle"
    case cmjCm = "cmj"
    case sargentCm = "sargent"
    case sprint20s = "sprint20"
    case e1rmKg = "e1rm"
    case restingHrBpm = "resting_hr"
}

public enum MeasurementPlausibilityStatus: String, Codable, Sendable, Equatable {
    case accept
    case confirmed
}

public struct MeasurementEvent: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var logicalDate: String
    public var recordedAtMs: Int64
    public var kind: MeasurementKind
    public var value: Double
    public var unit: String
    public var source: String
    public var plausibility: MeasurementPlausibilityStatus
    public var protocolNote: String?

    public init(
        id: String = UUID().uuidString,
        logicalDate: String,
        recordedAtMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        kind: MeasurementKind,
        value: Double,
        unit: String,
        source: String = "manual",
        plausibility: MeasurementPlausibilityStatus = .accept,
        protocolNote: String? = nil
    ) {
        self.id = id
        self.logicalDate = logicalDate
        self.recordedAtMs = recordedAtMs
        self.kind = kind
        self.value = value
        self.unit = unit
        self.source = source
        self.plausibility = plausibility
        self.protocolNote = protocolNote
    }
}

public enum PlausibilityVerdict: Sendable, Equatable {
    case accept
    case confirm(reason: String)
    case reject(reason: String)
}

/// Evaluates whether anthropometric changes are physiologically plausible,
/// distinguishing hard errors (e.g. +10 kg in 24 h) from large changes requiring confirmation.
public enum PlausibilityEngine: Sendable {
    public static func evaluateWeight(
        newKg: Double,
        at: Date,
        history: [MeasurementEvent]
    ) -> PlausibilityVerdict {
        guard newKg >= 30.0 && newKg <= 220.0 else {
            return .reject(reason: "Peso fuera de rango fisiológico (30–220 kg).")
        }

        let sorted = history
            .filter { $0.kind == .weightKg }
            .sorted { $0.recordedAtMs < $1.recordedAtMs }
        guard let latest = sorted.last else {
            return .accept
        }

        let nowMs = Int64(at.timeIntervalSince1970 * 1000)
        let days = max(0.0, Double(nowMs - latest.recordedAtMs) / 86_400_000.0)
        let delta = newKg - latest.value
        let absDelta = abs(delta)

        if days <= 1.5 {
            if absDelta > 5.0 {
                return .reject(reason: "Variación de \(String(format: "%+.1f", delta)) kg en menos de 24 h no es fisiológicamente posible. Revisá el dato.")
            }
            if absDelta > 2.0 {
                return .confirm(reason: "Cambio de \(String(format: "%+.1f", delta)) kg respecto a ayer. ¿Te pesaste con ropa u otra balanza?")
            }
        } else {
            let weeks = max(1.0 / 7.0, days / 7.0)
            let ratePerWeek = delta / weeks
            let pctPerWeek = (delta / max(1.0, latest.value)) * 100.0 / weeks
            if days >= 14.0 && (pctPerWeek > 1.0 || delta > 2.6 * (days / 30.0)) {
                return .confirm(reason: "Ritmo de \(String(format: "%+.2f", ratePerWeek)) kg/sem supera la ganancia magra esperada; gran parte puede ser agua o grasa. ¿Confirmás?")
            }
            if absDelta > 15.0 && days < 35.0 {
                return .reject(reason: "Cambio de \(String(format: "%+.1f", delta)) kg en \(Int(days)) días excede los límites fisiológicos.")
            }
        }

        return .accept
    }

    public static func evaluateHeight(
        newCm: Double,
        ageYears: Int,
        history: [MeasurementEvent]
    ) -> PlausibilityVerdict {
        guard newCm >= 120.0 && newCm <= 230.0 else {
            return .reject(reason: "Altura fuera de rango (120–230 cm).")
        }
        guard let latest = history.filter({ $0.kind == .heightCm }).sorted(by: { $0.recordedAtMs < $1.recordedAtMs }).last else {
            return .accept
        }
        let delta = newCm - latest.value
        if delta < -1.0 {
            return .reject(reason: "Una baja de altura > 1 cm indica error de medición. Medite descalzo contra la pared.")
        }
        if ageYears >= 20 && delta > 1.5 {
            return .confirm(reason: "Cambio de +\(String(format: "%.1f", delta)) cm en adulto. ¿Confirmás la nueva medición?")
        }
        if ageYears < 20 && delta > 4.0 {
            return .confirm(reason: "Salto de +\(String(format: "%.1f", delta)) cm en estatura. ¿Confirmás la medición?")
        }
        return .accept
    }

    public static func evaluateMeasurement(
        kind: MeasurementKind,
        value: Double,
        ageYears: Int,
        at: Date,
        history: [MeasurementEvent]
    ) -> PlausibilityVerdict {
        switch kind {
        case .weightKg:
            return evaluateWeight(newKg: value, at: at, history: history)
        case .heightCm:
            return evaluateHeight(newCm: value, ageYears: ageYears, history: history)
        case .waistCm:
            guard value >= 50.0 && value <= 150.0 else {
                return .reject(reason: "Cintura fuera de rango (50–150 cm).")
            }
            if let last = history.filter({ $0.kind == .waistCm }).last, abs(value - last.value) > 8.0 {
                return .confirm(reason: "Cambio de \(String(format: "%+.1f", value - last.value)) cm en cintura. Medí en ayunas a la altura del ombligo sin apretar.")
            }
            return .accept
        case .neckCm:
            return (value >= 25.0 && value <= 60.0) ? .accept : .reject(reason: "Cuello fuera de rango (25–60 cm).")
        case .chestCm:
            return (value >= 65.0 && value <= 160.0) ? .accept : .reject(reason: "Pecho fuera de rango (65–160 cm).")
        case .shouldersCm:
            return (value >= 75.0 && value <= 165.0) ? .accept : .reject(reason: "Hombros fuera de rango (75–165 cm).")
        case .hipsCm:
            return (value >= 65.0 && value <= 160.0) ? .accept : .reject(reason: "Cadera fuera de rango (65–160 cm).")
        case .armCm:
            return (value >= 18.0 && value <= 60.0) ? .accept : .reject(reason: "Brazo fuera de rango (18–60 cm).")
        case .thighCm:
            return (value >= 32.0 && value <= 95.0) ? .accept : .reject(reason: "Muslo fuera de rango (32–95 cm).")
        case .calfCm:
            return (value >= 22.0 && value <= 60.0) ? .accept : .reject(reason: "Gemelo fuera de rango (22–60 cm).")
        case .wristCm:
            return (value >= 12.0 && value <= 25.0) ? .accept : .reject(reason: "Muñeca fuera de rango (12–25 cm).")
        case .ankleCm:
            return (value >= 16.0 && value <= 32.0) ? .accept : .reject(reason: "Tobillo fuera de rango (16–32 cm).")
        case .cmjCm, .sargentCm:
            return (value >= 10.0 && value <= 115.0) ? .accept : .reject(reason: "Salto fuera de rango fisiológico (10–115 cm).")
        case .sprint20s:
            return (value >= 2.2 && value <= 7.0) ? .accept : .reject(reason: "Tiempo 20 m fuera de rango (2.2–7.0 s).")
        case .e1rmKg:
            return (value >= 5.0 && value <= 350.0) ? .accept : .reject(reason: "Carga e1RM fuera de rango (5–350 kg).")
        case .restingHrBpm:
            return (value >= 35.0 && value <= 120.0) ? .accept : .reject(reason: "FC reposo fuera de rango (35–120 lpm).")
        }
    }

    /// 7-day rolling weight trend suppressing daily water/glycogen noise.
    public static func rolling7DayWeightKg(history: [MeasurementEvent], now: Date = Date()) -> Double? {
        let weights = history.filter { $0.kind == .weightKg }.sorted { $0.recordedAtMs < $1.recordedAtMs }
        guard !weights.isEmpty else { return nil }
        let cutoffMs = Int64(now.timeIntervalSince1970 * 1000) - 7 * 86_400_000
        let recent = weights.filter { $0.recordedAtMs >= cutoffMs }
        let slice = recent.isEmpty ? [weights.last!] : recent
        return slice.reduce(0.0) { $0 + $1.value } / Double(slice.count)
    }
}
