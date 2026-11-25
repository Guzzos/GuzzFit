import Foundation

public struct MicronutrientTargets: Codable, Sendable, Equatable {
    public var magnesiumMg: Double
    public var vitB6Mg: Double
    public var zincMg: Double
    public var vitDUg: Double
    public var vitCMg: Double
    public var omega3G: Double
    public var ironMg: Double
    public var vitB12Ug: Double
    public var folateUg: Double
    public var potassiumMg: Double
    public var sodiumBaseMg: Double
    public var sodiumTargetMg: Double
    public var calciumMg: Double
    public var phosphorusMg: Double
    public var leucineDailyG: Double
    public var cholesterolRefMaxMg: Double

    public init(
        magnesiumMg: Double,
        vitB6Mg: Double,
        zincMg: Double,
        vitDUg: Double,
        vitCMg: Double,
        omega3G: Double,
        ironMg: Double,
        vitB12Ug: Double,
        folateUg: Double,
        potassiumMg: Double,
        sodiumBaseMg: Double,
        sodiumTargetMg: Double,
        calciumMg: Double,
        phosphorusMg: Double,
        leucineDailyG: Double,
        cholesterolRefMaxMg: Double
    ) {
        self.magnesiumMg = magnesiumMg
        self.vitB6Mg = vitB6Mg
        self.zincMg = zincMg
        self.vitDUg = vitDUg
        self.vitCMg = vitCMg
        self.omega3G = omega3G
        self.ironMg = ironMg
        self.vitB12Ug = vitB12Ug
        self.folateUg = folateUg
        self.potassiumMg = potassiumMg
        self.sodiumBaseMg = sodiumBaseMg
        self.sodiumTargetMg = sodiumTargetMg
        self.calciumMg = calciumMg
        self.phosphorusMg = phosphorusMg
        self.leucineDailyG = leucineDailyG
        self.cholesterolRefMaxMg = cholesterolRefMaxMg
    }
}

public struct DailyNutrientIntake: Codable, Sendable, Equatable {
    public var kcal: Double = 0
    public var proteinG: Double = 0
    public var carbsG: Double = 0
    public var netCarbsG: Double = 0
    public var fatG: Double = 0
    public var fiberG: Double = 0
    public var addedSugarG: Double = 0
    public var naturalSugarG: Double = 0
    public var satFatG: Double = 0
    public var monoFatG: Double = 0
    public var polyFatG: Double = 0
    public var omega3G: Double = 0
    public var cholesterolMg: Double = 0
    public var leucineEstG: Double = 0
    public var magnesiumMg: Double = 0
    public var vitB6Mg: Double = 0
    public var zincMg: Double = 0
    public var vitDUg: Double = 0
    public var vitCMg: Double = 0
    public var ironMg: Double = 0
    public var vitB12Ug: Double = 0
    public var folateUg: Double = 0
    public var potassiumMg: Double = 0
    public var sodiumMg: Double = 0
    public var calciumMg: Double = 0
    public var phosphorusMg: Double = 0
    public var reportedKcalByKey: [String: Double] = [:]

    public init() {}

    public func coveragePct(for key: String) -> Double {
        guard kcal > 0 else { return 0.0 }
        let rep = reportedKcalByKey[key] ?? 0.0
        return min(100.0, max(0.0, (rep / kcal) * 100.0))
    }

    public var sodiumPotassiumRatio: Double? {
        guard potassiumMg > 0, coveragePct(for: "sodium") >= 60.0, coveragePct(for: "potassium") >= 60.0 else {
            return nil
        }
        return sodiumMg / potassiumMg
    }
}

public struct PhysiologicalNutritionSignals: Codable, Sendable, Equatable {
    public var muscleRecoveryVerdict: HormoneAndAcneVerdict
    public var muscleRecoveryNote: String
    public var sleepCnsVerdict: HormoneAndAcneVerdict
    public var sleepCnsNote: String
    public var hormonalVerdict: HormoneAndAcneVerdict
    public var hormonalNote: String
    public var electrolyteSkinVerdict: HormoneAndAcneVerdict
    public var electrolyteSkinNote: String

    public init(
        muscleRecoveryVerdict: HormoneAndAcneVerdict,
        muscleRecoveryNote: String,
        sleepCnsVerdict: HormoneAndAcneVerdict,
        sleepCnsNote: String,
        hormonalVerdict: HormoneAndAcneVerdict,
        hormonalNote: String,
        electrolyteSkinVerdict: HormoneAndAcneVerdict,
        electrolyteSkinNote: String
    ) {
        self.muscleRecoveryVerdict = muscleRecoveryVerdict
        self.muscleRecoveryNote = muscleRecoveryNote
        self.sleepCnsVerdict = sleepCnsVerdict
        self.sleepCnsNote = sleepCnsNote
        self.hormonalVerdict = hormonalVerdict
        self.hormonalNote = hormonalNote
        self.electrolyteSkinVerdict = electrolyteSkinVerdict
        self.electrolyteSkinNote = electrolyteSkinNote
    }
}

