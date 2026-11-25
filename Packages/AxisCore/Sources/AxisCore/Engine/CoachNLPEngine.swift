import Foundation

/// Deterministic Offline Rioplatense NLP Parser for quick voice/text logging.
/// Always flags `requiresUserConfirmation = true` so ambiguous parses never write silently.
public enum CoachNLPEngine: Sendable {
    public static func parse(_ text: String) -> CoachNLPParseResult {
        let folded = RioplatenseLexicon.foldDiacritics(text)
        let tokens = tokenize(folded)

        let pain = extractPainLevel(tokens: tokens)
        let caffeineHour = extractCaffeineHour(tokens: tokens)
        let oilResult = extractOilKcal(tokens: tokens)
        let foods = extractFoods(folded: folded)
        let weights = extractWeights(
            tokens: tokens,
            consumedIndices: pain.consumedIndices
                .union(caffeineHour.consumedIndices)
                .union(oilResult.consumedIndices)
        )

        return CoachNLPParseResult(
            detectedWeightsKg: weights,
            addedOilKcal: oilResult.kcal,
            detectedPainLevel: pain.level,
            detectedFoods: foods,
            detectedCaffeineHour: caffeineHour.hour,
            requiresUserConfirmation: true
        )
    }

    private static func tokenize(_ folded: String) -> [String] {
        let chars = Array(folded)
        var spaced = ""
        spaced.reserveCapacity(chars.count + 8)
        for idx in chars.indices {
            let ch = chars[idx]
            let prevIsDigit = idx > 0 && chars[idx - 1].isNumber
            let nextIsDigit = idx + 1 < chars.count && chars[idx + 1].isNumber
            if ch.isLetter || ch.isNumber || ch == "." || ch == "," {
                spaced.append(ch)
            } else if (ch == ":" || ch == "/") && prevIsDigit && nextIsDigit {
                spaced.append(ch)
            } else {
                spaced.append(" ")
            }
        }
        return spaced.split(whereSeparator: \.isWhitespace).map { token in
            var s = String(token)
            while s.hasSuffix(".") || s.hasSuffix(",") || s.hasSuffix(":") || s.hasSuffix("/") { s.removeLast() }
            while s.hasPrefix(".") || s.hasPrefix(",") || s.hasPrefix(":") || s.hasPrefix("/") { s.removeFirst() }
            return s
        }.filter { !$0.isEmpty }
    }

    private static func parseClockHourToken(_ token: String) -> Int? {
        var cleaned = token
        if cleaned.hasSuffix("hs") {
            cleaned.removeLast(2)
        } else if cleaned.hasSuffix("h") {
            cleaned.removeLast()
        }
        let parts = cleaned.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let hour = Int(parts[0]), (0...23).contains(hour),
              let minute = Int(parts[1]), (0...59).contains(minute),
              parts[1].count == 2 else {
            return nil
        }
        return hour
    }

    private static func parsePainScaleToken(_ token: String) -> Int? {
        let parts = token.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2,
              parts[1] == "10",
              let score = RioplatenseLexicon.parseNumberToken(String(parts[0])),
              score >= 0.0, score <= 10.0 else {
            return nil
        }
        return min(10, max(0, Int(score.rounded())))
    }

    private static func parseSpanishNumber(tokens: [String], startIndex: Int) -> (value: Double, nextIndex: Int)? {
        guard startIndex < tokens.count else { return nil }
        let t0 = tokens[startIndex]

        if let numeric = RioplatenseLexicon.parseNumberToken(t0) {
            if startIndex + 2 < tokens.count && tokens[startIndex + 1] == "y" &&
                (tokens[startIndex + 2] == "medio" || tokens[startIndex + 2] == "media") {
                return (numeric + 0.5, startIndex + 3)
            }
            return (numeric, startIndex + 1)
        }

        var idx = startIndex
        var total = 0.0
        var matched = false

        if let hundred = RioplatenseLexicon.hundredsWords[tokens[idx]] {
            total += hundred
            matched = true
            idx += 1
        }

        if idx < tokens.count, let ten = RioplatenseLexicon.tensWords[tokens[idx]] {
            total += ten
            matched = true
            idx += 1
            if idx + 1 < tokens.count && tokens[idx] == "y",
               let unit = RioplatenseLexicon.unitNumbers[tokens[idx + 1]], unit < 10 {
                total += unit
                idx += 2
            }
        } else if idx < tokens.count, let unit = RioplatenseLexicon.unitNumbers[tokens[idx]] {
            total += unit
            matched = true
            idx += 1
        }

        guard matched else { return nil }

        if idx + 1 < tokens.count && tokens[idx] == "y" {
            if tokens[idx + 1] == "medio" || tokens[idx + 1] == "media" {
                total += 0.5
                idx += 2
            } else if tokens[idx + 1] == "cuarto" {
                total += 0.25
                idx += 2
            }
        } else if idx + 1 < tokens.count && tokens[idx] == "con" {
            if tokens[idx + 1] == "cinco" || tokens[idx + 1] == "5" {
                total += 0.5
                idx += 2
            }
        }

        return (total, idx)
    }

