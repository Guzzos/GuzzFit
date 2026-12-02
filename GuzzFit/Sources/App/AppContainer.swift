import Foundation
import Observation
import AxisCore

/// Daily clinical, nutritional, sleep, and BodyMap store.
/// `bodyMapDataVersion` increments ONLY when workouts, pain check-ins, or recovery states mutate,
/// ensuring 1 Hz run telemetry never triggers BodyMap re-renders (`FM-PERF-02`).
@MainActor
@Observable
public final class DailyStore {
    public var snapshot: DailySnapshot
    public private(set) var prescription: DailyPrescription
    public private(set) var logicalDate: String
    public private(set) var todayMeals: [MealLogSnapshot] = []
    public private(set) var todayWorkouts: [WorkoutSetLog] = []
    public private(set) var bodyMapDataVersion: Int = 0
    public var waterIntakeMlToday: Double = 0.0
    public var latestFastedWeightKg: Double?
    public var minimalModeEnabled: Bool = false {
        didSet { persistState() }
    }
    public var recentSleepNightsHours: [Double?] = []
    public var lastCaffeineHour: Int?
    public var recentStepsSummaries: [DailyStepDeduplicationSummary] = []

    public var lastSpineCheckInLogicalDate: String?
    public private(set) var waterByLogicalDate: [String: Double] = [:]
    public private(set) var fastedWeightsByLogicalDate: [String: Double] = [:]
    public private(set) var dailyIntakeKcalByLogicalDate: [String: Double] = [:]
    public var previousAdaptiveTDEE: Double?
    public var returnHoldOutStartDate: Date?
    public var baselineFingerTaps: Int = 62
    public var latestFingerTapRatio: Double?

    public private(set) var measurementEvents: [MeasurementEvent] = []
    public private(set) var sleepSessions: [SleepSessionRecord] = []
    public private(set) var userContainers: [UserContainerSpec] = UserContainerSpec.defaultArgentineContainers
    public var athleteGoal: AthleteGoalInput = AthleteGoalInput()
    public var activeSleepBedMs: Int64?
    public var birthDateISO: String?
    public var userDisplayName: String = ""
    public var customRoutineIds: [ExerciseID]?
    public var selectedWeekRamp: Int = 1
    public var recentRunMinutesByLogicalDate: [String: Double] = [:]
    public var cardioHistory: [CardioSessionRecord] = []
    public var biomarkerLabs: BiomarkerLabValues = BiomarkerLabValues()
    public var weeklyPlan: [String: WeeklyDayPlan] = WeeklyDayPlan.defaultSchedule()
    public var selectedTrainDay: WeekdayKey = WeekdayKey.today()
    public var activeUsageDates: Set<String> = []
    public var dailyStrengthSessions: [DailyStrengthSessionRecord] = []
    public private(set) var allWorkoutHistorySets: [WorkoutSetLog] = []
    public var deloadModeActive: Bool = UserDefaults.standard.bool(forKey: "guzzfit.deload_mode_active") {
        didSet {
            UserDefaults.standard.set(deloadModeActive, forKey: "guzzfit.deload_mode_active")
        }
    }
    public private(set) var muscleFatigueMap: [AnatomicalMuscleGroup: MuscleGroupStatus] = [:]
    public private(set) var derivedState: DerivedState = DerivedStateEngine.derive(
        profile: AthleteBaselineProfile(),
        events: DerivedEventLog()
    )

    public var logicalCutoffHour: Int

    private let databaseManager: DatabaseManager
    private let stateStore: LocalProfileStateStore
    private var persistTask: Task<Void, Never>?

    public init(databaseManager: DatabaseManager, logicalCutoffHour: Int = 4, now: Date = Date()) {
        self.databaseManager = databaseManager
        self.logicalCutoffHour = logicalCutoffHour
        self.stateStore = LocalProfileStateStore(directoryURL: databaseManager.userDatabaseDirectoryURL)

        let todayLogical = LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour)
        self.logicalDate = todayLogical

        if let saved = stateStore.load() {
            var restored = saved.snapshot
            restored.now = now
            self.snapshot = restored
            self.lastSpineCheckInLogicalDate = saved.lastSpineCheckInLogicalDate
            self.waterByLogicalDate = saved.waterByLogicalDate
            self.fastedWeightsByLogicalDate = saved.fastedWeightsByLogicalDate
            self.dailyIntakeKcalByLogicalDate = saved.dailyIntakeKcalByLogicalDate
            self.recentSleepNightsHours = saved.recentSleepNightsHours
            self.lastCaffeineHour = saved.lastCaffeineHour
            self.minimalModeEnabled = saved.minimalModeEnabled
            self.previousAdaptiveTDEE = saved.previousAdaptiveTDEE
            self.returnHoldOutStartDate = saved.returnHoldOutStartDate
            self.baselineFingerTaps = saved.baselineFingerTaps
            self.latestFingerTapRatio = saved.latestFingerTapRatio
            self.birthDateISO = saved.birthDateISO
            self.athleteGoal = saved.athleteGoal ?? AthleteGoalInput()
            self.userDisplayName = saved.userDisplayName ?? ""
            self.customRoutineIds = saved.customRoutineIds
            self.selectedWeekRamp = saved.selectedWeekRamp ?? 1
            self.recentRunMinutesByLogicalDate = saved.recentRunMinutesByLogicalDate ?? [:]
            self.cardioHistory = saved.cardioHistory ?? []
            self.biomarkerLabs = saved.biomarkerLabs ?? BiomarkerLabValues()
            var loadedPlan = WeeklyDayPlan.defaultSchedule()
            if let savedPlan = saved.weeklyPlan {
                for (k, v) in savedPlan { loadedPlan[k] = v }
            }
            self.weeklyPlan = loadedPlan
            self.activeUsageDates = Set(saved.activeUsageDates ?? [])
            self.dailyStrengthSessions = saved.dailyStrengthSessions ?? []
            self.waterIntakeMlToday = saved.waterByLogicalDate[todayLogical] ?? 0.0
            self.latestFastedWeightKg = saved.fastedWeightsByLogicalDate[todayLogical] ?? restored.massKg
            self.prescription = PrescriptionEngine.evaluate(snapshot: restored, now: now)
        } else {
            var initialSnapshot = DailySnapshot.anonymousBaselinePhase1(now: now)
            initialSnapshot.weeklyCompletedSessions = 0
            self.snapshot = initialSnapshot
            self.prescription = PrescriptionEngine.evaluate(snapshot: initialSnapshot, now: now)
        }

