import Foundation
import XCTest
@testable import AxisCore

final class ProgressionAndPrecisionTests: XCTestCase {
    func testAllExerciseCatalogMuscleKeysMapToAnatomicalGroup() {
        var unmapped: Set<String> = []
        for ex in ExerciseCatalog.allExercises {
            for key in ex.primaryMuscles + ex.synergistMuscles + ex.stabilizerMuscles {
                if MuscleFatigueEngine.mapCatalogMuscleKey(key) == nil {
                    unmapped.insert(key)
                }
            }
        }
        XCTAssertTrue(unmapped.isEmpty, "Unmapped catalog muscle keys found: \(unmapped.sorted())")
    }

    func testMuscleGroupsHaveDifferentiatedRecoveryTimelines() {
        XCTAssertLessThan(AnatomicalMuscleGroup.calves.t90Hours, AnatomicalMuscleGroup.biceps.t90Hours)
        XCTAssertLessThan(AnatomicalMuscleGroup.biceps.t90Hours, AnatomicalMuscleGroup.chest.t90Hours)
        XCTAssertLessThan(AnatomicalMuscleGroup.chest.t90Hours, AnatomicalMuscleGroup.glutes.t90Hours)
        XCTAssertLessThan(AnatomicalMuscleGroup.glutes.t90Hours, AnatomicalMuscleGroup.quads.t90Hours)
        XCTAssertLessThan(AnatomicalMuscleGroup.quads.t90Hours, AnatomicalMuscleGroup.hamstrings.t90Hours)
        XCTAssertLessThan(AnatomicalMuscleGroup.calves.eccentricPeakHours, AnatomicalMuscleGroup.hamstrings.eccentricPeakHours)
    }

    func testCyclingInducesLessDelayedEccentricFatigueThanRunning() {
        let now = Date()
        let twentyEightHoursAgoMs = Int64(now.addingTimeInterval(-28 * 3600).timeIntervalSince1970 * 1000)
        let run = CardioSessionRecord(
            id: "r1", logicalDate: "2026-12-01",
            startedAtMs: twentyEightHoursAgoMs - 1_800_000, finishedAtMs: twentyEightHoursAgoMs,
            activity: .running, distanceKm: 5.0, movingSeconds: 1800, elapsedSeconds: 1800,
            avgPaceSecPerKm: 360, avgSpeedKmh: 10.0, maxSpeedKmh: 12.0,
            elevationGainM: 30, elevationLossM: 30, caloriesKcal: 360,
            avgCadenceSpm: 170, surface: "Asfalto", heelLiftWorn: false, splits: [], routeSegments: []
        )
        let ride = CardioSessionRecord(
            id: "c1", logicalDate: "2026-12-01",
            startedAtMs: twentyEightHoursAgoMs - 1_800_000, finishedAtMs: twentyEightHoursAgoMs,
            activity: .cycling, distanceKm: 12.0, movingSeconds: 1800, elapsedSeconds: 1800,
            avgPaceSecPerKm: nil, avgSpeedKmh: 24.0, maxSpeedKmh: 30.0,
            elevationGainM: 30, elevationLossM: 30, caloriesKcal: 300,
            avgCadenceSpm: nil, surface: "Asfalto", heelLiftWorn: false, splits: [], routeSegments: []
        )

        let runMap = MuscleFatigueEngine.evaluate(MuscleFatigueInput(cardioSessions: [run], now: now))
        let rideMap = MuscleFatigueEngine.evaluate(MuscleFatigueInput(cardioSessions: [ride], now: now))
        XCTAssertGreaterThan(runMap[.quads]!.combined.fatiguePct, rideMap[.quads]!.combined.fatiguePct)
        XCTAssertGreaterThan(runMap[.hamstrings]!.combined.fatiguePct, rideMap[.hamstrings]!.combined.fatiguePct)
    }

    func testFailureAndDropsetGenerateHigherLocalFatigue() {
        let now = Date()
        let recentMs = Int64(now.addingTimeInterval(-1800).timeIntervalSince1970 * 1000)
        let normalSet = WorkoutSetLog(
            id: "n1", sessionId: "s1", logicalDate: "2026-12-02",
            exerciseId: "curl_biceps_barra", exerciseName: "Curl bíceps",
            weightKg: 25.0, reps: 10, rir: 2, isWorkingSet: true, loggedAtUnixMs: recentMs
        )
        let failureDropset = WorkoutSetLog(
            id: "f1", sessionId: "s2", logicalDate: "2026-12-02",
            exerciseId: "curl_biceps_barra", exerciseName: "Curl bíceps",
            weightKg: 25.0, reps: 10, rir: 0, isWorkingSet: true, notes: "Dropset", loggedAtUnixMs: recentMs
        )

        let normalMap = MuscleFatigueEngine.evaluate(MuscleFatigueInput(workoutSets: [normalSet], now: now))
        let hardMap = MuscleFatigueEngine.evaluate(MuscleFatigueInput(workoutSets: [failureDropset], now: now))
        XCTAssertGreaterThan(hardMap[.biceps]!.combined.fatiguePct, normalMap[.biceps]!.combined.fatiguePct)
    }