    private static func extractPainLevel(tokens: [String]) -> (level: Int?, consumedIndices: Set<Int>) {
        let painTriggers: Set<String> = ["lumbar", "dolor", "molestia", "nivel", "espalda", "cintura"]
        var consumed: Set<Int> = []

        for idx in tokens.indices where parsePainScaleToken(tokens[idx]) != nil {
            consumed.insert(idx)
        }

        for i in tokens.indices where painTriggers.contains(tokens[i]) {
            let windowEnd = min(tokens.count, i + 5)
            for j in (i + 1)..<windowEnd {
                if tokens[j] == "nivel" || tokens[j] == "de" || tokens[j] == "en" {
                    continue
                }
                if let scaleLevel = parsePainScaleToken(tokens[j]) {
                    consumed.insert(j)
                    return (scaleLevel, consumed)
                }
                if let parsed = parseSpanishNumber(tokens: tokens, startIndex: j) {
                    let level = min(10, max(0, Int(parsed.value.rounded())))
                    for k in j..<parsed.nextIndex { consumed.insert(k) }
                    return (level, consumed)
                }
            }
        }
        return (nil, consumed)
    }

    private static func extractCaffeineHour(tokens: [String]) -> (hour: Int?, consumedIndices: Set<Int>) {
        let triggers: Set<String> = ["mate", "cafe", "cafecito", "terere"]
        var consumed: Set<Int> = []

        for idx in tokens.indices where parseClockHourToken(tokens[idx]) != nil {
            consumed.insert(idx)
        }

        for i in tokens.indices where triggers.contains(tokens[i]) {
            let windowEnd = min(tokens.count, i + 6)
            for j in (i + 1)..<windowEnd {
                if tokens[j] == "a" || tokens[j] == "las" || tokens[j] == "hs" {
                    continue
                }
                if let clockHour = parseClockHourToken(tokens[j]) {
                    consumed.insert(j)
                    return (clockHour, consumed)
                }
                if let parsed = parseSpanishNumber(tokens: tokens, startIndex: j) {
                    let hour = Int(parsed.value.rounded())
                    if (0...23).contains(hour) {
                        for k in j..<parsed.nextIndex { consumed.insert(k) }
                        return (hour, consumed)
                    }
                }
            }
        }
        return (nil, consumed)
    }

    private static func extractOilKcal(tokens: [String]) -> (kcal: Double, consumedIndices: Set<Int>) {
        var totalKcal = 0.0
        var consumed: Set<Int> = []

        let tbspUnits: Set<String> = ["cda", "cdas", "cucharada", "cucharadas"]
        let tspUnits: Set<String> = ["cdita", "cditas", "cucharadita", "cucharaditas"]

        for i in tokens.indices {
            let token = tokens[i]
            let unitKcal: Double
            if tbspUnits.contains(token) {
                unitKcal = 90.0
            } else if tspUnits.contains(token) {
                unitKcal = 45.0
            } else {
                continue
            }

            let nearOil = (max(0, i - 2)..<min(tokens.count, i + 4)).contains { tokens[$0] == "aceite" }
            guard nearOil else { continue }

            var qty = 1.0
            if i >= 1 {
                if let prevNum = RioplatenseLexicon.parseNumberToken(tokens[i - 1]) {
                    qty = prevNum
                    consumed.insert(i - 1)
                } else if let prevWord = RioplatenseLexicon.unitNumbers[tokens[i - 1]] {
                    qty = prevWord
                    consumed.insert(i - 1)
                }
            }
            consumed.insert(i)
            totalKcal += qty * unitKcal
        }

        return (totalKcal, consumed)
    }

    private static func extractFoods(folded: String) -> [String] {
        let words = folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        let paddedWords = " " + words.joined(separator: " ") + " "

        var found: [String] = []
        var seen: Set<String> = []
        for entry in RioplatenseLexicon.foodKeywords {
            if paddedWords.contains(" " + entry.pattern + " ") && !seen.contains(entry.canonical) {
                found.append(entry.canonical)
                seen.insert(entry.canonical)
            }
        }
        return found
    }