        reloadLogsFromDatabase(now: now)
    }

    private func buildPersistentState() -> DailyPersistentState {
        DailyPersistentState(
            snapshot: snapshot,
            lastSpineCheckInLogicalDate: lastSpineCheckInLogicalDate,
            waterByLogicalDate: waterByLogicalDate,
            fastedWeightsByLogicalDate: fastedWeightsByLogicalDate,
            dailyIntakeKcalByLogicalDate: dailyIntakeKcalByLogicalDate,
            recentSleepNightsHours: recentSleepNightsHours,
            lastCaffeineHour: lastCaffeineHour,
            minimalModeEnabled: minimalModeEnabled,
            previousAdaptiveTDEE: previousAdaptiveTDEE,
            returnHoldOutStartDate: returnHoldOutStartDate,
            baselineFingerTaps: baselineFingerTaps,
            latestFingerTapRatio: latestFingerTapRatio,
            birthDateISO: birthDateISO,
            athleteGoal: athleteGoal,
            userDisplayName: userDisplayName.isEmpty ? nil : userDisplayName,
            customRoutineIds: customRoutineIds,
            selectedWeekRamp: selectedWeekRamp,
            recentRunMinutesByLogicalDate: recentRunMinutesByLogicalDate,
            cardioHistory: cardioHistory,
            biomarkerLabs: biomarkerLabs,
            weeklyPlan: weeklyPlan,
            activeUsageDates: activeUsageDates.sorted(),
            dailyStrengthSessions: dailyStrengthSessions
        )
    }

    public var redMuscles3D: [(group: AnatomicalMuscleGroup, hoursUntilNotRed: Double)] {
        AnatomicalMuscleGroup.allCases.compactMap { grp in
            guard let st = muscleFatigueMap[grp], st.combined.visualState == .restRequired else { return nil }
            return (grp, max(1.0, st.combined.hoursUntilNotRed))
        }
    }

    public var usageStreakDays: Int {
        guard !activeUsageDates.isEmpty else { return 0 }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = LogicalClock.buenosAiresTimeZone
        var cursor = Date()
        var dayStr = LogicalClock.logicalDay(for: cursor, cutoffHour: logicalCutoffHour)
        if !activeUsageDates.contains(dayStr) {
            cursor = cal.date(byAdding: .day, value: -1, to: cursor) ?? cursor
            dayStr = LogicalClock.logicalDay(for: cursor, cutoffHour: logicalCutoffHour)
            if !activeUsageDates.contains(dayStr) { return 0 }
        }
        var streak = 0
        while activeUsageDates.contains(dayStr) {
            streak += 1
            cursor = cal.date(byAdding: .day, value: -1, to: cursor) ?? cursor
            dayStr = LogicalClock.logicalDay(for: cursor, cutoffHour: logicalCutoffHour)
        }
        return streak
    }

    public func markUsageToday(now: Date = Date()) {
        let day = LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour)
        activeUsageDates.insert(day)
    }

    public func dayPlan(for day: WeekdayKey) -> WeeklyDayPlan {
        weeklyPlan[day.rawValue] ?? WeeklyDayPlan.defaultSchedule()[day.rawValue] ?? WeeklyDayPlan(dayType: .strength)
    }

    public func updateDayType(_ type: DayTrainingType, for day: WeekdayKey) {
        var plan = dayPlan(for: day)
        plan.dayType = type
        if type == .strength && plan.exerciseIds.isEmpty {
            plan.exerciseIds = WeeklyDayPlan.defaultSchedule()[WeekdayKey.mon.rawValue]?.exerciseIds ?? []
        }
        weeklyPlan[day.rawValue] = plan
        persistState()
    }

    public func updateDayExercises(_ exerciseIds: [ExerciseID], for day: WeekdayKey) {
        var plan = dayPlan(for: day)
        plan.exerciseIds = exerciseIds
        weeklyPlan[day.rawValue] = plan
        if day == WeekdayKey.today() {
            customRoutineIds = exerciseIds
        }
        persistState()
    }

    public func recordDailyStrengthSession(sessionId: String, weekday: WeekdayKey, now: Date = Date()) {
        let day = LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour)
        let sets = (try? databaseManager.userDatabase?.fetchWorkoutSets(logicalDate: day))?.filter { $0.sessionId == sessionId } ?? todayWorkouts.filter { $0.sessionId == sessionId }
        guard !sets.isEmpty else { return }
        var grouped: [ExerciseID: [WorkoutSetLog]] = [:]
        var order: [ExerciseID] = []
        for s in sets where s.isWorkingSet {
            if grouped[s.exerciseId] == nil { order.append(s.exerciseId) }
            grouped[s.exerciseId, default: []].append(s)
        }
        let perfs: [DailyExercisePerformance] = order.compactMap { exId in
            guard let items = grouped[exId], let first = items.first else { return nil }
            let reps = items.reduce(0) { $0 + $1.reps }
            let maxKg = items.map(\.weightKg).max() ?? 0.0
            let vol = items.reduce(0.0) { $0 + $1.weightKg * Double($1.reps) }
            return DailyExercisePerformance(
                exerciseId: exId,
                exerciseName: first.exerciseName,
                completedSets: items.count,
                totalReps: reps,
                maxWeightKg: maxKg,
                totalVolumeKg: vol
            )
        }
        guard !perfs.isEmpty else { return }
        let rec = DailyStrengthSessionRecord(
            id: sessionId,
            logicalDate: day,
            weekdayKey: weekday.rawValue,
            finishedAtMs: Int64(now.timeIntervalSince1970 * 1000),
            exercises: perfs
        )
        dailyStrengthSessions.insert(rec, at: 0)
        markUsageToday(now: now)
        persistState()
    }

    public func saveCardioSession(_ record: CardioSessionRecord, now: Date = Date()) {
        var compact = record
        compact.routeSegments = CardioEngine.downsampleRoute(record.routeSegments, maxPointsTotal: 300)
        cardioHistory.insert(compact, at: 0)
        recentRunMinutesByLogicalDate[record.logicalDate, default: 0.0] += record.movingSeconds / 60.0
        markUsageToday(now: now)
        recomputeDerivedState(now: now)
        refreshPrescription(now: now)
        persistState()
    }

    public func persistState() {
        persistTask?.cancel()
        let state = buildPersistentState()
        let store = stateStore
        persistTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard !Task.isCancelled else { return }
            await Task.detached(priority: .utility) {
                store.save(state)
            }.value
        }
    }

    public func flushPersistenceNow() {
        persistTask?.cancel()
        persistTask = nil
        stateStore.save(buildPersistentState())
    }

    public func refreshPrescription(now: Date = Date()) {
        snapshot.now = now
        let newDay = LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour)
        if newDay != logicalDate {
            logicalDate = newDay
            waterIntakeMlToday = waterByLogicalDate[newDay] ?? 0.0
            latestFastedWeightKg = fastedWeightsByLogicalDate[newDay] ?? latestFastedWeightKg
        }
        prescription = PrescriptionEngine.evaluate(snapshot: snapshot, now: now)
        persistState()
    }

    public func reloadLogsFromDatabase(now: Date = Date()) {
        let day = LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour)
        logicalDate = day
        waterIntakeMlToday = waterByLogicalDate[day] ?? waterIntakeMlToday
        guard let userDB = databaseManager.userDatabase else { return }
        if let meals = try? userDB.fetchMealLogs(logicalDate: day) {
            todayMeals = meals
            let total = meals.reduce(0.0) { $0 + $1.totalKcal }
            if total > 0 {
                dailyIntakeKcalByLogicalDate[day] = total
            }
        }
        if let workouts = try? userDB.fetchWorkoutSets(logicalDate: day) {
            todayWorkouts = workouts
        }
        if let events = try? userDB.fetchMeasurementEvents() {
            measurementEvents = events
        }
        if let sleeps = try? userDB.fetchSleepSessions() {
            sleepSessions = sleeps
            activeSleepBedMs = sleeps.last(where: { $0.wakeMs == nil })?.bedMs
        }
        if let savedContainers = try? userDB.fetchUserContainers(), !savedContainers.isEmpty {
            let defaultsById = Dictionary(uniqueKeysWithValues: UserContainerSpec.defaultArgentineContainers.map { ($0.id, $0) })
            userContainers = savedContainers.map { rec in
                var base = defaultsById[rec.id] ?? UserContainerSpec(id: rec.id, name: rec.name, volumeMl: rec.volumeMl)
                base.volumeMl = rec.volumeMl
                base.calibrated = rec.calibrated
                return base
            }
        }
        recomputeDerivedState(now: now)
        bodyMapDataVersion &+= 1
    }

    public func recomputeDerivedState(now: Date = Date()) {
        let totalKcal = todayMeals.reduce(0.0) { $0 + $1.totalKcal }
        let totalProt = todayMeals.reduce(0.0) { $0 + $1.totalProteinG }
        let totalFat = todayMeals.reduce(0.0) { $0 + $1.totalFatG }
        let intake = MicronutrientEngine.aggregate(meals: todayMeals)
        let totalSugar = intake.addedSugarG
        let totalFiber = intake.fiberG
        let todayCardioMin = recentRunMinutesByLogicalDate[logicalDate] ?? 0.0

        let nightsFromSessions = sleepSessions.compactMap { $0.durationHours }
        let combinedNights: [Double?] = nightsFromSessions.isEmpty ? recentSleepNightsHours : nightsFromSessions.map { Optional($0) }

        let sevenDaysAgoMs = Int64(now.addingTimeInterval(-7 * 86_400).timeIntervalSince1970 * 1000)
        let dbRunMin = (try? databaseManager.userDatabase?.fetchRecentEnduranceMinutes(sinceEpochMs: sevenDaysAgoMs)) ?? 0.0
        let localRunMin = recentRunMinutesByLogicalDate.values.reduce(0.0, +)
        let endurance7d = max(dbRunMin, localRunMin)

        var baCal = Calendar(identifier: .gregorian)
        baCal.timeZone = LogicalClock.buenosAiresTimeZone
        let curHour = baCal.component(.hour, from: now)
        let cafHoursAgo: Double? = lastCaffeineHour.map { cafHr in
            let diff = curHour >= cafHr ? (curHour - cafHr) : (24 - cafHr + curHour)
            return Double(diff)
        }

        let profile = AthleteBaselineProfile(
            ageYears: snapshot.ageYears,
            birthDateISO: birthDateISO,
            spinePhase: snapshot.phase,
            clearance: snapshot.clearance,
            latestLumbarPain: snapshot.latestPainScore,
            redFlags: snapshot.latestRedFlags,
            goal: athleteGoal
        )
        let allWorkouts = (try? databaseManager.userDatabase?.fetchAllWorkoutSets()) ?? todayWorkouts
        self.allWorkoutHistorySets = allWorkouts
        let sevenDaysAgoMsInt64 = Int64(now.addingTimeInterval(-7 * 86_400).timeIntervalSince1970 * 1000)
        let recentWorkouts7d = allWorkouts.filter { $0.loggedAtUnixMs >= sevenDaysAgoMsInt64 }
        let strengthSessions7d = max(snapshot.weeklyCompletedSessions, Set(recentWorkouts7d.map(\.sessionId)).count)
        let workingSets7d = recentWorkouts7d.filter(\.isWorkingSet).count
        let avgDailySteps7d: Int? = recentStepsSummaries.isEmpty ? nil : Int((Double(recentStepsSummaries.map(\.netNeatSteps).reduce(0, +)) / Double(recentStepsSummaries.count)).rounded())

        let histWindow = fetchLastNDaysNutritionAndWeights(days: 28, now: now)
        let adaptiveRes = EnergyEngine.adaptiveTDEE(
            dailyIntakesKcal: histWindow.intakes,
            dailyFastedWeightsKg: histWindow.weights,
            holdOutActive: isHoldOutActive,
            previousTDEE: previousAdaptiveTDEE
        )
        if let updatedAdaptive = adaptiveRes.recommendedTDEE, !adaptiveRes.isHoldOutPaused {
            previousAdaptiveTDEE = updatedAdaptive
        }

        let events = DerivedEventLog(
            measurements: measurementEvents,
            sleepNightsHours: combinedNights,
            loggedCaloriesToday: totalKcal,
            loggedProteinTodayG: totalProt,
            loggedFatTodayG: totalFat,
            loggedAddedSugarTodayG: totalSugar,
            loggedFiberTodayG: totalFiber,
            loggedSetsToday: todayWorkouts.count,
            enduranceMinutes7d: endurance7d,
            lastCaffeineHoursAgo: cafHoursAgo,
            waterLoggedMlToday: waterIntakeMlToday,
            cardioMinutesToday: todayCardioMin,
            loggedMagnesiumMg: intake.magnesiumMg,
            magnesiumCoveragePct: intake.coveragePct(for: "magnesium"),
            strengthSessions7d: strengthSessions7d,
            workingSets7d: workingSets7d,
            avgDailySteps7d: avgDailySteps7d,
            adaptiveTDEEKcal: adaptiveRes.recommendedTDEE,
            ferritinNgMl: biomarkerLabs.ferritinNgMl,
            vitDNgMl: biomarkerLabs.vitDNgMl
        )
        let nextDerived = DerivedStateEngine.derive(profile: profile, events: events, now: now)
        derivedState = nextDerived
        snapshot.ageYears = nextDerived.resolvedAgeYears
        snapshot.activityFactor = nextDerived.computedActivityFactor
        athleteGoal.activityLevel = GoalEngine.inferActivityLevel(
            ageYears: nextDerived.resolvedAgeYears,
            strengthSessions7d: strengthSessions7d,
            workingSets7d: workingSets7d,
            cardioMinutes7d: endurance7d,
            avgDailySteps7d: avgDailySteps7d
        ).level
        athleteGoal.targetBodyFatPct = nextDerived.autoTargetBodyFatPct
        snapshot.sex = athleteGoal.sex == .male ? .male : .female
        snapshot.sleepDebtHours = nextDerived.sleep.ewmaDebtHours

        let fatigueInput = MuscleFatigueInput(
            workoutSets: allWorkouts,
            cardioSessions: cardioHistory,
            sleepDebtHours: nextDerived.sleep.ewmaDebtHours,
            proteinRatio: nextDerived.nutritionTargets.proteinG > 0 ? (totalProt / nextDerived.nutritionTargets.proteinG) : 1.0,
            hasMealsLogged: !todayMeals.isEmpty,
            isDeficit: athleteGoal.objective == .fatLossClean,
            hydrationRatio: nextDerived.nutritionTargets.hydrationTargetMl > 0 ? (waterIntakeMlToday / nextDerived.nutritionTargets.hydrationTargetMl) : 1.0,
            lowMagnesium: intake.coveragePct(for: "magnesium") >= 60.0 && intake.magnesiumMg < 240.0,
            ageYears: nextDerived.resolvedAgeYears,
            spinePain: snapshot.latestPainScore,
            now: now
        )
        muscleFatigueMap = MuscleFatigueEngine.evaluate(fatigueInput)
        bodyMapDataVersion &+= 1
    }

    public func buildFullHistoryJSONData(now: Date = Date()) -> Data? {
        struct FullHistoryExport: Codable {
            let schemaVersion: Int
            let exportedAtISO: String
            let app: String
            let derivedState: DerivedState
            let persistentState: DailyPersistentState
            let allMealLogs: [MealLogSnapshot]
            let allWorkoutSets: [WorkoutSetLog]
            let allMeasurementEvents: [MeasurementEvent]
            let allSleepSessions: [SleepSessionRecord]
            let allUserContainers: [UserContainerRecord]
            let allGPSSessions: [RunSessionExport]

            struct RunSessionExport: Codable {
                let sessionId: String
                let startedAtMs: Int64
                let points: [RunGPSPoint]
            }
        }

        let db = databaseManager.userDatabase
        let allMeals = (try? db?.fetchAllMealLogs()) ?? todayMeals
        let allWorkouts = (try? db?.fetchAllWorkoutSets()) ?? todayWorkouts
        let allMeasures = (try? db?.fetchMeasurementEvents()) ?? measurementEvents
        let allSleeps = (try? db?.fetchSleepSessions()) ?? sleepSessions
        let allContainers = (try? db?.fetchUserContainers()) ?? []
        let allRuns = ((try? db?.fetchAllRunSessionsWithPoints()) ?? []).map {
            FullHistoryExport.RunSessionExport(sessionId: $0.sessionId, startedAtMs: $0.startedAtMs, points: $0.points)
        }

        let payload = FullHistoryExport(
            schemaVersion: 2,
            exportedAtISO: ISO8601DateFormatter().string(from: now),
            app: "Guzzfit",
            derivedState: derivedState,
            persistentState: buildPersistentState(),
            allMealLogs: allMeals,
            allWorkoutSets: allWorkouts,
            allMeasurementEvents: allMeasures,
            allSleepSessions: allSleeps,
            allUserContainers: allContainers,
            allGPSSessions: allRuns
        )
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        return try? enc.encode(payload)
    }

    public var weeklyRunningKm7d: Double {
        let cutoffMs = Int64(Date().addingTimeInterval(-7.0 * 86_400.0).timeIntervalSince1970 * 1000.0)
        return cardioHistory
            .filter { $0.activity == .running && $0.finishedAtMs >= cutoffMs }
            .reduce(0.0) { $0 + $1.distanceKm }
    }

    public var weeklyMuscleVolumeStatuses: [MuscleWeeklyVolumeStatus] {
        ProgressionEngine.weeklyMuscleVolumeStatuses(
            workoutSets: allWorkoutHistorySets,
            weeklyRunningKm: weeklyRunningKm7d
        )
    }

    public var deloadAssessment: DeloadAssessment {
        ProgressionEngine.evaluateDeloadNeed(
            workoutSets: allWorkoutHistorySets,
            weeklyRunningKm: weeklyRunningKm7d,
            readinessScore: derivedState.readinessScore
        )
    }

    public func progressionSuggestion(
        for exercise: ExerciseDefinition,
        equipmentProfile: EquipmentProfile
    ) -> ProgressionSuggestion {
        ProgressionEngine.suggestNextTarget(
            exercise: exercise,
            historySets: allWorkoutHistorySets,
            repRange: 8...12,
            readinessScore: derivedState.readinessScore,
            spineTrafficLight: prescription.spineTrafficLight,
            muscleStates: muscleFatigueMap,
            equipmentProfile: equipmentProfile,
            deloadActive: deloadModeActive
        )
    }

    public func buildWorkoutsCSVData() -> Data? {
        let db = databaseManager.userDatabase
        let sets = ((try? db?.fetchAllWorkoutSets()) ?? allWorkoutHistorySets)
            .sorted { $0.loggedAtUnixMs < $1.loggedAtUnixMs }
        var lines: [String] = [
            "fecha,sesion_id,ejercicio_id,ejercicio,lado,peso_kg,reps,rir,rpe,es_serie_efectiva,e1rm_rir_kg,volumen_kg,notas"
        ]
        func csvEscape(_ raw: String) -> String {
            let escaped = raw.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        for s in sets {
            let e1rm = StrengthEngine.estimate1RMRIRAdjusted(weightKg: s.weightKg, reps: s.reps, rir: s.rir)
            let e1rmStr = e1rm.map { String(format: "%.1f", $0) } ?? ""
            let rpeStr = s.rpe.map { String(format: "%.1f", $0) } ?? ""
            let vol = s.weightKg * Double(s.reps)
            let row = [
                s.logicalDate,
                s.sessionId,
                s.exerciseId,
                csvEscape(s.exerciseName),
                s.side.rawValue,
                String(format: "%.2f", s.weightKg),
                "\(s.reps)",
                "\(s.rir)",
                rpeStr,
                s.isWorkingSet ? "1" : "0",
                e1rmStr,
                String(format: "%.1f", vol),
                csvEscape(s.notes ?? "")
            ].joined(separator: ",")
            lines.append(row)
        }
        return lines.joined(separator: "\n").data(using: .utf8)
    }

    @discardableResult
    public func recordValidatedMeasurement(
        kind: MeasurementKind,
        value: Double,
        unit: String,
        protocolNote: String? = "en ayunas",
        confirmOverride: Bool = false,
        now: Date = Date()
    ) -> PlausibilityVerdict {
        let resolvedAge = DerivedStateEngine.computeAgeYears(
            birthDateISO: birthDateISO,
            fallbackAgeYears: snapshot.ageYears,
            now: now
        )
        let verdict = PlausibilityEngine.evaluateMeasurement(
            kind: kind,
            value: value,
            ageYears: resolvedAge,
            at: now,
            history: measurementEvents
        )
        switch verdict {
        case .reject:
            return verdict
        case .confirm where !confirmOverride:
            return verdict
        case .accept, .confirm:
            let ev = MeasurementEvent(
                logicalDate: LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour),
                recordedAtMs: Int64(now.timeIntervalSince1970 * 1000),
                kind: kind,
                value: value,
                unit: unit,
                source: "lab_manual",
                plausibility: confirmOverride ? .confirmed : .accept,
                protocolNote: protocolNote
            )
            try? databaseManager.userDatabase?.recordMeasurementEvent(ev)
            measurementEvents.append(ev)
            markUsageToday(now: now)
            if kind == .weightKg { snapshot.massKg = value }
            if kind == .heightCm { snapshot.heightCm = value }
            recomputeDerivedState(now: now)
            refreshPrescription(now: now)
            bodyMapDataVersion &+= 1
            return .accept
        }
    }

    public func toggleNightSleep(now: Date = Date()) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        if let bedMs = activeSleepBedMs, nowMs > bedMs {
            let rec = SleepSessionRecord(
                id: "manual-\(bedMs)",
                logicalDate: LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour),
                bedMs: bedMs,
                wakeMs: nowMs,
                source: "manual_timer",
                isNap: false
            )
            try? databaseManager.userDatabase?.recordSleepSession(rec)
            sleepSessions.append(rec)
            activeSleepBedMs = nil
            UserDefaults.standard.removeObject(forKey: "guzzfit.sleep.active_bed_ms")
            if let hrs = rec.durationHours {
                recentSleepNightsHours.append(hrs)
            }
            markUsageToday(now: now)
            recomputeDerivedState(now: now)
            refreshPrescription(now: now)
        } else {
            let rec = SleepSessionRecord(
                id: "manual-\(nowMs)",
                logicalDate: LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour),
                bedMs: nowMs,
                wakeMs: nil,
                source: "manual_timer",
                isNap: false
            )
            try? databaseManager.userDatabase?.recordSleepSession(rec)
            sleepSessions.append(rec)
            activeSleepBedMs = nowMs
            UserDefaults.standard.set(nowMs, forKey: "guzzfit.sleep.active_bed_ms")
        }
    }

    public func saveCalibratedContainer(_ spec: UserContainerSpec) {
        let rec = UserContainerRecord(
            id: spec.id,
            name: spec.name,
            volumeMl: spec.volumeMl,
            innerDimsCm: nil,
            calibrated: true
        )
        try? databaseManager.userDatabase?.saveUserContainer(rec)
        if let idx = userContainers.firstIndex(where: { $0.id == spec.id }) {
            userContainers[idx] = spec
            userContainers[idx].calibrated = true
        } else {
            var copy = spec
            copy.calibrated = true
            userContainers.append(copy)
        }
    }

    public func recordPainCheckIn(
        pain: Int,
        context: PainContext,
        zone: LumbarZone,
        redFlags: RedFlagChecklist,
        now: Date = Date()
    ) {
        let day = LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour)
        snapshot.latestPainScore = min(10, max(0, pain))
        snapshot.painContext = context
        snapshot.lumbarZone = zone
        snapshot.latestRedFlags = redFlags
        lastSpineCheckInLogicalDate = day
        markUsageToday(now: now)
        bodyMapDataVersion &+= 1
        refreshPrescription(now: now)
    }

    public func recordDelayed24hCheckIn(
        pain24h: Int,
        redFlags: RedFlagChecklist = RedFlagChecklist(),
        now: Date = Date()
    ) {
        snapshot.delayed24hPainScore = min(10, max(0, pain24h))
        if redFlags.hasAnyRedFlag {
            snapshot.latestRedFlags = redFlags
        }
        bodyMapDataVersion &+= 1
        refreshPrescription(now: now)
    }

    public func recordWakeConfirmation(
        sleepHours: Double,
        wokeWithLumbarPain: Bool,
        lastCaffeineHour: Int?,
        now: Date = Date()
    ) {
        recentSleepNightsHours.append(sleepHours)
        snapshot.wokeWithLumbarPain = wokeWithLumbarPain
        snapshot.sleepDebtHours = SleepEngine.ewmaSleepDebtHours(
            nightsHours: recentSleepNightsHours,
            targetHours: 8.0
        )
        self.lastCaffeineHour = lastCaffeineHour
        if wokeWithLumbarPain {
            bodyMapDataVersion &+= 1
        }
        refreshPrescription(now: now)
    }

    public func addHydrationMl(_ deltaMl: Double, now: Date = Date()) {
        let day = LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour)
        logicalDate = day
        let updated = max(0.0, (waterByLogicalDate[day] ?? waterIntakeMlToday) + deltaMl)
        waterIntakeMlToday = updated
        waterByLogicalDate[day] = updated
        markUsageToday(now: now)
        persistState()
    }

    public func logFastedWeightKg(_ kg: Double, now: Date = Date()) {
        guard kg >= 30.0, kg <= 250.0 else { return }
        let day = LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour)
        logicalDate = day
        latestFastedWeightKg = kg
        fastedWeightsByLogicalDate[day] = kg
        snapshot.massKg = kg
        markUsageToday(now: now)
        refreshPrescription(now: now)
    }

    public func notifyMealLogged(now: Date = Date()) {
        let day = LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour)
        logicalDate = day
        if let userDB = databaseManager.userDatabase,
           let meals = try? userDB.fetchMealLogs(logicalDate: day) {
            todayMeals = meals
            dailyIntakeKcalByLogicalDate[day] = meals.reduce(0.0) { $0 + $1.totalKcal }
        }
        markUsageToday(now: now)
        persistState()
    }

    public func notifyWorkoutCommitted(now: Date = Date()) {
        markUsageToday(now: now)
        reloadLogsFromDatabase(now: now)
        refreshPrescription(now: now)
    }

    public func updateBiomarkerAreas(_ areas: Set<BiomarkerArea>, fatigueWeeks: Int? = nil, now: Date = Date()) {
        snapshot.completedBiomarkerAreas = areas
        if let fatigueWeeks {
            snapshot.fatigueWeeks = max(0, fatigueWeeks)
        }
        refreshPrescription(now: now)
    }

    public func recordFingerTapResult(_ result: FingerTapResult, now: Date = Date()) {
        latestFingerTapRatio = result.cnsReadinessRatio
        snapshot.cnsReadinessRatio = result.cnsReadinessRatio
        if baselineFingerTaps <= 0 && result.totalTaps > 0 {
            baselineFingerTaps = result.totalTaps
        }
        refreshPrescription(now: now)
    }

    public func updateHydrationWeather(reading: WeatherHydrationReading, now: Date = Date()) {
        snapshot.tempC = reading.tempC
        snapshot.humidityPct = reading.humidityPct
        snapshot.weatherCacheAgeHours = reading.cacheAgeHours
        refreshPrescription(now: now)
    }

    public func updateStepsBackfill(_ summaries: [DailyStepDeduplicationSummary]) {
        recentStepsSummaries = summaries
    }

    public func fetchLastNDaysNutritionAndWeights(
        days: Int = 28,
        now: Date = Date()
    ) -> (dates: [String], intakes: [Double?], weights: [Double?]) {
        let count = max(1, days)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = LogicalClock.buenosAiresTimeZone

        var dates: [String] = []
        var intakes: [Double?] = []
        var weights: [Double?] = []

        for offset in (0..<count).reversed() {
            let targetDate = calendar.date(byAdding: .day, value: -offset, to: now) ?? now
            let dayStr = LogicalClock.logicalDay(for: targetDate, cutoffHour: logicalCutoffHour)
            dates.append(dayStr)

            if let dbMeals = try? databaseManager.userDatabase?.fetchMealLogs(logicalDate: dayStr),
               !dbMeals.isEmpty {
                let sum = dbMeals.reduce(0.0) { $0 + $1.totalKcal }
                intakes.append(sum > 0 ? sum : nil)
            } else if let cached = dailyIntakeKcalByLogicalDate[dayStr], cached > 0 {
                intakes.append(cached)
            } else {
                intakes.append(nil)
            }

            weights.append(fastedWeightsByLogicalDate[dayStr])
        }
        return (dates, intakes, weights)
    }

    public var isHoldOutActive: Bool {
        if let day = snapshot.creatineSaturationDay, (1...14).contains(day) {
            return true
        }
        if let start = returnHoldOutStartDate {
            let days = Calendar.current.dateComponents([.day], from: start, to: Date()).day ?? 99
            if (0...14).contains(days) {
                return true
            }
        }
        return false
    }

    public var totalCaloriesToday: Double {
        todayMeals.reduce(0.0) { $0 + $1.totalKcal }
    }

    public var totalProteinTodayG: Double {
        todayMeals.reduce(0.0) { $0 + $1.totalProteinG }
    }

    public var hasCheckedInSpineToday: Bool {
        lastSpineCheckInLogicalDate == logicalDate
    }

    public var storyCompletionTuple: (spine: Bool, session: Bool, nutrition: Bool, sleep: Bool) {
        let spineDone = hasCheckedInSpineToday || snapshot.latestPainScore >= 0
        let sessionDone = !todayWorkouts.isEmpty
        let nutritionDone = !todayMeals.isEmpty || waterIntakeMlToday > 0
        let sleepDone = !recentSleepNightsHours.isEmpty
        return (spineDone, sessionDone, nutritionDone, sleepDone)
    }
}

