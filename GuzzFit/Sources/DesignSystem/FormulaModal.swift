import SwiftUI

public struct FormulaVariable: Sendable, Equatable, Identifiable {
    public var id: String { symbol }
    public let symbol: String
    public let description: String

    public init(symbol: String, description: String) {
        self.symbol = symbol
        self.description = description
    }
}

public struct FormulaInfo: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let equation: String
    public let variables: [FormulaVariable]
    public let uncertaintyNote: String?
    public let clinicalCaveat: String?
    public let citation: String

    public init(
        id: String,
        title: String,
        equation: String,
        variables: [FormulaVariable],
        uncertaintyNote: String? = nil,
        clinicalCaveat: String? = nil,
        citation: String
    ) {
        self.id = id
        self.title = title
        self.equation = equation
        self.variables = variables
        self.uncertaintyNote = uncertaintyNote
        self.clinicalCaveat = clinicalCaveat
        self.citation = citation
    }
}

/// Static scientific equation catalog. Read-only value type so opening `(i)` never mutates or resets active timers.
public enum FormulaCatalog {
    public static let bmrSchofieldHenry = FormulaInfo(
        id: "bmr_schofield_henry",
        title: "Tasa Metabólica Basal (Henry / Schofield < 19 años)",
        equation: "Hombres 10–18 años: BMR = 15.6 × masa(kg) + 266 × altura(m) + 299",
        variables: [
            FormulaVariable(symbol: "masa", description: "Peso corporal en ayunas (kg)"),
            FormulaVariable(symbol: "altura", description: "Estatura en metros (m)"),
        ],
        uncertaintyNote: "Cambia automáticamente a Mifflin-St Jeor al cumplir 19 años.",
        clinicalCaveat: "En menores de 19 años evita subestimar gasto basal adolescente.",
        citation: "Henry CJK (2005). Public Health Nutrition 8(7A):1133–1152."
    )

    public static let minettiRunning = FormulaInfo(
        id: "minetti_running",
        title: "Costo Energético de Carrera en Pendiente (Minetti)",
        equation: "Cr(i) = 155.4i⁵ − 30.4i⁴ − 43.3i³ + 46.3i² + 19.5i + 3.6  [J/(kg·m)]",
        variables: [
            FormulaVariable(symbol: "i", description: "Pendiente Δh / Δd suavizada en tramos de 30–50 m y acotada a [-0.45, +0.45]"),
        ],
        uncertaintyNote: "Atenúa picos barométricos de viento mediante clamp de pendiente.",
        clinicalCaveat: "Pasos de carrera se descuentan de CMPedometer para evitar doble conteo.",
        citation: "Minetti AE et al. (2002). J Appl Physiol 93:1039–1046."
    )

    public static let adaptiveTDEE = FormulaInfo(
        id: "adaptive_tdee",
        title: "TDEE Adaptativo Blindado (21–28 días)",
        equation: "TDEE = PromedioIngesta − ((EMA_fin − EMA_inicio) × 7700 / días)",
        variables: [
            FormulaVariable(symbol: "EMA", description: "Media móvil exponencial de peso en ayunas (α = 0.1)"),
        ],
        uncertaintyNote: "Pasos máximos acotados a ±75 kcal/semana; outliers > 0.8 kg/día filtrados.",
        clinicalCaveat: "Pausa automática (hold-out) durante carga de creatina o retorno tras pausa.",
        citation: "Hall KD et al. (2011) / Thomas DM Energy Balance Model."
    )

    public static let ffmiKouri = FormulaInfo(
        id: "ffmi_kouri",
        title: "Índice de Masa Libre de Grasa Normalizado (FFMI)",
        equation: "FFMI = LBM / h² ;  FFMI_norm = FFMI + 6.3 × (1.80 − h)",
        variables: [
            FormulaVariable(symbol: "LBM", description: "Masa libre de grasa (kg)"),
            FormulaVariable(symbol: "h", description: "Altura en metros (m)"),
        ],
        uncertaintyNote: "Banda de incertidumbre ±0.9 unidades cuando se estima % grasa por US Navy.",
        citation: "Kouri EM et al. (1995). Clin J Sport Med 5(4):223–228."
    )

    public static let caseyButt = FormulaInfo(
        id: "casey_butt",
        title: "Techo Muscular Natural (Casey Butt)",
        equation: "LBM_max = f(altura, muñeca, tobillo, %grasa)",
        variables: [
            FormulaVariable(symbol: "muñeca / tobillo", description: "Circunferencias óseas en cm"),
        ],
        uncertaintyNote: "Referencia antropométrica orientativa; no sustituye evaluación clínica.",
        citation: "Butt C. Your Muscular Potential (frame-size regression)."
    )

    public static let e1RM = FormulaInfo(
        id: "e1rm_bounded",
        title: "Estimación 1RM Acotada (Epley / Brzycki)",
        equation: "Epley = w × (1 + r_eff / 30)  |  r_eff = reps + RIR",
        variables: [
            FormulaVariable(symbol: "w", description: "Carga externa + fracción de peso corporal si aplica"),
            FormulaVariable(symbol: "reps, RIR", description: "Estrictamente acotado a 1–10 reps y RIR ≤ 3"),
        ],
        uncertaintyNote: "Series > 10 reps o RIR > 3 quedan excluidas por alta dispersión.",
        citation: "Epley (1985); Brzycki (1993)."
    )