    private static func extractWeights(tokens: [String], consumedIndices: Set<Int>) -> [Double] {
        var weights: [Double] = []
        var i = 0
        while i < tokens.count {
            if consumedIndices.contains(i) || parseClockHourToken(tokens[i]) != nil || parsePainScaleToken(tokens[i]) != nil {
                i += 1
                continue
            }
            if let parsed = parseSpanishNumber(tokens: tokens, startIndex: i) {
                let anyConsumed = (i..<parsed.nextIndex).contains { consumedIndices.contains($0) }
                if !anyConsumed && parsed.value >= 2.0 && parsed.value <= 250.0 {
                    weights.append(parsed.value)
                }
                i = parsed.nextIndex
            } else {
                i += 1
            }
        }
        return weights
    }
}

public struct UserContainerSpec: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var volumeMl: Double
    public var innerWidthCm: Double?
    public var innerLengthCm: Double?
    public var innerHeightCm: Double?
    public var diameterCm: Double?
    public var calibrated: Bool

    public init(
        id: String,
        name: String,
        volumeMl: Double,
        innerWidthCm: Double? = nil,
        innerLengthCm: Double? = nil,
        innerHeightCm: Double? = nil,
        diameterCm: Double? = nil,
        calibrated: Bool = false
    ) {
        self.id = id
        self.name = name
        self.volumeMl = volumeMl
        self.innerWidthCm = innerWidthCm
        self.innerLengthCm = innerLengthCm
        self.innerHeightCm = innerHeightCm
        self.diameterCm = diameterCm
        self.calibrated = calibrated
    }

    public static let defaultArgentineContainers: [UserContainerSpec] = [
        UserContainerSpec(id: "vaso", name: "Vaso común", volumeMl: 250),
        UserContainerSpec(id: "taza", name: "Taza desayuno", volumeMl: 200),
        UserContainerSpec(id: "pocillo", name: "Pocillo", volumeMl: 100),
        UserContainerSpec(id: "botella", name: "Botella chica", volumeMl: 500),
        UserContainerSpec(id: "termo", name: "Termo", volumeMl: 1000),
        UserContainerSpec(id: "plato", name: "Plato playo", volumeMl: 480, diameterCm: 24),
        UserContainerSpec(id: "taper", name: "Taper mediano", volumeMl: 750, innerWidthCm: 10, innerLengthCm: 15, innerHeightCm: 5),
    ]
}

public struct VolumetricFoodItemEstimate: Codable, Sendable, Equatable {
    public var foodName: String
    public var shareFraction: Double
    public var estimatedGrams: Double
    public var kcal: Double
    public var proteinG: Double
    public var carbsG: Double
    public var fatG: Double
}

public struct VolumetricCoachParseResult: Codable, Sendable, Equatable {
    public var containerUsed: String
    public var totalVolumeCm3: Double
    public var detectedWaterMl: Double
    public var estimatedItems: [VolumetricFoodItemEstimate]
    public var errorMarginPct: Int
    public var requiresUserConfirmation: Bool
}

private struct VolumetricFoodDensity {
    let keywords: [String]
    let canonicalName: String
    let densityGPerCm3: Double
    let kcal100g: Double
    let protein100g: Double
    let carbs100g: Double
    let fat100g: Double
}