/// Active strength workout state with monotonic `restTimerEndsAtEpochMs` so opening `FormulaModal`
/// or switching tabs never resets timers, plus 1-tap `Simétrico I=D` unilateral logging.
@MainActor
@Observable
public final class ActiveWorkoutStore {
    public private(set) var isActive: Bool = false
    public private(set) var sessionId: String?
    public var activeWeekday: WeekdayKey = WeekdayKey.today()
    public var currentExerciseId: ExerciseID?
    public var isSymmetricLR: Bool = true
    public private(set) var nextRecommendedSide: BodySide = .left
    public private(set) var loggedSetsCount: Int = 0
    public private(set) var restTimerEndsAtEpochMs: Int64?
    public private(set) var restTimerLabel: String?
    public var isPresentingSessionSheet: Bool = false

    public var logicalCutoffHour: Int

    private let databaseManager: DatabaseManager

    public init(databaseManager: DatabaseManager, logicalCutoffHour: Int = 4) {
        self.databaseManager = databaseManager
        self.logicalCutoffHour = logicalCutoffHour
    }

    public func startSession(exerciseId: ExerciseID? = nil, weekday: WeekdayKey = WeekdayKey.today()) {
        if !isActive {
            sessionId = UUID().uuidString
            activeWeekday = weekday
            loggedSetsCount = 0
            isActive = true
        }
        if let exerciseId {
            currentExerciseId = exerciseId
        }
        isPresentingSessionSheet = true
    }