/// Complete athlete-grade macro sub-fraction and micronutrient engine linking diet
/// to muscle recovery, sleep/CNS, hormone balance, oxygenation, and electrolyte/bone health,
/// strictly honoring `NULL != 0` (`>= 60% kcal` coverage before flagging deficiencies).
public enum MicronutrientEngine: Sendable {
    public static func targets(
        ageYears: Int,
        sex: AthleteSex,
        weightKg: Double,
        cardioMinutesToday: Double = 0.0
    ) -> MicronutrientTargets {
        let isAdolescent = ageYears < 19
        let isMale = sex == .male
        let sweatBonus = min(1200.0, max(0.0, cardioMinutesToday) * 12.0)

        return MicronutrientTargets(
            magnesiumMg: isMale ? (isAdolescent ? 410.0 : 420.0) : (isAdolescent ? 360.0 : 320.0),
            vitB6Mg: 1.3,
            zincMg: isMale ? 11.0 : (isAdolescent ? 9.0 : 8.0),
            vitDUg: 15.0,
            vitCMg: isMale ? (isAdolescent ? 75.0 : 90.0) : (isAdolescent ? 65.0 : 75.0),
            omega3G: isMale ? 1.6 : 1.1,
            ironMg: isMale ? (isAdolescent ? 11.0 : 8.0) : (isAdolescent ? 15.0 : 18.0),
            vitB12Ug: 2.4,
            folateUg: 400.0,
            potassiumMg: isMale ? (isAdolescent ? 3000.0 : 3400.0) : (isAdolescent ? 2300.0 : 2600.0),
            sodiumBaseMg: 2000.0,
            sodiumTargetMg: (2000.0 + sweatBonus).rounded(),
            calciumMg: isAdolescent ? 1300.0 : 1000.0,
            phosphorusMg: isAdolescent ? 1250.0 : 700.0,
            leucineDailyG: max(8.0, (weightKg * 0.14).rounded()),
            cholesterolRefMaxMg: 300.0
        )
    }

    public static func aggregate(meals: [MealLogSnapshot]) -> DailyNutrientIntake {
        var t = DailyNutrientIntake()
        var rep: [String: Double] = [:]

        for m in meals {
            let mult = m.weightGrams / 100.0
            let mKcal = max(0.0, m.totalKcal)
            t.kcal += mKcal
            t.proteinG += m.totalProteinG
            t.carbsG += m.totalCarbsG
            t.fatG += m.totalFatG
            t.fiberG += (m.fiber100g ?? 0.0) * mult

            if let s = m.sugars100g {
                rep["sugars", default: 0.0] += mKcal
                if m.sugarClass == "added" {
                    t.addedSugarG += s * mult
                } else {
                    t.naturalSugarG += s * mult
                }
            }

            if let v = m.satFat100g { t.satFatG += v * mult; rep["sat_fat", default: 0.0] += mKcal }
            if let v = m.monoFat100g { t.monoFatG += v * mult; rep["mono_fat", default: 0.0] += mKcal }
            if let v = m.polyFat100g { t.polyFatG += v * mult; rep["poly_fat", default: 0.0] += mKcal }
            if let v = m.omega3G { t.omega3G += v * mult; rep["omega3", default: 0.0] += mKcal }
            if let v = m.cholesterolMg { t.cholesterolMg += v * mult; rep["cholesterol", default: 0.0] += mKcal }
            if let v = m.magnesiumMg { t.magnesiumMg += v * mult; rep["magnesium", default: 0.0] += mKcal }
            if let v = m.vitB6Mg { t.vitB6Mg += v * mult; rep["vit_b6", default: 0.0] += mKcal }
            if let v = m.zincMg { t.zincMg += v * mult; rep["zinc", default: 0.0] += mKcal }
            if let v = m.vitDUg { t.vitDUg += v * mult; rep["vit_d", default: 0.0] += mKcal }
            if let v = m.vitCMg { t.vitCMg += v * mult; rep["vit_c", default: 0.0] += mKcal }
            if let v = m.ironMg { t.ironMg += v * mult; rep["iron", default: 0.0] += mKcal }
            if let v = m.vitB12Ug { t.vitB12Ug += v * mult; rep["vit_b12", default: 0.0] += mKcal }
            if let v = m.folateUg { t.folateUg += v * mult; rep["folate", default: 0.0] += mKcal }
            if let v = m.potassiumMg { t.potassiumMg += v * mult; rep["potassium", default: 0.0] += mKcal }
            if let v = m.sodiumMg { t.sodiumMg += v * mult; rep["sodium", default: 0.0] += mKcal }
            if let v = m.calciumMg { t.calciumMg += v * mult; rep["calcium", default: 0.0] += mKcal }
            if let v = m.phosphorusMg { t.phosphorusMg += v * mult; rep["phosphorus", default: 0.0] += mKcal }
        }

        t.netCarbsG = max(0.0, t.carbsG - t.fiberG)
        t.leucineEstG = t.proteinG * 0.085
        t.reportedKcalByKey = rep
        return t
    }

