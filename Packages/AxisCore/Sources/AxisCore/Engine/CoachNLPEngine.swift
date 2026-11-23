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