    public func startRestTimer(seconds: Int, label: String = "Descanso") {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
        restTimerEndsAtEpochMs = nowMs + Int64(max(5, seconds) * 1000)
        restTimerLabel = label
    }

    public func clearRestTimer() {
        restTimerEndsAtEpochMs = nil
        restTimerLabel = nil
    }

    public func logSet(
        exerciseId: ExerciseID,
        exerciseName: String,
        weightKg: Double,
        reps: Int,
        rir: Int,
        side: BodySide = .bilateral,
        isWorkingSet: Bool = true,
        rpe: Double? = nil,
        lumbarPainScore: Int? = nil,
        notes: String? = nil,
        restSeconds: Int = 90,
        dailyStore: DailyStore,
        now: Date = Date()
    ) {
        let activeSessionId = sessionId ?? UUID().uuidString
        sessionId = activeSessionId
        isActive = true

        let resolvedSide: BodySide = isSymmetricLR ? side : nextRecommendedSide
        let log = WorkoutSetLog(
            sessionId: activeSessionId,
            logicalDate: LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour),
            exerciseId: exerciseId,
            exerciseName: exerciseName,
            side: resolvedSide,
            weightKg: weightKg,
            reps: reps,
            rir: rir,
            isWorkingSet: isWorkingSet,
            rpe: rpe,
            lumbarPainScore: lumbarPainScore,
            notes: notes
        )
        try? databaseManager.userDatabase?.logWorkoutSet(log)
        loggedSetsCount += 1