    public static func evaluatePhysiologicalSignals(
        intake: DailyNutrientIntake,
        targets: MicronutrientTargets,
        macroTargets: NutritionGoalTargets,
        waterMl: Double,
        sleepHours: Double?,
        lastCaffeineHoursAgo: Double?,
        cardioMinutesToday: Double
    ) -> PhysiologicalNutritionSignals {
        // 1. Recuperación Muscular (Proteína + Leucina + Vit C colágeno + Omega-3 + Hierro)
        let proteinPct = intake.proteinG / max(1.0, macroTargets.proteinG)
        let vitCCovered = intake.coveragePct(for: "vit_c") >= 60.0
        let omegaCovered = intake.coveragePct(for: "omega3") >= 60.0
        let ironCovered = intake.coveragePct(for: "iron") >= 60.0

        let muscleVerdict: HormoneAndAcneVerdict
        let muscleNote: String
        if intake.kcal <= 0 {
            muscleVerdict = .watch
            muscleNote = "Registrá comidas para evaluar proteína, leucina y cofactores de colágeno/síntesis."
        } else if proteinPct < 0.70 {
            muscleVerdict = .alert
            muscleNote = "Proteína al \(Int((proteinPct * 100).rounded()))% (\(Int(intake.proteinG.rounded()))/\(Int(macroTargets.proteinG.rounded()))g). Priorizá pollo, huevos, carne magra o lácteos para activar síntesis muscular."
        } else if omegaCovered && intake.omega3G < targets.omega3G * 0.5 {
            muscleVerdict = .watch
            muscleNote = "Proteína en camino (\(Int(intake.proteinG.rounded()))g, leucina est. \(String(format: "%.1f", intake.leucineEstG))g), pero Omega-3 bajo (\(String(format: "%.1f", intake.omega3G))g): sumá nueces, chía o salmón."
        } else if vitCCovered && intake.vitCMg < targets.vitCMg * 0.6 {
            muscleVerdict = .watch
            muscleNote = "Buena proteína, pero Vit. C baja (\(Int(intake.vitCMg.rounded()))mg): clave para colágeno de tendones y absorción de hierro."
        } else if ironCovered && intake.ironMg < targets.ironMg * 0.65 {
            muscleVerdict = .watch
            muscleNote = "Hierro bajo (\(String(format: "%.1f", intake.ironMg))mg) para oxigenación muscular; combiná carne o lentejas con cítricos."
        } else {
            muscleVerdict = .optimal
            muscleNote = "Proteína (\(Int(intake.proteinG.rounded()))g) y cofactores de recuperación en rango óptimo."
        }

        // 2. Sueño y SNC (Cafeína + Horas + Magnesio + Vit B6 + Azúcar añadido)
        let lateCaffeine = (lastCaffeineHoursAgo ?? 10.0) < 6.0
        let magCovered = intake.coveragePct(for: "magnesium") >= 60.0
        let b6Covered = intake.coveragePct(for: "vit_b6") >= 60.0

        let sleepVerdict: HormoneAndAcneVerdict
        let sleepNote: String
        if lateCaffeine || (sleepHours ?? 8.0) < 6.5 {
            sleepVerdict = .alert
            sleepNote = lateCaffeine
                ? "Mate/café reciente (<6 h): protege tu arquitectura de sueño evitando cafeína ahora."
                : "Sueño previo bajo (<6.5 h): priorizá magnesio (\(Int(targets.magnesiumMg))mg) y dormir temprano."
        } else if (magCovered && intake.magnesiumMg < targets.magnesiumMg * 0.65) || (b6Covered && intake.vitB6Mg < targets.vitB6Mg * 0.65) {
            sleepVerdict = .watch
            sleepNote = "Magnesio (\(Int(intake.magnesiumMg.rounded()))/\(Int(targets.magnesiumMg))mg) o B6 bajos: sumá avena, espinaca, banana o almendras para relajar el SNC."
        } else if intake.addedSugarG > macroTargets.addedSugarMaxG {
            sleepVerdict = .watch
            sleepNote = "Azúcar añadido alto (\(Int(intake.addedSugarG.rounded()))g) puede fragmentar el descanso nocturno."
        } else {
            sleepVerdict = .optimal
            sleepNote = "SNC y nutrientes pro-descanso (Magnesio/B6) sin interferencias."
        }

        // 3. Entorno Hormonal (Grasas mínimas + Sueño + Zinc + Vit D)
        let zincCovered = intake.coveragePct(for: "zinc") >= 60.0
        let vitDCovered = intake.coveragePct(for: "vit_d") >= 60.0

        let hormonalVerdict: HormoneAndAcneVerdict
        let hormonalNote: String
        if intake.kcal > 0 && (intake.fatG < macroTargets.fatMinFloorG * 0.75 || (sleepHours ?? 8.0) < 6.5) {
            hormonalVerdict = .alert
            hormonalNote = "Grasas (\(Int(intake.fatG.rounded()))g) bajo el piso hormonal (\(Int(macroTargets.fatMinFloorG.rounded()))g) o sueño corto. Sumá huevos, palta u oliva."
        } else if (intake.kcal > 0 && intake.fatG < macroTargets.fatMinFloorG) || (zincCovered && intake.zincMg < targets.zincMg * 0.65) || (vitDCovered && intake.vitDUg < targets.vitDUg * 0.4) {
            hormonalVerdict = .watch
            hormonalNote = "Faltan grasas saludables o cofactores (Zinc \(String(format: "%.1f", intake.zincMg))mg · Vit D \(String(format: "%.1f", intake.vitDUg))µg) para sostener entorno anabólico."
        } else {
            hormonalVerdict = .optimal
            hormonalNote = "Piso lipídico (\(Int(intake.fatG.rounded()))/\(Int(macroTargets.fatMinFloorG.rounded()))g) y soporte mineral cubiertos."
        }

        // 4. Electrolitos, Hidratación y Piel
        let hydraRatio = waterMl / max(1.0, macroTargets.hydrationTargetMl)
        let kCovered = intake.coveragePct(for: "potassium") >= 60.0
        let naRatio = intake.sodiumPotassiumRatio

        let elecVerdict: HormoneAndAcneVerdict
        let elecNote: String
        if intake.addedSugarG > macroTargets.addedSugarMaxG * 1.3 {
            elecVerdict = .alert
            elecNote = "Azúcar añadido alto (\(Int(intake.addedSugarG.rounded()))g > \(Int(macroTargets.addedSugarMaxG.rounded()))g): impacta piel/acné; priorizá fruta entera + fibra."
        } else if cardioMinutesToday >= 20 && hydraRatio < 0.6 {
            elecVerdict = .watch
            elecNote = "Cardio hoy (\(Int(cardioMinutesToday.rounded())) min) con hidratación al \(Int((hydraRatio * 100).rounded()))%: reponé agua, sodio y potasio."
        } else if let ratio = naRatio, ratio > 1.25 {
            elecVerdict = .watch
            elecNote = "Relación Na:K elevada (\(String(format: "%.2f", ratio))): sumá potasio (banana, papa, espinaca, palta)."
        } else if kCovered && intake.potassiumMg < targets.potassiumMg * 0.55 {
            elecVerdict = .watch
            elecNote = "Potasio bajo (\(Int(intake.potassiumMg.rounded()))/\(Int(targets.potassiumMg))mg) para contracción muscular e hidratación celular."
        } else if intake.kcal > 0 && intake.fiberG < 18.0 {
            elecVerdict = .watch
            elecNote = "Fibra baja (\(Int(intake.fiberG.rounded()))/\(Int(macroTargets.fiberMinG.rounded()))g): sumá vegetales, avena o legumbres."
        } else {
            elecVerdict = .optimal
            elecNote = "Hidratación, electrolitos y carga glucémica bajo control."
        }

        return PhysiologicalNutritionSignals(
            muscleRecoveryVerdict: muscleVerdict,
            muscleRecoveryNote: muscleNote,
            sleepCnsVerdict: sleepVerdict,
            sleepCnsNote: sleepNote,
            hormonalVerdict: hormonalVerdict,
            hormonalNote: hormonalNote,
            electrolyteSkinVerdict: elecVerdict,
            electrolyteSkinNote: elecNote
        )
    }
}