    public static let sayersJump = FormulaInfo(
        id: "sayers_jump",
        title: "Potencia Pico de Salto (Sayers 1999)",
        equation: "CMJ: P = 51.9 × h(cm) + 48.9 × m(kg) − 2007  (SJ: 60.7h + 45.3m − 2055)",
        variables: [
            FormulaVariable(symbol: "h", description: "Altura de salto en cm (240 fps = 4.17 ms/frame o Sargent)"),
            FormulaVariable(symbol: "m", description: "Masa corporal (kg)"),
        ],
        uncertaintyNote: "Error estándar de estimación ±300 W; requiere aterrizaje extendido confirmado.",
        clinicalCaveat: "Saltos bloqueados en Fase 1 sin alta médica explícita.",
        citation: "Sayers SP et al. (1999). Med Sci Sports Exerc 31(4):572–577."
    )

    public static let samozinoJump = FormulaInfo(
        id: "samozino_jump",
        title: "Potencia Media Mecánica (Samozino 2008)",
        equation: "P̄ = m·g·(h/h_PO + 1) · √(g·h / 2)",
        variables: [
            FormulaVariable(symbol: "h_PO", description: "Distancia de empuje (push-off height) en metros"),
        ],
        clinicalCaveat: "Perfil Fuerza-Velocidad restringido a Fase 3–4 con alta médica.",
        citation: "Samozino P et al. (2008). J Biomech 41(14):2940–2945."
    )

    public static let ewmaACWR = FormulaInfo(
        id: "ewma_acwr",
        title: "ACWR Desacoplado por EWMA (3 Streams)",
        equation: "EWMA_t = λ · L_t + (1 − λ) · EWMA_{t−1}  (λ_A = 2/8, λ_C = 2/29)",
        variables: [
            FormulaVariable(symbol: "Streams", description: "Carrera, Fuerza y Estrés Espinal calculados por separado"),
        ],
        uncertaintyNote: "Cold-start de 28 días: muestra 'Calibrando línea base' antes de alertar.",
        citation: "Williams S et al. (2017). Br J Sports Med 51:209–210."
    )

    public static let vermeulenFreeT = FormulaInfo(
        id: "vermeulen_free_t",
        title: "Testosterona Libre Calculada (Vermeulen 1999)",
        equation: "K_t·N·FT² + (N + K_t·(SHBG − TT))·FT − TT = 0",
        variables: [
            FormulaVariable(symbol: "TT, SHBG", description: "Testosterona Total y SHBG en nmol/L"),
            FormulaVariable(symbol: "Albúmina", description: "Albúmina en g/L (43 g/L por defecto si no se ingresa)"),
        ],
        clinicalCaveat: "Herramienta educativa (No Diagnóstico); interpretar únicamente con profesional médico.",
        citation: "Vermeulen A et al. (1999). J Clin Endocrinol Metab 84(10):3666–3672."
    )

    public static let heatIndexHydration = FormulaInfo(
        id: "hydration_heat_index",
        title: "Hidratación Termorregulada (35 ml/kg + Heat Index)",
        equation: "Target = 35 × masa(kg) + ΔHeatIndex(T, HR) + Creatina(375 ml días 1–28)",
        variables: [
            FormulaVariable(symbol: "T, HR", description: "Open-Meteo con coordenadas truncadas a 2 decimales (fallback 20 °C / 50% HR)"),
        ],
        citation: "Rothfusz Heat Index (NWS) & ACSM Fluid Replacement Guidelines."
    )

    public static let sleepDebtEWMA = FormulaInfo(
        id: "sleep_debt_ewma",
        title: "Deuda de Sueño EWMA Acotada",
        equation: "Deuda_t = max(0, α·(Meta − min(Real, Meta + 1.5)) + (1−α)·Deuda_{t−1})",
        variables: [
            FormulaVariable(symbol: "Meta + 1.5 h", description: "Tope máximo de recuperación nocturna por sueño extra"),
        ],
        uncertaintyNote: "Las noches sin registro (NULL) no cuentan como 0 horas.",
        citation: "Van Dongen HPA et al. / EWMA Sleep Debt Model."
    )
}

/// Reusable `(i)` scientific formula sheet presented over OLED `#121212` or Outdoor High-Contrast surface.
public struct FormulaModal: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.axisPalette) private var palette

    public let formula: FormulaInfo

    public init(formula: FormulaInfo) {
        self.formula = formula
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    AxisCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Ecuación")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(palette.textSecondary)
                            Text(formula.equation)
                                .font(.system(.callout, design: .monospaced).weight(.semibold))
                                .foregroundStyle(palette.textPrimary)
                        }
                    }

                    if !formula.variables.isEmpty {
                        AxisCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Variables")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(palette.textSecondary)
                                ForEach(formula.variables) { variable in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(variable.symbol)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(palette.accent)
                                        Text(variable.description)
                                            .font(AxisTypography.body)
                                            .foregroundStyle(palette.textPrimary)
                                    }
                                }
                            }
                        }
                    }

                    if let uncertainty = formula.uncertaintyNote {
                        AxisCard {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Banda de Incertidumbre")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(palette.trafficYellow)
                                Text(uncertainty)
                                    .font(AxisTypography.body)
                                    .foregroundStyle(palette.textPrimary)
                            }
                        }
                    }

                    if let caveat = formula.clinicalCaveat {
                        AxisCard {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Criterio Clínico")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(palette.trafficGreen)
                                Text(caveat)
                                    .font(AxisTypography.body)
                                    .foregroundStyle(palette.textPrimary)
                            }
                        }
                    }

                    Text("Referencia: \(formula.citation)")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 4)
                }
                .padding()
            }
            .background(palette.canvas)
            .navigationTitle(formula.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") {
                        dismiss()
                    }
                }
            }
        }
    }
}