        if resolvedSide == .left {
            nextRecommendedSide = .right
        } else if resolvedSide == .right {
            nextRecommendedSide = .left
        }

        startRestTimer(seconds: restSeconds, label: exerciseName)
        dailyStore.notifyWorkoutCommitted(now: now)
    }

    public func logSymmetricUnilateralPair(
        exerciseId: ExerciseID,
        exerciseName: String,
        weightKg: Double,
        reps: Int,
        rir: Int,
        isWorkingSet: Bool = true,
        rpe: Double? = nil,
        lumbarPainScore: Int? = nil,
        notes: String? = nil,
        restSeconds: Int = 90,
        dailyStore: DailyStore,
        now: Date = Date()
    ) {
        let activeSessionId = sessionId ?? UUID().uuidString
        sessionId = activeSessionId
        isActive = true

        let logicalDay = LogicalClock.logicalDay(for: now, cutoffHour: logicalCutoffHour)
        let leftLog = WorkoutSetLog(
            sessionId: activeSessionId,
            logicalDate: logicalDay,
            exerciseId: exerciseId,
            exerciseName: exerciseName,
            side: .left,
            weightKg: weightKg,
            reps: reps,
            rir: rir,
            isWorkingSet: isWorkingSet,
            rpe: rpe,
            lumbarPainScore: lumbarPainScore,
            notes: notes
        )
        let rightLog = WorkoutSetLog(
            sessionId: activeSessionId,
            logicalDate: logicalDay,
            exerciseId: exerciseId,
            exerciseName: exerciseName,
            side: .right,
            weightKg: weightKg,
            reps: reps,
            rir: rir,
            isWorkingSet: isWorkingSet,
            rpe: rpe,
            lumbarPainScore: lumbarPainScore,
            notes: notes
        )
        try? databaseManager.userDatabase?.logWorkoutSet(leftLog)
        try? databaseManager.userDatabase?.logWorkoutSet(rightLog)
        loggedSetsCount += 1

        startRestTimer(seconds: restSeconds, label: exerciseName)
        dailyStore.notifyWorkoutCommitted(now: now)
    }

    public func finishSession(dailyStore: DailyStore? = nil) {
        if let dailyStore, let sid = sessionId {
            dailyStore.recordDailyStrengthSession(sessionId: sid, weekday: activeWeekday)
        }
        isActive = false
        sessionId = nil
        currentExerciseId = nil
        restTimerEndsAtEpochMs = nil
        restTimerLabel = nil
        isPresentingSessionSheet = false
    }
}

