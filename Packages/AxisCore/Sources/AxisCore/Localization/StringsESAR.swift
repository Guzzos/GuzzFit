import Foundation

/// Centralized Rioplatense Spanish clinical, coaching, and safety copy.
public enum StringsESAR: Sendable {
    public static let warmupTitle = "Calentamiento Espinal Guiado (4 min)"
    public static let drillAplastando = "Aplastando la pared"
    public static let drillLevantando = "Levantando el cielo"
    public static let drillGatoVaca = "Gato-Vaca (rango medio)"
    public static let drillMcGillBig3 = "McGill Big 3 (Curl-up, Side Plank, Bird-Dog)"

    public static let redStopMessage =
        "Semáforo ROJO STOP: suspender carga espinal, saltos y carrera. Priorizar descarga y valoración clínica."
    public static let yellowTrafficMessage =
        "Semáforo AMARILLO: -30% de volumen, bloquear extensión facetaria >= 2, carga axial >= 2 e impacto."
    public static let greenTrafficMessage =
        "Semáforo VERDE: plan habilitado según fase y compuertas vigentes."

    public static let delayedFlareYellowMessage =
        "Check-in 24 h: dolor diferido >= 2/10 detectado. Se reduce volumen de la próxima sesión (-30%)."
    public static let delayedFlareRedMessage =
        "Check-in 24 h: brote significativo o bandera roja. Suspender carga e impacto."
    public static let delayedClearMessage =
        "Check-in 24 h sin brotes diferidos."

    public static func obliquityClinicalNote(leftDeltaMm: Double) -> String {
        let formatted = String(format: "%.1f", leftDeltaMm)
        return "Oblicuidad pélvica ~\(formatted) mm pendiente de valoración clínica; telemetría discordante. Registrar uso de plantilla sin sobrecarga asimétrica automática."
    }

    public static func calibratingBaselineBanner(day: Int) -> String {
        "Calibrando línea base (día \(day)/28)"
    }

    public static func biomarkerBanner(completed: Int, total: Int) -> String {
        "Explorador de Factores Asociados a Fatiga (No Diagnóstico) — Cobertura bioquímica \(completed)/\(total)"
    }
}
