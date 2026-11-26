import Foundation
import XCTest
@testable import AxisCore

final class MuscleFatigueEngineTests: XCTestCase {
    func testDay1ZeroHistoryLeavesAll14GroupsNeutralWhite() {
        let map = MuscleFatigueEngine.evaluate(MuscleFatigueInput())
        XCTAssertEqual(map.count, 14)
        XCTAssertTrue(map.values.allSatisfy { $0.combined.visualState == .neutral && $0.combined.fatiguePct == 0.0 })
    }

    func testHeavyWorkoutPushesPrimaryToRedAndSupportsUnilateralLR() {
        let now = Date()
        let recentMs = Int64(now.addingTimeInterval(-3600).timeIntervalSince1970 * 1000) // 1h ago
        let sets = (0..<4).map { i in
            WorkoutSetLog(
                id: "s-\(i)",
                sessionId: "sess-1",
                logicalDate: "2026-11-26",
                exerciseId: "bulgarian_split_squat",
                exerciseName: "Sentadilla Búlgara",
                side: .left,
                weightKg: 15.0,
                reps: 10,
                rir: 1,
                isWorkingSet: true,
                loggedAtUnixMs: recentMs
            )
        }
        let map = MuscleFatigueEngine.evaluate(MuscleFatigueInput(workoutSets: sets, now: now))
        let quads = map[.quads]!
        XCTAssertEqual(quads.left.visualState, .restRequired)
        XCTAssertEqual(quads.right.visualState, .neutral)
        XCTAssertTrue(quads.isAsymmetric)
        XCTAssertGreaterThan(quads.left.hoursUntilNotRed, 0.0)
    }

    func testSupercompensationGreenWindowLasts18HoursThenReturnsToWhite() {
        let now = Date()
        let threeDaysAgoMs = Int64(now.addingTimeInterval(-75 * 3600).timeIntervalSince1970 * 1000)
        let eightDaysAgoMs = Int64(now.addingTimeInterval(-192 * 3600).timeIntervalSince1970 * 1000)

        let justRecoveredSet = WorkoutSetLog(
            id: "s-green",
            sessionId: "sess-g",
            logicalDate: "2026-11-23",
            exerciseId: "curl_martillo_parado",
            exerciseName: "Curl Martillo",
            side: .bilateral,
            weightKg: 10.0,
            reps: 10,
            rir: 2,
            isWorkingSet: true,
            loggedAtUnixMs: threeDaysAgoMs
        )
        let oldSet = WorkoutSetLog(
            id: "s-old",
            sessionId: "sess-o",
            logicalDate: "2026-11-18",
            exerciseId: "curl_martillo_parado",
            exerciseName: "Curl Martillo",
            side: .bilateral,
            weightKg: 10.0,
            reps: 10,
            rir: 2,
            isWorkingSet: true,
            loggedAtUnixMs: eightDaysAgoMs
        )

        let greenMap = MuscleFatigueEngine.evaluate(MuscleFatigueInput(workoutSets: [justRecoveredSet], now: now))
        XCTAssertEqual(greenMap[.biceps]?.combined.visualState, .justRecovered)
        XCTAssertNotNil(greenMap[.biceps]?.combined.greenWindowHoursRemaining)

        let neutralMap = MuscleFatigueEngine.evaluate(MuscleFatigueInput(workoutSets: [oldSet], now: now))
        XCTAssertEqual(neutralMap[.biceps]?.combined.visualState, .neutral)
    }

    func testSleepDebtSlowsRecoveryAndLumbarPainForcesLowerBackRed() {
        let now = Date()
        let map = MuscleFatigueEngine.evaluate(
            MuscleFatigueInput(
                sleepDebtHours: 3.2,
                proteinRatio: 0.45,
                hasMealsLogged: true,
                spinePain: 4,
                now: now
            )
        )
        XCTAssertEqual(map[.lowerBack]?.combined.visualState, .restRequired)
        XCTAssertTrue(map[.lowerBack]?.activeModifiers.contains(where: { $0.contains("Deuda de sueño") }) ?? false)
    }

    func testRedMuscleBlocksRoutineExerciseAndSuggestsFreshSubstitute() {
        let now = Date()
        let recentMs = Int64(now.addingTimeInterval(-1800).timeIntervalSince1970 * 1000)
        let sets = (0..<4).map { i in
            WorkoutSetLog(
                id: "q-\(i)",
                sessionId: "sess-q",
                logicalDate: "2026-11-26",
                exerciseId: "bulgarian_split_squat",
                exerciseName: "Sentadilla Búlgara",
                side: .bilateral,
                weightKg: 15.0,
                reps: 10,
                rir: 1,
                isWorkingSet: true,
                loggedAtUnixMs: recentMs
            )
        }
        let map = MuscleFatigueEngine.evaluate(MuscleFatigueInput(workoutSets: sets, now: now))
        let bss = ExerciseCatalog.allExercises.first { $0.id == "bulgarian_split_squat" }!
        let check = MuscleFatigueEngine.isExerciseBlockedByFatigue(exercise: bss, states: map)
        XCTAssertTrue(check.blocked)
        XCTAssertEqual(check.muscleName, "Cuádriceps")

        let sub = MuscleFatigueEngine.suggestedFreshSubstitute(for: bss, states: map, spinePhase: .phase1, clearance: SpineClearance())
        XCTAssertNotNil(sub)
        XCTAssertNotEqual(sub?.id, bss.id)
    }
}