/// Strictly isolated 1 Hz outdoor running telemetry store (`FM-PERF-02`).
/// Never writes to `DailyStore` on 1 Hz ticks; GPS batches persist directly through `LocationRunService` -> `DatabaseManager`.
@MainActor
@Observable
public final class ActiveRunStore {
    public var activityKind: CardioActivityKind = .running
    public var isRunning: Bool = false
    public var isPausedByMotion: Bool = false
    public var isManuallyPaused: Bool = false
    public var isTouchLocked: Bool = false
    public var isPresentingRunSheet: Bool = false
    public var sessionId: String?
    public var startedAtDate: Date?
    public var distanceKm: Double = 0.0
    public var movingSeconds: Double = 0.0
    public var elapsedSeconds: Double = 0.0
    public var currentPaceSecPerKm: Double?
    public var currentSpeedKmh: Double = 0.0
    public var maxSpeedKmh: Double = 0.0
    public var currentCadenceSpm: Double?
    public var elevationGainM: Double = 0.0
    public var elevationLossM: Double = 0.0
    public var isLowPowerMode: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled
    public var surface: String = "Asfalto"
    public var heelLiftWorn: Bool = false
    public var acceptedPointsCount: Int = 0
    public var lastHorizontalAccuracyM: Double?
    public var gpsSignalQuality: GPSSignalQuality = .searching
    public var routeSegments: [[RunGPSPoint]] = []

    public init() {}

    public func applyTelemetry(_ snapshot: RunTelemetrySnapshot) {
        activityKind = snapshot.activityKind
        sessionId = snapshot.sessionId
        isRunning = snapshot.isRunning
        isPausedByMotion = snapshot.isPaused
        isManuallyPaused = snapshot.isManuallyPaused
        isLowPowerMode = snapshot.isLowPowerModeEnabled
        distanceKm = snapshot.distanceMeters / 1000.0
        movingSeconds = snapshot.movingSeconds
        elapsedSeconds = snapshot.elapsedSeconds
        currentPaceSecPerKm = snapshot.currentPaceSecPerKm
        currentSpeedKmh = snapshot.currentSpeedMps * 3.6
        maxSpeedKmh = snapshot.maxSpeedKmh
        elevationGainM = snapshot.elevationGainMeters
        elevationLossM = snapshot.elevationLossMeters
        acceptedPointsCount = snapshot.acceptedPointsCount
        lastHorizontalAccuracyM = snapshot.lastHorizontalAccuracyM
        gpsSignalQuality = snapshot.gpsSignalQuality
        routeSegments = snapshot.routeSegments
    }

    public func recoverIfNeeded(from recovered: ActiveRunSession) {
        sessionId = recovered.sessionId
        startedAtDate = Date(timeIntervalSince1970: Double(recovered.startedAtMs) / 1000.0)
        isRunning = recovered.isActive
        let segs = CardioEngine.filterSegments([recovered.points], activity: activityKind)
        routeSegments = segs
        let flat = segs.flatMap { $0 }
        acceptedPointsCount = flat.count
        var dist = 0.0
        for seg in segs where seg.count >= 2 {
            for idx in 1..<seg.count {
                dist += SpeedEngine.haversineMeters(seg[idx - 1], seg[idx])
            }
        }
        distanceKm = dist / 1000.0
    }

    public func resetFinishedRun() {
        isRunning = false
        isPausedByMotion = false
        isManuallyPaused = false
        isTouchLocked = false
        isPresentingRunSheet = false
        sessionId = nil
        startedAtDate = nil
        distanceKm = 0.0
        movingSeconds = 0.0
        elapsedSeconds = 0.0
        currentPaceSecPerKm = nil
        currentSpeedKmh = 0.0
        maxSpeedKmh = 0.0
        currentCadenceSpm = nil
        elevationGainM = 0.0
        elevationLossM = 0.0
        acceptedPointsCount = 0
        lastHorizontalAccuracyM = nil
        gpsSignalQuality = .searching
        routeSegments = []
    }
}

/// Non-secret user preferences and active equipment/theme flags.
/// Gemini BYOK API keys never reside here — they live strictly in `KeychainService`.
@MainActor
@Observable
public final class SettingsStore {
    private enum Keys {
        static let hasCompletedOnboarding = "axis.settings.onboarding_done"
        static let isOutdoorHighContrast = "axis.settings.outdoor_contrast"
        static let logicalCutoffHour = "axis.settings.logical_cutoff_hour"
        static let equipmentProfileId = "axis.settings.equipment_id"
        static let customEquipmentProfiles = "axis.settings.custom_equipment_profiles_json"
        static let byokGeminiEnabled = "axis.settings.byok_gemini_enabled"
        static let geminiModelId = "axis.settings.gemini_model_id"
        static let lastSideStoreRefreshEpoch = "axis.settings.sidestore_refresh_epoch"
        static let creatineStartEpoch = "axis.settings.creatine_start_epoch"
        static let appLanguage = "axis.settings.app_language"
        static let bodyMeasurements = "axis.settings.body_measurements_json"
    }

    public struct BodyMeasurementsProfile: Codable, Sendable, Equatable {
        public var isCustom: Bool
        public var heightCm: Double
        public var weightKg: Double
        public var chestCm: Double
        public var shouldersCm: Double
        public var waistCm: Double
        public var hipsCm: Double
        public var armCm: Double
        public var thighCm: Double
        public var calfCm: Double

