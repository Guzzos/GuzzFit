import Foundation
import AxisCore

struct GoldenOutput: Codable {
    let generatedFrom: String
    let zeroState: DerivedState
    let calibratedSanLuis: DerivedState
    let calibratedMendoza: DerivedState
    let volumetricTaper: VolumetricCoachParseResult
}

@main
struct AxisGoldenCLI {
    static func main() throws {
        let fixedDate = Date(timeIntervalSince1970: 1_795_618_800) // Fixed deterministic timestamp (UTC-3 12:00)
        let nowMs = Int64(fixedDate.timeIntervalSince1970 * 1000)

        let zero = DerivedStateEngine.derive(
            profile: AthleteBaselineProfile(),
            events: DerivedEventLog(),
            now: fixedDate
        )

        let calibratedEvents = DerivedEventLog(
            measurements: [
                MeasurementEvent(id: "g1", logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .weightKg, value: 70.0, unit: "kg"),
                MeasurementEvent(id: "g2", logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .heightCm, value: 171.0, unit: "cm"),
                MeasurementEvent(id: "g3", logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .waistCm, value: 76.0, unit: "cm"),
                MeasurementEvent(id: "g4", logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .neckCm, value: 37.0, unit: "cm"),
                MeasurementEvent(id: "g5", logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .wristCm, value: 16.5, unit: "cm"),
                MeasurementEvent(id: "g6", logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .ankleCm, value: 21.5, unit: "cm"),
                MeasurementEvent(id: "g7", logicalDate: "2026-11-25", recordedAtMs: nowMs, kind: .cmjCm, value: 38.4, unit: "cm"),
            ],
            sleepNightsHours: [7.8, 8.0]
        )

        let sl = DerivedStateEngine.derive(
            profile: AthleteBaselineProfile(goal: AthleteGoalInput(sex: .male, province: .sanLuis, objective: .leanMuscleStages)),
            events: calibratedEvents,
            now: fixedDate
        )

        let mza = DerivedStateEngine.derive(
            profile: AthleteBaselineProfile(goal: AthleteGoalInput(sex: .male, province: .mendoza, objective: .leanMuscleStages)),
            events: calibratedEvents,
            now: fixedDate
        )

        let vol = CoachNLPEngine.parseVolumetric("taper 15x10x5 cm: 50% arroz, 35% pollo, 15% ensalada", province: .sanLuis)

        let out = GoldenOutput(
            generatedFrom: "AxisCore v5.1",
            zeroState: zero,
            calibratedSanLuis: sl,
            calibratedMendoza: mza,
            volumetricTaper: vol
        )
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try enc.encode(out)
        print(String(data: data, encoding: .utf8) ?? "{}")
    }
}
