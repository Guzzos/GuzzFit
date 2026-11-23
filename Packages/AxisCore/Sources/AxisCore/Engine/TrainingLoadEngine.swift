import Foundation

/// Decoupled 3-Stream Training Load Engine (Running, Strength sRPE, Spinal 4-Vector)
/// with 28-day cold-start baseline protection, uncoupled EWMA ACWR, Foster Monotony/Strain,
/// and 10-second Finger-Tap CNS anchor.
public enum TrainingLoadEngine: Sendable {
    public static func computeUncoupledEWMA(
        history: [DailyStreamLoad]
    ) -> UncoupledEWMAACWRResult {
        let dayCount = history.count
        guard dayCount >= 29 else {
            return UncoupledEWMAACWRResult(
                runningACWR: nil,
                strengthACWR: nil,
                spinalACWR: nil,
                isCalibratingBaseline: true,
                calibrationDay: dayCount
            )
        }

        let lambdaA = 0.25
        let lambdaC = 2.0 / 29.0

        func streamRatio(_ extract: (DailyStreamLoad) -> Double) -> Double? {
            var ewmaA = max(0.0, extract(history[0]))
            var ewmaC = max(0.0, extract(history[0]))
            var chronicSeries: [Double] = [ewmaC]
            chronicSeries.reserveCapacity(dayCount)

            for t in 1..<dayCount {
                let load = max(0.0, extract(history[t]))
                ewmaA = lambdaA * load + (1.0 - lambdaA) * ewmaA
                ewmaC = lambdaC * load + (1.0 - lambdaC) * ewmaC
                chronicSeries.append(ewmaC)
            }

            let laggedChronic = chronicSeries[dayCount - 8]
            guard laggedChronic > 1e-6 else { return nil }
            return ewmaA / laggedChronic
        }

        return UncoupledEWMAACWRResult(
            runningACWR: streamRatio(\.running),
            strengthACWR: streamRatio(\.strength),
            spinalACWR: streamRatio(\.spinal),
            isCalibratingBaseline: false,
            calibrationDay: dayCount
        )
    }

    public static func fosterWeeklyStats(dailyLoads: [Double]) -> FosterWeeklyStats {
        guard !dailyLoads.isEmpty else {
            return FosterWeeklyStats(totalLoad: 0.0, meanLoad: 0.0, stdDev: 0.0, monotony: 0.0, strain: 0.0)
        }
        let n = Double(dailyLoads.count)
        let total = dailyLoads.reduce(0.0, +)
        let mean = total / n
        let variance = dailyLoads.reduce(0.0) { acc, v in
            let diff = v - mean
            return acc + diff * diff
        } / n
        let stdDev = sqrt(max(0.0, variance))
        let monotony = stdDev > 1e-9 ? (mean / stdDev) : 0.0
        let strain = total * monotony
        return FosterWeeklyStats(
            totalLoad: total,
            meanLoad: mean,
            stdDev: stdDev,
            monotony: monotony,
            strain: strain
        )
    }
}

public enum FingerTapTest: Sendable {
    public static func evaluate(
        tapTimestampsSec: [Double],
        baselineTaps: Int
    ) -> FingerTapResult {
        let sorted = tapTimestampsSec.filter { $0 >= 0.0 && $0 <= 10.0 }.sorted()
        let total = sorted.count
        let ratio = baselineTaps > 0 ? (Double(total) / Double(baselineTaps)) : 1.0

        var intervals: [Double] = []
        if sorted.count >= 2 {
            intervals.reserveCapacity(sorted.count - 1)
            for i in 1..<sorted.count {
                let dt = sorted[i] - sorted[i - 1]
                if dt > 0 { intervals.append(dt) }
            }
        }

        let cv: Double
        if intervals.count >= 2 {
            let mean = intervals.reduce(0.0, +) / Double(intervals.count)
            let varI = intervals.reduce(0.0) { acc, dt in
                let d = dt - mean
                return acc + d * d
            } / Double(intervals.count)
            cv = mean > 1e-9 ? sqrt(varI) / mean : 0.0
        } else {
            cv = 0.0
        }

        let firstHalf = sorted.filter { $0 < 5.0 }.count
        let secondHalf = sorted.filter { $0 >= 5.0 }.count
        let dropOffPct = firstHalf > 0
            ? max(0.0, (Double(firstHalf - secondHalf) / Double(firstHalf)) * 100.0)
            : 0.0

        return FingerTapResult(
            totalTaps: total,
            baselineTaps: baselineTaps,
            cnsReadinessRatio: ratio,
            intervalCV: cv,
            firstHalfTaps: firstHalf,
            secondHalfTaps: secondHalf,
            fatigueDropOffPct: dropOffPct
        )
    }
}