        public init(
            isCustom: Bool,
            heightCm: Double,
            weightKg: Double,
            chestCm: Double,
            shouldersCm: Double = 112.0,
            waistCm: Double,
            hipsCm: Double = 94.0,
            armCm: Double,
            thighCm: Double,
            calfCm: Double
        ) {
            self.isCustom = isCustom
            self.heightCm = heightCm
            self.weightKg = weightKg
            self.chestCm = chestCm
            self.shouldersCm = shouldersCm
            self.waistCm = waistCm
            self.hipsCm = hipsCm
            self.armCm = armCm
            self.thighCm = thighCm
            self.calfCm = calfCm
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            self.isCustom = try c.decodeIfPresent(Bool.self, forKey: .isCustom) ?? false
            self.heightCm = try c.decodeIfPresent(Double.self, forKey: .heightCm) ?? 175.0
            self.weightKg = try c.decodeIfPresent(Double.self, forKey: .weightKg) ?? 72.0
            self.chestCm = try c.decodeIfPresent(Double.self, forKey: .chestCm) ?? 96.0
            self.shouldersCm = try c.decodeIfPresent(Double.self, forKey: .shouldersCm) ?? 112.0
            self.waistCm = try c.decodeIfPresent(Double.self, forKey: .waistCm) ?? 78.0
            self.hipsCm = try c.decodeIfPresent(Double.self, forKey: .hipsCm) ?? 94.0
            self.armCm = try c.decodeIfPresent(Double.self, forKey: .armCm) ?? 33.0
            self.thighCm = try c.decodeIfPresent(Double.self, forKey: .thighCm) ?? 54.0
            self.calfCm = try c.decodeIfPresent(Double.self, forKey: .calfCm) ?? 36.0
        }

        public static let genericMaleDefault = BodyMeasurementsProfile(
            isCustom: false,
            heightCm: 175.0,
            weightKg: 72.0,
            chestCm: 96.0,
            shouldersCm: 112.0,
            waistCm: 78.0,
            hipsCm: 94.0,
            armCm: 33.0,
            thighCm: 54.0,
            calfCm: 36.0
        )
    }

    public var bodyMeasurements: BodyMeasurementsProfile {
        didSet {
            if let data = try? JSONEncoder().encode(bodyMeasurements) {
                UserDefaults.standard.set(data, forKey: Keys.bodyMeasurements)
            }
        }
    }

    public var appLanguage: String {
        didSet { UserDefaults.standard.set(appLanguage, forKey: Keys.appLanguage) }
    }

    public var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding) }
    }
    public var isOutdoorHighContrast: Bool {
        didSet { UserDefaults.standard.set(isOutdoorHighContrast, forKey: Keys.isOutdoorHighContrast) }
    }
    public var logicalCutoffHour: Int {
        didSet { UserDefaults.standard.set(logicalCutoffHour, forKey: Keys.logicalCutoffHour) }
    }
    public var customEquipmentProfiles: [String: EquipmentProfile] {
        didSet { persistEquipmentProfiles() }
    }
    public var selectedEquipmentProfile: EquipmentProfile {
        didSet {
            UserDefaults.standard.set(selectedEquipmentProfile.id, forKey: Keys.equipmentProfileId)
            if customEquipmentProfiles[selectedEquipmentProfile.id] != selectedEquipmentProfile {
                customEquipmentProfiles[selectedEquipmentProfile.id] = selectedEquipmentProfile
            }
        }
    }
    public var byokGeminiEnabled: Bool {
        didSet { UserDefaults.standard.set(byokGeminiEnabled, forKey: Keys.byokGeminiEnabled) }
    }
    public var geminiModelId: String {
        didSet {
            UserDefaults.standard.set(geminiModelId, forKey: Keys.geminiModelId)
            let model = geminiModelId
            Task {
                try? await KeychainService.shared.save(
                    string: model,
                    forAccount: KeychainService.Account.geminiModelID
                )
            }
        }
    }
    public var lastSideStoreRefreshDate: Date {
        didSet { UserDefaults.standard.set(lastSideStoreRefreshDate.timeIntervalSince1970, forKey: Keys.lastSideStoreRefreshEpoch) }
    }
    public var creatineStartDate: Date? {
        didSet {
            if let creatineStartDate {
                UserDefaults.standard.set(creatineStartDate.timeIntervalSince1970, forKey: Keys.creatineStartEpoch)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.creatineStartEpoch)
            }
        }
    }

    public init() {
        let defaults = UserDefaults.standard
        self.hasCompletedOnboarding = defaults.bool(forKey: Keys.hasCompletedOnboarding)
        self.isOutdoorHighContrast = defaults.bool(forKey: Keys.isOutdoorHighContrast)
        let savedCutoff = defaults.object(forKey: Keys.logicalCutoffHour) as? Int
        self.logicalCutoffHour = savedCutoff ?? 4

        var profiles: [String: EquipmentProfile] = [
            EquipmentProfile.casaDefault.id: .casaDefault,
            EquipmentProfile.gymStandard.id: .gymStandard,
            EquipmentProfile.parqueDefault.id: .parqueDefault,
        ]
        if let rawJson = defaults.data(forKey: Keys.customEquipmentProfiles),
           let decoded = try? JSONDecoder().decode([String: EquipmentProfile].self, from: rawJson) {
            for (k, v) in decoded {
                profiles[k] = v
            }
        }
        self.customEquipmentProfiles = profiles

        let savedEquipId = defaults.string(forKey: Keys.equipmentProfileId) ?? "casa"
        self.selectedEquipmentProfile = profiles[savedEquipId] ?? .casaDefault

        self.byokGeminiEnabled = false
        self.geminiModelId = defaults.string(forKey: Keys.geminiModelId) ?? GeminiCoachService.defaultModelID

        let refreshEpoch = defaults.double(forKey: Keys.lastSideStoreRefreshEpoch)
        if refreshEpoch > 0 {
            self.lastSideStoreRefreshDate = Date(timeIntervalSince1970: refreshEpoch)
        } else {
            let now = Date()
            defaults.set(now.timeIntervalSince1970, forKey: Keys.lastSideStoreRefreshEpoch)
            self.lastSideStoreRefreshDate = now
        }

        let creatineEpoch = defaults.double(forKey: Keys.creatineStartEpoch)
        self.creatineStartDate = creatineEpoch > 0 ? Date(timeIntervalSince1970: creatineEpoch) : nil
        self.appLanguage = defaults.string(forKey: Keys.appLanguage) ?? "es-AR"
        if let rawMeasures = defaults.data(forKey: Keys.bodyMeasurements),
           let decodedMeasures = try? JSONDecoder().decode(BodyMeasurementsProfile.self, from: rawMeasures) {
            self.bodyMeasurements = decodedMeasures
        } else {
            self.bodyMeasurements = .genericMaleDefault
        }
    }

    public func profile(forId id: String) -> EquipmentProfile {
        customEquipmentProfiles[id] ?? {
            switch id {
            case "gimnasio": return .gymStandard
            case "parque": return .parqueDefault
            default: return .casaDefault
            }
        }()
    }

    public func saveEquipmentProfile(_ profile: EquipmentProfile) {
        customEquipmentProfiles[profile.id] = profile
        if selectedEquipmentProfile.id == profile.id {
            selectedEquipmentProfile = profile
        }
    }

    private func persistEquipmentProfiles() {
        if let data = try? JSONEncoder().encode(customEquipmentProfiles) {
            UserDefaults.standard.set(data, forKey: Keys.customEquipmentProfiles)
        }
    }
}

/// Root dependency container uniting `DatabaseManager`, hardware/network services,
/// `DeepLinkRouter`, and the 4 domain-split `@MainActor @Observable` stores.
@MainActor
@Observable
public final class AppContainer {
    public let databaseManager: DatabaseManager
    public private(set) var databaseRecovery: DatabaseRecoveryContext?