public extension CoachNLPEngine {
    private static let volumetricFoods: [VolumetricFoodDensity] = [
        VolumetricFoodDensity(keywords: ["arroz"], canonicalName: "Arroz blanco cocido", densityGPerCm3: 0.85, kcal100g: 130, protein100g: 2.7, carbs100g: 28.2, fat100g: 0.3),
        VolumetricFoodDensity(keywords: ["fideo", "fideos", "pasta", "tallarin"], canonicalName: "Fideos cocidos", densityGPerCm3: 0.72, kcal100g: 131, protein100g: 5.0, carbs100g: 25.0, fat100g: 1.1),
        VolumetricFoodDensity(keywords: ["pollo", "pechuga", "suprema", "muslo"], canonicalName: "Pechuga de pollo cocida", densityGPerCm3: 0.95, kcal100g: 165, protein100g: 31.0, carbs100g: 0.0, fat100g: 3.6),
        VolumetricFoodDensity(keywords: ["bife", "carne", "asado", "vacio", "milanesa", "chivo"], canonicalName: "Carne vacuna magra cocida", densityGPerCm3: 1.02, kcal100g: 205, protein100g: 27.0, carbs100g: 0.0, fat100g: 10.5),
        VolumetricFoodDensity(keywords: ["ensalada", "lechuga", "tomate", "verdura", "vegetales"], canonicalName: "Ensalada mixta", densityGPerCm3: 0.36, kcal100g: 22, protein100g: 1.2, carbs100g: 4.0, fat100g: 0.2),
        VolumetricFoodDensity(keywords: ["papa", "pure", "batata"], canonicalName: "Papa cocida", densityGPerCm3: 0.88, kcal100g: 87, protein100g: 1.9, carbs100g: 20.1, fat100g: 0.1),
        VolumetricFoodDensity(keywords: ["lenteja", "lentejas", "garbanzo", "poroto"], canonicalName: "Lentejas cocidas", densityGPerCm3: 0.90, kcal100g: 116, protein100g: 9.0, carbs100g: 20.1, fat100g: 0.4),
        VolumetricFoodDensity(keywords: ["avena"], canonicalName: "Avena arrollada", densityGPerCm3: 0.45, kcal100g: 389, protein100g: 16.9, carbs100g: 66.3, fat100g: 6.9),
        VolumetricFoodDensity(keywords: ["huevo", "huevos"], canonicalName: "Huevo entero", densityGPerCm3: 1.00, kcal100g: 143, protein100g: 12.6, carbs100g: 0.7, fat100g: 9.5),
        VolumetricFoodDensity(keywords: ["semita", "tortita", "pan", "casero"], canonicalName: "Pan / Semita regional", densityGPerCm3: 0.42, kcal100g: 295, protein100g: 8.2, carbs100g: 49.0, fat100g: 7.2),
        VolumetricFoodDensity(keywords: ["humita", "locro"], canonicalName: "Humita / Locro regional", densityGPerCm3: 0.92, kcal100g: 138, protein100g: 6.5, carbs100g: 19.0, fat100g: 4.0),
        VolumetricFoodDensity(keywords: ["lomito", "choripan"], canonicalName: "Lomito / Sándwich", densityGPerCm3: 0.75, kcal100g: 245, protein100g: 14.0, carbs100g: 22.0, fat100g: 11.0),
    ]