    func testRIRAdjustedOneRMAccountsForReserveReps() {
        let e1rmRir0 = StrengthEngine.estimate1RMRIRAdjusted(weightKg: 100.0, reps: 5, rir: 0)
        let e1rmRir3 = StrengthEngine.estimate1RMRIRAdjusted(weightKg: 100.0, reps: 5, rir: 3)
        XCTAssertNotNil(e1rmRir0)
        XCTAssertNotNil(e1rmRir3)
        XCTAssertGreaterThan(e1rmRir3!, e1rmRir0! + 8.0)
        XCTAssertEqual(StrengthEngine.estimate1RMRIRAdjusted(weightKg: 80.0, reps: 1, rir: 0) ?? 0, 80.0, accuracy: 0.01)
        XCTAssertNil(StrengthEngine.estimate1RMRIRAdjusted(weightKg: 80.0, reps: 15, rir: 2))
    }

    func testPlateBreakdownRespectsEquipmentInventory() {
        // Gym standard has 20kg bar + 20, 15, 10, 5, 2.5, 1.25 kg plates
        let gymRes = PlateLoader.plateBreakdown(targetKg: 85.0, mode: .barbell, profile: .gymStandard)
        XCTAssertEqual(gymRes.achievedKg, 85.0, accuracy: 0.01)
        // Per side = (85 - 20) / 2 = 32.5 -> 20 + 10 + 2.5
        XCTAssertEqual(gymRes.platesPerSide, [20.0, 10.0, 2.5])
        XCTAssertTrue(gymRes.summaryText.contains("Por lado:"))

        let gym50 = PlateLoader.plateBreakdown(targetKg: 50.0, mode: .barbell, profile: .gymStandard)
        XCTAssertEqual(gym50.achievedKg, 50.0, accuracy: 0.01)
        // Per side = 15 kg; sum of platesPerSide * 2 + bar must match achievedKg exactly
        let reconstructed = gym50.barOrHandleKg + 2.0 * gym50.platesPerSide.reduce(0.0, +)
        XCTAssertEqual(reconstructed, gym50.achievedKg, accuracy: 0.01)
        XCTAssertFalse(gym50.platesPerSide.isEmpty)
    }

    func testAutoProgressionDoubleProgressionLoadIncreaseAndDeload() {
        let ex = ExerciseCatalog.lookup("press_sentado_respaldo")!
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        // Case 1: Hit 12 reps @ RIR 2 -> suggest load increase
        let topOutSet = WorkoutSetLog(
            id: "p1", sessionId: "sess1", logicalDate: "2026-12-01",
            exerciseId: ex.id, exerciseName: ex.displayName,
            weightKg: 20.0, reps: 12, rir: 2, isWorkingSet: true, loggedAtUnixMs: nowMs - 86_400_000
        )
        let inc = ProgressionEngine.suggestNextTarget(
            exercise: ex,
            historySets: [topOutSet],
            repRange: 8...12,
            readinessScore: 88.0,
            spineTrafficLight: .green,
            muscleStates: [:],
            equipmentProfile: .gymStandard
        )
        XCTAssertEqual(inc.action, .increaseLoad)
        XCTAssertGreaterThan(inc.suggestedWeightKg, 20.0)
        XCTAssertEqual(inc.suggestedReps, 8)

        // Case 2: Hit 9 reps @ RIR 2 -> suggest +1 rep (double progression)
        let midSet = WorkoutSetLog(
            id: "p2", sessionId: "sess2", logicalDate: "2026-12-01",
            exerciseId: ex.id, exerciseName: ex.displayName,
            weightKg: 20.0, reps: 9, rir: 2, isWorkingSet: true, loggedAtUnixMs: nowMs - 86_400_000
        )
        let addRep = ProgressionEngine.suggestNextTarget(
            exercise: ex,
            historySets: [midSet],
            repRange: 8...12,
            readinessScore: 85.0,
            spineTrafficLight: .green,
            muscleStates: [:],
            equipmentProfile: .gymStandard
        )
        XCTAssertEqual(addRep.action, .addReps)
        XCTAssertEqual(addRep.suggestedWeightKg, 20.0, accuracy: 0.01)
        XCTAssertEqual(addRep.suggestedReps, 10)

        // Case 3: Deload active -> reduces weight and targets RIR 3
        let deload = ProgressionEngine.suggestNextTarget(
            exercise: ex,
            historySets: [topOutSet],
            repRange: 8...12,
            readinessScore: 85.0,
            spineTrafficLight: .green,
            muscleStates: [:],
            equipmentProfile: .gymStandard,
            deloadActive: true
        )
        XCTAssertEqual(deload.action, .deload)
        XCTAssertLessThan(deload.suggestedWeightKg, 20.0)
        XCTAssertEqual(deload.targetRIR, 3)
    }