    public let dailyStore: DailyStore
    public let activeWorkoutStore: ActiveWorkoutStore
    public let activeRunStore: ActiveRunStore
    public let settingsStore: SettingsStore
    public let deepLinkRouter: DeepLinkRouter

    public let keychainService: KeychainService
    public let cryptoBackupService: CryptoBackupService
    public let biometricAuthService: BiometricAuthService
    public let audioCoachService: AudioCoachService
    public let notificationService: NotificationService
    public let locationRunService: LocationRunService
    public let motionPedometerService: MotionPedometerService
    public let videoAnalysisService: VideoAnalysisService
    public let ocrService: OCRService
    public let openFoodFactsService: OpenFoodFactsService
    public let weatherHydrationService: WeatherHydrationService
    public let pdfReportService: PDFReportService
    public let geminiCoachService: GeminiCoachService

    private var lastLowCadenceCueAt: Date?
    private let notificationDelegate: AxisNotificationDelegate

    public init() {
        let dbManager = DatabaseManager()
        self.databaseManager = dbManager
        if case let .recoveryRequired(ctx) = dbManager.bootState {
            self.databaseRecovery = ctx
        } else {
            self.databaseRecovery = nil
        }

        let settings = SettingsStore()
        let router = DeepLinkRouter()
        self.settingsStore = settings
        self.deepLinkRouter = router
        self.dailyStore = DailyStore(
            databaseManager: dbManager,
            logicalCutoffHour: settings.logicalCutoffHour
        )
        self.activeWorkoutStore = ActiveWorkoutStore(
            databaseManager: dbManager,
            logicalCutoffHour: settings.logicalCutoffHour
        )
        self.activeRunStore = ActiveRunStore()

        self.keychainService = .shared
        self.cryptoBackupService = CryptoBackupService(databaseManager: dbManager)
        self.biometricAuthService = BiometricAuthService()
        self.audioCoachService = AudioCoachService()
        self.notificationService = .shared
        self.locationRunService = LocationRunService(databaseManager: dbManager)
        self.motionPedometerService = MotionPedometerService()
        self.videoAnalysisService = VideoAnalysisService()
        self.ocrService = OCRService()
        self.openFoodFactsService = OpenFoodFactsService()
        self.weatherHydrationService = WeatherHydrationService()
        self.pdfReportService = PDFReportService()
        self.geminiCoachService = GeminiCoachService()

        let delegate = AxisNotificationDelegate { url in
            router.handle(url)
        }
        self.notificationDelegate = delegate
        NotificationService.registerDelegate(delegate)

        wireRunTelemetryCallbacks()
        dailyStore.snapshot.equipmentProfile = settings.selectedEquipmentProfile
        syncCreatineSaturationDay()
        dailyStore.refreshPrescription()
    }

    public func syncCreatineSaturationDay(now: Date = Date()) {
        if let start = settingsStore.creatineStartDate {
            let days = (Calendar.current.dateComponents([.day], from: start, to: now).day ?? 0) + 1
            dailyStore.snapshot.creatineSaturationDay = (1...28).contains(days) ? days : nil
        } else {
            dailyStore.snapshot.creatineSaturationDay = nil
        }
    }

    public func syncLogicalCutoffHour(_ cutoff: Int, now: Date = Date()) {
        let clamped = min(8, max(0, cutoff))
        settingsStore.logicalCutoffHour = clamped
        dailyStore.logicalCutoffHour = clamped
        activeWorkoutStore.logicalCutoffHour = clamped
        dailyStore.reloadLogsFromDatabase(now: now)
        dailyStore.refreshPrescription(now: now)
    }

    private func wireRunTelemetryCallbacks() {
        locationRunService.onTelemetryUpdate = { [weak self] telemetry in
            guard let self else { return }
            self.activeRunStore.applyTelemetry(telemetry)
            self.motionPedometerService.recordHorizontalDistanceProgress(
                totalDistanceMeters: telemetry.distanceMeters
            )
            if telemetry.isPaused && !telemetry.isManuallyPaused && telemetry.currentSpeedMps > 0.9 {
                self.locationRunService.setMotionAutoPaused(false)
            }
        }

        motionPedometerService.onCadenceSample = { [weak self] spm in
            Task { @MainActor [weak self] in
                guard let self, self.activeRunStore.isRunning else { return }
                self.activeRunStore.currentCadenceSpm = spm
                if self.activeRunStore.activityKind == .running,
                   spm > 0,
                   spm < MotionPedometerService.lowCadenceThresholdSpm,
                   !self.activeRunStore.isPausedByMotion {
                    let now = Date()
                    if let last = self.lastLowCadenceCueAt, now.timeIntervalSince(last) < 60.0 {
                        return
                    }
                    self.lastLowCadenceCueAt = now
                    self.audioCoachService.speakLowCadenceWarningIfNeeded(cadenceSpm: spm)
                }
            }
        }

        motionPedometerService.onElevationChanged = { [weak self] relAltM in
            Task { @MainActor [weak self] in
                self?.locationRunService.updateExternalBarometricAltitude(relAltM)
            }
        }

        motionPedometerService.onStationaryStateChanged = { [weak self] paused in
            Task { @MainActor [weak self] in
                self?.locationRunService.setMotionAutoPaused(paused)
            }
        }
    }

    @discardableResult
    public func handleOpenURL(_ url: URL) -> Bool {
        deepLinkRouter.handle(url)
    }

    public func handleDidBecomeActive() async {
        let now = Date()
        let cutoff = settingsStore.logicalCutoffHour
        dailyStore.logicalCutoffHour = cutoff
        activeWorkoutStore.logicalCutoffHour = cutoff
        dailyStore.snapshot.equipmentProfile = settingsStore.selectedEquipmentProfile
        syncCreatineSaturationDay(now: now)
        dailyStore.refreshPrescription(now: now)

        await notificationService.scheduleSideStoreReminders(
            anchoredTo: settingsStore.lastSideStoreRefreshDate,
            now: now
        )

        if let recovered = try? databaseManager.userDatabase?.recoverActiveRunSession(),
           recovered.isActive {
            activeRunStore.recoverIfNeeded(from: recovered)
            locationRunService.restoreRecoveredSession(recovered)
        }

        let steps = await motionPedometerService.backfillLast7Days(now: now, cutoffHour: cutoff)
        dailyStore.updateStepsBackfill(steps)
    }

    public func handleDidEnterBackground() {
        locationRunService.flushPendingBatch()
        dailyStore.flushPersistenceNow()
        biometricAuthService.lock()
    }

    public func markSideStoreRefreshedToday() async {
        let now = Date()
        settingsStore.lastSideStoreRefreshDate = now
        await notificationService.scheduleSideStoreReminders(anchoredTo: now, now: now)
    }

    public func retryDatabaseBoot() {
        let state = databaseManager.reboot()
        switch state {
        case .ready:
            databaseRecovery = nil
            dailyStore.reloadLogsFromDatabase()
            dailyStore.refreshPrescription()
        case let .recoveryRequired(ctx):
            databaseRecovery = ctx
        }
    }

    public func rollbackDatabaseFromBackup() {
        let state = databaseManager.attemptRollbackFromPreMigrationBackup()
        switch state {
        case .ready:
            databaseRecovery = nil
            dailyStore.reloadLogsFromDatabase()
            dailyStore.refreshPrescription()
        case let .recoveryRequired(ctx):
            databaseRecovery = ctx
        }
    }

    public func resetUserDatabaseFromScratch() {
        let state = databaseManager.resetUserDatabaseAfterUserConfirmation()
        switch state {
        case .ready:
            databaseRecovery = nil
            dailyStore.reloadLogsFromDatabase()
            dailyStore.refreshPrescription()
        case let .recoveryRequired(ctx):
            databaseRecovery = ctx
        }
    }
}
