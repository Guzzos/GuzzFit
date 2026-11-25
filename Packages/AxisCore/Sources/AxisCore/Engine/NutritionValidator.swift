import Foundation

/// Nutrition & Scanner Anti-Garbage Validator:
/// - Raw <-> cooked yield factor conversions
/// - Open Food Facts macro/energy sanity validator (rejects kJ-as-kcal & >105g sums)
/// - 3-state micronutrient coverage tracking (% kcal coverage, NULL != 0)
public enum NutritionValidator: Sendable {
    public static func convertRawCooked(
        grams: Double,
        factor: Double,
        toCooked: Bool
    ) -> Double {
        guard grams >= 0, factor > 0 else { return max(0.0, grams) }
        return toCooked ? grams * factor : grams / factor
    }

    public static func validateOpenFoodFactsItem(
        kcal100g: Double,
        protein100g: Double,
        carbs100g: Double,
        fat100g: Double,
        fiber100g: Double = 0.0
    ) -> FoodValidationResult {
        let estimated = 4.0 * protein100g + 4.0 * carbs100g + 9.0 * fat100g
        let relError = kcal100g > 0 ? abs(kcal100g - estimated) / kcal100g : 1.0

        if kcal100g <= 0.0 || kcal100g > 920.0 {
            return FoodValidationResult(
                isValid: false,
                estimatedKcal: estimated,
                relativeErrorPct: relError * 100.0,
                warning: "Energía por 100 g fuera de rango fisiológico (0–920 kcal); posible kJ o porción."
            )
        }

        if protein100g < 0 || protein100g > 100 ||
            carbs100g < 0 || carbs100g > 100 ||
            fat100g < 0 || fat100g > 100 {
            return FoodValidationResult(
                isValid: false,
                estimatedKcal: estimated,
                relativeErrorPct: relError * 100.0,
                warning: "Macronutrientes fuera del rango 0–100 g."
            )
        }

        if protein100g + carbs100g + fat100g > 105.0 {
            return FoodValidationResult(
                isValid: false,
                estimatedKcal: estimated,
                relativeErrorPct: relError * 100.0,
                warning: "La suma P+C+G supera 105 g por 100 g (dato corrupto)."
            )
        }

        let tolerance = fiber100g >= 8.0 ? 0.20 : 0.15
        if relError > tolerance {
            return FoodValidationResult(
                isValid: false,
                estimatedKcal: estimated,
                relativeErrorPct: relError * 100.0,
                warning: "Dato dudoso: discrepancia Atwater > \(Int(tolerance * 100))% (posible porción o kJ)."
            )
        }

        return FoodValidationResult(
            isValid: true,
            estimatedKcal: estimated,
            relativeErrorPct: relError * 100.0,
            warning: nil
        )
    }

    public static func micronutrientCoverage(
        totalLoggedKcal: Double,
        reportedVitDKcal: Double
    ) -> MicronutrientCoverageResult {
        guard totalLoggedKcal > 0 else {
            return MicronutrientCoverageResult(
                totalLoggedKcal: 0.0,
                reportedKcal: 0.0,
                coverageFraction: 0.0,
                shouldWarnDeficiency: false
            )
        }
        let fraction = min(1.0, max(0.0, reportedVitDKcal / totalLoggedKcal))
        return MicronutrientCoverageResult(
            totalLoggedKcal: totalLoggedKcal,
            reportedKcal: max(0.0, reportedVitDKcal),
            coverageFraction: fraction,
            shouldWarnDeficiency: fraction >= 0.60
        )
    }

    public static func micronutrientCoverage(
        meals: [MealLogSnapshot]
    ) -> [String: MicronutrientCoverageResult] {
        let totalKcal = meals.reduce(0.0) { $0 + max(0.0, $1.totalKcal) }

        func coverage(for predicate: (MealLogSnapshot) -> Bool) -> MicronutrientCoverageResult {
            let repKcal = meals.reduce(0.0) { acc, m in
                predicate(m) ? acc + max(0.0, m.totalKcal) : acc
            }
            return micronutrientCoverage(totalLoggedKcal: totalKcal, reportedVitDKcal: repKcal)
        }

        return [
            "vit_d": coverage { $0.vitDUg != nil },
            "vit_b12": coverage { $0.vitB12Ug != nil },
            "folate": coverage { $0.folateUg != nil },
            "iron": coverage { $0.ironMg != nil },
            "calcium": coverage { $0.calciumMg != nil },
            "magnesium": coverage { $0.magnesiumMg != nil },
            "zinc": coverage { $0.zincMg != nil },
            "sodium": coverage { $0.sodiumMg != nil },
            "potassium": coverage { $0.potassiumMg != nil },
            "omega3": coverage { $0.omega3G != nil },
            "vit_c": coverage { $0.vitCMg != nil },
            "vit_b6": coverage { $0.vitB6Mg != nil },
            "phosphorus": coverage { $0.phosphorusMg != nil },
            "cholesterol": coverage { $0.cholesterolMg != nil },
        ]
    }
}