    func testPRDetectionIgnoresWarmupsAndDetectsWeightE1RMVolume() {
        let prev = WorkoutSetLog(
            id: "old", sessionId: "s1", logicalDate: "2026-11-25",
            exerciseId: "curl_biceps_barra", exerciseName: "Curl bíceps",
            weightKg: 30.0, reps: 8, rir: 2, isWorkingSet: true, loggedAtUnixMs: 1000
        )
        let warmup = WorkoutSetLog(
            id: "w1", sessionId: "s2", logicalDate: "2026-12-02",
            exerciseId: "curl_biceps_barra", exerciseName: "Curl bíceps",
            weightKg: 40.0, reps: 10, rir: 2, isWorkingSet: false, loggedAtUnixMs: 2000
        )
        XCTAssertTrue(ProgressionEngine.detectPRs(candidateSet: warmup, priorSets: [prev]).isEmpty)

        let prSet = WorkoutSetLog(
            id: "new", sessionId: "s2", logicalDate: "2026-12-02",
            exerciseId: "curl_biceps_barra", exerciseName: "Curl bíceps",
            weightKg: 32.5, reps: 9, rir: 2, isWorkingSet: true, loggedAtUnixMs: 2000
        )
        let hits = ProgressionEngine.detectPRs(candidateSet: prSet, priorSets: [prev])
        XCTAssertEqual(Set(hits.map(\.kind)), Set([.weight, .e1RM, .setVolume]))
    }

    func testWeeklyVolumeZonesAndDeloadTrigger() {
        let now = Date()
        let recentMs = Int64(now.addingTimeInterval(-3600).timeIntervalSince1970 * 1000)
        // 22 working sets of quads + 22 working sets of chest -> 2 muscles over MRV -> triggers deload
        var sets: [WorkoutSetLog] = []
        for i in 0..<22 {
            sets.append(WorkoutSetLog(
                id: "q-\(i)", sessionId: "sq", logicalDate: "2026-12-02",
                exerciseId: "split_squat", exerciseName: "Split Squat",
                weightKg: 20.0, reps: 10, rir: 2, isWorkingSet: true, loggedAtUnixMs: recentMs
            ))
            sets.append(WorkoutSetLog(
                id: "c-\(i)", sessionId: "sc", logicalDate: "2026-12-02",
                exerciseId: "flexiones_press_piso", exerciseName: "Flexiones",
                weightKg: 10.0, reps: 12, rir: 2, isWorkingSet: true, loggedAtUnixMs: recentMs
            ))
        }
        let volumes = ProgressionEngine.weeklyMuscleVolumeStatuses(workoutSets: sets, weeklyRunningKm: 15.0, now: now)
        let quadsVol = volumes.first(where: { $0.group == .quads })!
        XCTAssertEqual(quadsVol.zone, .overMRV)
        XCTAssertLessThan(quadsVol.mrv, 20.0) // discounted by running km

        let deload = ProgressionEngine.evaluateDeloadNeed(workoutSets: sets, weeklyRunningKm: 15.0, readinessScore: 80.0, now: now)
        XCTAssertTrue(deload.shouldDeload)
        XCTAssertGreaterThanOrEqual(deload.musclesOverMRV.count, 2)
    }

    func testEquipmentAlternativesMatchPrimaryMusclesAndPassSafety() {
        let ex = ExerciseCatalog.lookup("split_squat")!
        let alts = ProgressionEngine.suggestEquipmentAlternatives(
            for: ex,
            muscleStates: [:],
            spinePhase: .phase1,
            clearance: SpineClearance(),
            trafficLight: .green,
            equipmentProfile: .gymStandard,
            limit: 5
        )
        XCTAssertFalse(alts.isEmpty)
        XCTAssertTrue(alts.allSatisfy { $0.id != ex.id })
        let targetPrimaries = Set(ex.primaryMuscles.compactMap { MuscleFatigueEngine.mapCatalogMuscleKey($0) })
        for alt in alts {
            let primaries = Set(alt.primaryMuscles.compactMap { MuscleFatigueEngine.mapCatalogMuscleKey($0) })
            XCTAssertFalse(targetPrimaries.intersection(primaries).isEmpty, "Substitute \(alt.id) should overlap primary muscles")
        }
        // Top-ranked alternative must target lead primary (quads)
        let firstPrimaries = Set(alts[0].primaryMuscles.compactMap { MuscleFatigueEngine.mapCatalogMuscleKey($0) })
        XCTAssertTrue(firstPrimaries.contains(.quads))
    }
}