    static func parseVolumetric(
        _ text: String,
        containers: [UserContainerSpec] = UserContainerSpec.defaultArgentineContainers,
        province: ArgentineProvince = .sanLuis
    ) -> VolumetricCoachParseResult {
        let folded = RioplatenseLexicon.foldDiacritics(text)
        let tokens = tokenize(folded)

        // 1. Detect explicit rectangular dimensions (e.g. "15x10x5" or "15 x 10 x 5")
        var volumeCm3 = 0.0
        var containerUsed = "Porción estimada"
        var isCalibrated = false

        let normalizedDimText = folded.replacingOccurrences(of: "×", with: "x")
        if let rectMatch = normalizedDimText.range(of: #"\b(\d+(?:\.\d+)?)\s*x\s*(\d+(?:\.\d+)?)\s*x\s*(\d+(?:\.\d+)?)"#, options: .regularExpression) {
            let sub = String(normalizedDimText[rectMatch])
            let nums = sub.split(separator: "x").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            if nums.count == 3 {
                volumeCm3 = nums[0] * nums[1] * nums[2] * 0.78 // ~78% realistic fill factor
                containerUsed = "Taper \(Int(nums[0]))×\(Int(nums[1]))×\(Int(nums[2])) cm"
                isCalibrated = true
            }
        } else if let diamRange = normalizedDimText.range(of: #"plato[^0-9]{0,16}(\d+(?:\.\d+)?)\s*cm"#, options: .regularExpression) {
            let digits = String(normalizedDimText[diamRange]).filter { $0.isNumber || $0 == "." }
            if let diam = Double(digits), diam >= 12.0 && diam <= 36.0 {
                let radius = diam / 2.0
                let effectiveHeightCm = 1.6
                volumeCm3 = Double.pi * radius * radius * effectiveHeightCm * 0.65
                containerUsed = "Plato \(Int(diam)) cm"
                isCalibrated = true
            }
        }

        // 2. Match named container ("vaso", "taza", "pocillo", "taper", "plato", "termo", "botella")
        var qtyMultiplier = 1.0
        for spec in containers {
            if folded.contains(spec.id) {
                if let idx = tokens.firstIndex(where: { $0.hasPrefix(spec.id) }), idx > 0 {
                    if let parsed = parseSpanishNumber(tokens: tokens, startIndex: max(0, idx - 2)) {
                        qtyMultiplier = max(0.25, min(6.0, parsed.value))
                    } else if tokens[idx - 1] == "medio" || tokens[idx - 1] == "media" {
                        qtyMultiplier = 0.5
                    } else if tokens[idx - 1] == "cuarto" {
                        qtyMultiplier = 0.25
                    }
                }
                if volumeCm3 <= 0.0 {
                    volumeCm3 = spec.volumeMl * qtyMultiplier * (spec.id == "plato" || spec.id == "taper" ? 0.78 : 1.0)
                    containerUsed = "\(spec.name) (\(Int(spec.volumeMl)) ml)"
                    isCalibrated = spec.calibrated
                }
                break
            }
        }

        // 3. Water / mate / liquid logging
        var detectedWaterMl = 0.0
        if folded.contains("agua") || folded.contains("mate") || folded.contains("sod") {
            if let mlRange = normalizedDimText.range(of: #"\b(\d+(?:\.\d+)?)\s*ml\b"#, options: .regularExpression) {
                let num = String(normalizedDimText[mlRange]).filter { $0.isNumber || $0 == "." }
                detectedWaterMl = Double(num) ?? 0.0
            } else if folded.contains("litro") || folded.contains("lt") {
                detectedWaterMl = 1000.0 * qtyMultiplier
            } else if volumeCm3 > 0 {
                detectedWaterMl = volumeCm3
            } else if folded.contains("mate") {
                detectedWaterMl = 45.0 * max(1.0, qtyMultiplier)
            } else {
                detectedWaterMl = 250.0 * qtyMultiplier
            }
        }

        // 4. Match foods and % or fractional shares ("50% arroz", "medio plato", "un cuarto")
        var matchedFoods: [(food: VolumetricFoodDensity, share: Double)] = []
        for entry in volumetricFoods {
            for kw in entry.keywords where folded.contains(kw) {
                var share = 0.0
                if let m = normalizedDimText.range(of: #"(\d+(?:\.\d+)?)\s*%\s*(?:de\s+)?"# + kw, options: .regularExpression) {
                    let digits = String(normalizedDimText[m]).split(separator: "%").first.map(String.init)?.filter { $0.isNumber || $0 == "." } ?? ""
                    if let pct = Double(digits) { share = min(1.0, max(0.05, pct / 100.0)) }
                } else if folded.contains("medio") || folded.contains("mitad") {
                    share = 0.50
                } else if folded.contains("cuarto") {
                    share = 0.25
                }
                matchedFoods.append((entry, share))
                break
            }
        }

        var estimates: [VolumetricFoodItemEstimate] = []
        if !matchedFoods.isEmpty {
            let effVolume = volumeCm3 > 0 ? volumeCm3 : 420.0
            let explicitSum = matchedFoods.reduce(0.0) { $0 + $1.share }
            let unspecifiedCount = matchedFoods.filter { $0.share == 0.0 }.count
            let fallbackShare = unspecifiedCount > 0 ? max(0.10, (1.0 - min(0.95, explicitSum)) / Double(unspecifiedCount)) : 0.0

            for item in matchedFoods {
                let finalShare = item.share > 0 ? item.share : fallbackShare
                let grams = (effVolume * finalShare * item.food.densityGPerCm3).rounded()
                let mult = grams / 100.0
                estimates.append(VolumetricFoodItemEstimate(
                    foodName: item.food.canonicalName,
                    shareFraction: finalShare,
                    estimatedGrams: grams,
                    kcal: (item.food.kcal100g * mult).rounded(),
                    proteinG: ((item.food.protein100g * mult) * 10).rounded() / 10,
                    carbsG: ((item.food.carbs100g * mult) * 10).rounded() / 10,
                    fatG: ((item.food.fat100g * mult) * 10).rounded() / 10
                ))
            }
        }

        // Without a kitchen scale: calibrated containers (~12% uncertainty), default containers (~22%)
        let margin = isCalibrated ? 12 : 22
        _ = province // Reserved for regional lexical bias

        return VolumetricCoachParseResult(
            containerUsed: containerUsed,
            totalVolumeCm3: volumeCm3.rounded(),
            detectedWaterMl: detectedWaterMl.rounded(),
            estimatedItems: estimates,
            errorMarginPct: margin,
            requiresUserConfirmation: true
        )
    }
}
