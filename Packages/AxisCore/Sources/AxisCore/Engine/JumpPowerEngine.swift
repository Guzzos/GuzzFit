import Foundation

/// Vertical Jump & Power Pillar Engine: 240 fps MyJump 2 with extended-landing
/// gate, Sargent wall test, Sayers (1999) ±300 W equations, Samozino (2008) mean power,
/// Elastic Utilization Ratio, and Phase 3–4 Drop Jump / F-V medical gates.
public enum JumpPowerEngine: Sendable {
    public static func compute240fpsJump(
        takeoffFrame: Int,
        landingFrame: Int,
        extendedLandingConfirmed: Bool,
        fps: Double = 240.0
    ) -> Jump240FPSResult {
        guard extendedLandingConfirmed else {
            return Jump240FPSResult(
                isValid: false,
                flightTimeSeconds: nil,
                heightCm: nil,
                reason: "Confirmar checklist de aterrizaje extendido (evita sesgo +17–28% por flexión de rodillas)."
            )
        }
        let frames = landingFrame - takeoffFrame
        guard frames > 0, fps > 0 else {
            return Jump240FPSResult(
                isValid: false,
                flightTimeSeconds: nil,
                heightCm: nil,
                reason: "Frames de despegue y aterrizaje inválidos."
            )
        }
        let g = 9.81
        let t = Double(frames) / fps
        let heightCm = 0.125 * g * t * t * 100.0
        return Jump240FPSResult(
            isValid: true,
            flightTimeSeconds: t,
            heightCm: heightCm,
            reason: nil
        )
    }

    public static func sargentHeight(touchCm: Double, standingReachCm: Double) -> Double {
        max(0.0, touchCm - standingReachCm)
    }

    public static func sayersPower(
        heightCm: Double,
        massKg: Double,
        jumpType: JumpType
    ) -> SayersPowerResult {
        let watts: Double
        switch jumpType {
        case .sj:
            watts = 60.7 * heightCm + 45.3 * massKg - 2055.0
        case .cmj:
            watts = 51.9 * heightCm + 48.9 * massKg - 2007.0
        }
        return SayersPowerResult(
            watts: max(0.0, watts),
            seeBandWatts: 300.0,
            jumpType: jumpType
        )
    }

    public static func samozinoMeanPower(
        massKg: Double,
        heightM: Double,
        pushOffHeightM: Double
    ) -> Double {
        guard massKg > 0, heightM >= 0, pushOffHeightM > 0 else { return 0.0 }
        let g = 9.81
        let fBar = massKg * g * (heightM / pushOffHeightM + 1.0)
        let vBar = sqrt(g * heightM / 2.0)
        return fBar * vBar
    }

    public static func elasticUtilizationRatio(cmjCm: Double, sjCm: Double) -> Double {
        guard sjCm > 0 else { return 0.0 }
        return cmjCm / sjCm
    }

    public static func auditJumpTest(
        _ kind: JumpTestKind,
        phase: TrainingPhase,
        clearance: SpineClearance
    ) -> JumpAuditResult {
        switch kind {
        case .sargent:
            return JumpAuditResult(
                allowed: true,
                reason: "Test de Sargent habilitado sin sesgo de impacto elevado.",
                statusBadge: "allowed"
            )
        case .cmj, .sj, .broadJump:
            let ok = phase >= .phase2 && clearance.plyometricsCleared
            return JumpAuditResult(
                allowed: ok,
                reason: ok
                    ? "Test pliométrico habilitado con alta médica."
                    : "Bloqueado hasta Fase 2+ con alta clínica (plyometricsCleared).",
                statusBadge: ok ? "allowed" : "lockedMedicalClearance"
            )
        case .dropJumpRSI, .samozinoFVProfile:
            let ok = phase >= .phase3 && clearance.plyometricsCleared
            return JumpAuditResult(
                allowed: ok,
                reason: ok
                    ? "Drop Jump / Perfil F-V habilitado en Fase 3–4 con alta médica."
                    : "Bloqueado hasta Fase 3–4 con alta médica (plyometricsCleared).",
                statusBadge: ok ? "allowed" : "lockedMedicalClearance"
            )
        }
    }
}
