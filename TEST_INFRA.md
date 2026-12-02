# AXIS Fitness — E2E Testing Infrastructure (`TEST_INFRA.md`)

> **Zero PII/PHI Guarantee:** This document and all files under `tests/e2e/` contain **zero personally identifiable or protected health information (PII/PHI)**. All clinical, biometric, and schedule fixtures use strictly anonymous parametric profiles (e.g., `17yo, 70.0 kg, 171 cm, L1–S1 lumbar profile, Casa equipment`). Any PII-detection or scrubbing test uses dynamically generated synthetic strings only.

---

## 1. E2E Testing Philosophy & 4-Tier Methodology

The AXIS Fitness E2E suite (`tests/e2e/`) is **requirement-driven and opaque-box**, verifying every feature in `PROJECT.md § Feature Inventory` against documented interface contracts, mathematical specifications, CLI exit codes/stdout, SQLite schemas, DOM/SVG behavior, and `AxisCore` public Swift APIs—without reading or coupling to private implementation internals.

| Tier | Methodology | Purpose | Minimum Required | Implemented |
|---|---|---|---|---|
| **Tier 1** | **Category-Partition (Equivalence Classes)** | Primary happy-path behavior across valid input partitions for all 28 features | `>= 5` / feature (`>= 140`) | **140** (`5` × 28) |
| **Tier 2** | **Boundary Value Analysis (BVA) & Negative/Error Paths** | Exact boundary thresholds, invalid/corrupt inputs, clamping, cold-start edges, error recovery | `>= 5` / feature (`>= 140`) | **140** (`5` × 28) |
| **Tier 3** | **Pairwise & Cross-Feature Integration** | Interactions across modules (`SpineEngine ↔ PlateLoader`, `Energy ↔ Hydration ↔ Sleep`, `ETL ↔ FoodsDatabase ↔ NutritionValidator`, `CoachNLP ↔ PIIScrubber ↔ PrescriptionEngine`, `SideStore ↔ CI ↔ source.json`, `Preview ↔ BodyMap`) | `>= 28` | **32** |
| **Tier 4** | **Real-World Workload Scenarios** | Multi-step, multi-day, end-to-end user journeys and disaster-recovery drills | `>= 14` | **16** |
| **Total** | **All Tiers (`1–4`)** | Complete E2E verification gate | **`>= 322`** | **`328`** |

### Authoritative Expected-Output Oracles
Every assertion in `tests/e2e/` is derived from one of these authoritative sources:
1. **`PROJECT.md`** — Architecture, 28-feature inventory, Interface Contracts (`AxisCore ↔ GuzzFit`, `etl/build_foods_db.py ↔ FoodsDatabase`, `GuzzFit ↔ SideStore/CI`).
2. **Domain Specifications (`survey_features_science.md`, `survey_etl_infra.md`, `implementation_plan.md`, `premortem_report.md`)** — Exact clinical thresholds, physiological equations (Schofield/Henry, Mifflin-St Jeor, Katch-McArdle, Minetti 2002, Kouri FFMI, Casey Butt, Epley/Brzycki, Sayers 1999, Samozino 2008, EWMA ACWR, Vermeulen 1999, Rothfusz Heat Index), and 29 `FM-*` mitigations.
3. **Reference Oracles in Environment** — Python `sqlite3` (3.40.1 w/ FTS5), `plistlib`, `hashlib`, `git`, `swift test`, `swiftc -parse`, and Node `v22` DOM/SVG execution.

---

## 2. Unified Runner Architecture (`tests/e2e/run_e2e.py`)

```bash
# Structural & inventory verification (safe before M2–M5 implementation lands)
python3 tests/e2e/run_e2e.py --mode structure --tier all

# Full E2E execution against built artifacts (Python CLI/ETL/App + Node Preview + Swift AxisCore)
python3 tests/e2e/run_e2e.py --mode full --tier all

# Run a single tier with machine-readable JSON summary
python3 tests/e2e/run_e2e.py --mode full --tier 1 --json
```

### Runner CLI Contract
- `--tier {1,2,3,4,all}` (default: `all`): Filters execution/reporting to the requested tier(s).
- `--mode {structure,full}` (default: `full`):
  - **`structure` mode:** Validates `tests/e2e/manifest.json` completeness (`>= 322` total, `>= 5` T1 & `>= 5` T2 for every feature `F01..F28`, `>= 28` T3, `>= 14` T4), verifies every case ID maps to a real implemented test body with genuine assertions (AST inspection for Python, syntax/method/assert scan for Swift & Node `mjs`), runs `py_compile` + `node --check`, and audits `TEST_INFRA.md` & `tests/e2e/` for zero PII/PHI.
  - **`full` mode:** Runs structure validation first, then executes all three E2E backends for the selected tier(s):
    1. **Python E2E Backend** (`test_t1_infra_etl.py`, `test_t2_infra_etl.py`, `test_t3_integration.py`, `test_t4_workloads.py`)
    2. **Node v22 Preview Backend** (`preview_dom_e2e.mjs` testing `preview/index.html`)
    3. **Swift 6.x E2E Backend** (`swift test --package-path tests/e2e/swift_e2e`, auto-detecting `~/.local/swift/usr/bin` and `~/.local/swift-sysroot` if present)
- **Exit Codes:** `0` if all executed cases and coverage thresholds pass; non-zero (`1` on test/threshold failure, `2` on invalid CLI/environment setup).

---

## 3. Feature-by-Feature Coverage Matrix (28 Features)

| ID | Feature (from `PROJECT.md`) | Milestone | Backend | T1 | T2 | T3/T4 Refs |
|---|---|---|---|---:|---:|---|
| `F01` | Local Git Repo & `.gitignore` | M1 | Python | 5 | 5 | T3-01, T4-01 |
| `F02` | User-Space Swift 6.1 Toolchain & Sysroot | M1 | Python | 5 | 5 | T3-01, T4-01 |
| `F03` | Anti-PII / Anti-PHI Gate (`check_anti_pii.py`) | M1 | Python | 5 | 5 | T3-02, T4-03 |
| `F04` | SideStore Manifest & Entitlements (`FM-ARCH-02`) | M1 | Python | 5 | 5 | T3-03, T4-01 |
| `F05` | XcodeGen + CI Workflows + `source.json` (`FM-ARCH-03`) | M1 | Python | 5 | 5 | T3-03, T4-01 |
| `F06` | ARGENFOODS + USDA + OFF EAN-779 ETL (`FM-PERF-01`, `FM-SCI-6B`) | M2 | Python | 5 | 5 | T3-04, T4-02 |
| `F07` | `FoodsDatabase` RO FTS5 + Query Sanitizer (`FM-PERF-01`) | M2 | Swift + Python | 5 | 5 | T3-04, T3-20, T4-02 |
| `F08` | `UserDatabase` GRDB Resilience & Immutable Snapshots | M2 | Swift | 5 | 5 | T3-19, T3-20, T4-11 |
| `F09` | `BackupEnvelope` & AES-256-GCM (`FM-ARCH-01`) | M2 | Swift | 5 | 5 | T3-19, T4-11 |
| `F10` | `LogicalClock` `UTC-3` & `04:00 AM` Cutoff (`FM-SCI-6A`) | M3 | Swift | 5 | 5 | T3-11, T4-12 |
| `F11` | `SpineEngine` 4-Vector Motor & Phase Gates (`FM-MED-01/02/03`) | M3 | Swift | 5 | 5 | T3-09, T3-10, T4-09, T4-10 |
| `F12` | Guided 4-Min Spinal Warmup & Excel Safe Substitutions | M3 | Swift | 5 | 5 | T3-09, T4-09 |
| `F13` | `PlateLoader` & `StrengthEngine` (`FM-SCI-2A/2B`) | M3 | Swift | 5 | 5 | T3-10, T4-11 |
| `F14` | `HypertrophyEngine` (`FM-SCI-1A/1B`) | M3 | Swift | 5 | 5 | T3-14, T4-09 |
| `F15` | `SpeedEngine` & `JumpPowerEngine` (`FM-SCI-3A`, `FM-SCI-4A/4B`) | M3 | Swift | 5 | 5 | T3-15, T4-12, T4-16 |
| `F16` | `EnergyEngine` & `NutritionValidator` (`FM-SCI-6A/6B`) | M3 | Swift | 5 | 5 | T3-11, T3-12, T3-20, T4-15 |
| `F17` | `FatigueEngine`, `TrainingLoadEngine` & `FingerTap` (`FM-SCI-5A/5B`) | M3 | Swift | 5 | 5 | T3-14, T3-16, T4-09, T4-10 |
| `F18` | `BiomarkerEngine` (`0/6` Explorer) (`FM-SCI-7A`) | M3 | Swift | 5 | 5 | T3-17, T4-13 |
| `F19` | `HydrationEngine` & `SleepEngine` (`FM-SCI-7B/7C`) | M3 | Swift | 5 | 5 | T3-12, T3-13, T4-12 |
| `F20` | `CoachNLPEngine`, `PIIScrubber` & `PrescriptionEngine` | M3 | Swift | 5 | 5 | T3-18, T3-21, T3-22, T4-14 |
| `F21` | Native iOS Security, Storage & Audio Services | M4 | Python | 5 | 5 | T3-05, T3-06, T4-04 |
| `F22` | Native iOS Sensors, Vision, Weather & PDF Services | M4 | Python | 5 | 5 | T3-05, T3-07, T4-04 |
| `F23` | App Shell, Design System, Onboarding & Recovery | M4 | Python | 5 | 5 | T3-06, T3-08, T4-04 |
| `F24` | Home Feed, 4-Ring `StoriesBar` & Interactive BodyMap | M5 | Python | 5 | 5 | T3-07, T3-23, T4-05 |
| `F25` | 1-Tap Train, Outdoor Run & 240fps Lab Views | M5 | Python | 5 | 5 | T3-07, T3-24, T4-05 |
| `F26` | Nutrition, Coach & Profile/Studies/Photos/Backups Views | M5 | Python | 5 | 5 | T3-08, T3-25, T4-05 |
| `F27` | Standalone Interactive HTML/SVG Preview (`preview/index.html`) | M5 | Node v22 | 5 | 5 | T3-23..T3-26, T4-07, T4-08 |
| `F28` | E2E Verification, Local Profile & Clean Local Git Repo | M6 | Python | 5 | 5 | T3-27..T3-32, T4-06 |

---

## 4. Opaque-Box Interface Contracts Tested

### 4.1 CLI & Build/CI Contracts (Python E2E)
- `python3 scripts/check_anti_pii.py`: Exits `0` when all `git ls-files` are clean of PII/PHI tokens and forbidden extensions (`.pdf`, `.xlsx`); exits non-zero when synthetic PII or forbidden files are staged/tested.
- `python3 scripts/validate_sidestore.py`: Validates `GuzzFit/GuzzFit.entitlements` is empty `<dict/>`, `GuzzFit/Info.plist` has all 8 `NS*UsageDescription` keys + `UIBackgroundModes: [location, audio]` + `axis://` URL scheme, `0` `.appex` extensions, and `docs/source.json` `appPermissions.privacy` matches `Info.plist` verbatim.
- `python3 scripts/generate_source_json.py`: Produces valid AltStore/SideStore 2.0 JSON with `sha256`, `size`, `date`, `version`, `buildVersion`, and synced `appPermissions`.
- `python3 etl/build_foods_db.py --from-cache`: Produces `GuzzFit/Resources/axis_foods.db` with `PRAGMA journal_mode = DELETE`, valid `meta`, `foods`, `foods_fts` (`unicode61 remove_diacritics 2`), `NULL` (never `0.0`) for `'...'` entries, `kcal_100g` (never kJ) from duplicate `<ENERC>`, and anti-garbage macro consistency (`|kcal - (4P+4C+9F)|/kcal <= 0.15` or `0.20` w/ high fiber, `P+C+F <= 105`).

### 4.2 Interactive Preview Contract (`preview/index.html`, Node v22 E2E)
- Standalone HTML file with `#000000` OLED canvas + Outdoor High-Contrast toggle.
- Viewport frame toggle (`375×812` and `390×844`), 4-ring `StoriesBar` fitting `375 pt` without horizontal scroll, above-the-fold `Sesión de Hoy` CTA.
- Interactive "Personita Parada" SVG: Front/Back toggle, Region Zoom (`Todo`, `Superior`, `Core`, `Inferior`), `>= 24` anatomical muscle zones, nearest-centroid hit-testing (`>= 44 pt` effective tap radius), and 4 overlay modes (*Fatiga Hoy*, *Volumen MEV/MAV/MRV*, *Simetría L/R*, *Focos Espinales*).
- Interactive navigation across tabs (`Home`, `Entrenar`, `Run / Lab 240 fps`, `Nutrición`, `Coach`, `Perfil`).

### 4.3 `AxisCore` Public Swift 6.1 Contract (`tests/e2e/swift_e2e/`)
All Swift E2E tests import `AxisCore` and `GRDB` as an external consumer package (`tests/e2e/swift_e2e/Package.swift` → `../../../Packages/AxisCore`):
- **Core Contracts (from `PROJECT.md § Interface Contracts`):**
  - `PrescriptionEngine.evaluate(snapshot: DailySnapshot, now: Date) -> DailyPrescription`
  - `SpineEngine.assessCheckIn(pain: Int, context: PainContext, zone: LumbarZone, redFlags: RedFlagChecklist) -> SpineTrafficLight`
  - `SpineEngine.auditExercise(_ id: ExerciseID, phase: TrainingPhase, clearance: SpineClearance, trafficLight: SpineTrafficLight) -> ExerciseAuditResult`
  - `PlateLoader.reachableLoads(mode: LoadMode, profile: EquipmentProfile) -> [Double]`
  - `PlateLoader.canAdvanceBarbellLoad(from: Double, to: Double, e1RM: Double, lumbarCompensating: Bool) -> LoadAdvanceDecision`
  - `FoodsDatabase.search(query: String, limit: Int) throws -> [FoodItem]` & `lookupBarcode(_ ean: String) throws -> FoodItem?`
  - `UserDatabase`: `logMealSnapshot(_:)`, `logWorkoutSet(_:)`, `appendRunGPSBatch(_:)`, `recoverActiveRunSession()`, `exportEncryptedBackup(passphrase:provider:)`, `restoreEncryptedBackup(data:passphrase:provider:)`
  - `AESGCMProvider`: `seal(_ data: Data, key: Data) throws -> Data` & `open(_ combined: Data, key: Data) throws -> Data`
- **Engine Public Methods (derived from `PROJECT.md` & `survey_features_science.md`):**
  - `LogicalClock.logicalDay(for: Date, cutoffHour: Int)` (`America/Argentina/Buenos_Aires`, `cutoffHour = 4`)
  - `SpineEngine.spinalWarmupRoutine()` (`4` drills, `0.0` hypertrophy/fatigue), `SpineEngine.checkPhaseTransition(...)`
  - `StrengthEngine.estimate1RM(weightKg:reps:rir:)`, `StrengthEngine.effectiveBodyweightLoad(bodyweightKg:fraction:addedLoadKg:)`
  - `HypertrophyEngine.normalizedFFMI(weightKg:heightM:bodyFatPct:method:)`, `HypertrophyEngine.caseyButtCeiling(...)`, `HypertrophyEngine.whtr(waistCm:heightCm:)`, `HypertrophyEngine.effectiveHypertrophySets(sets:)`, `HypertrophyEngine.adjustedLowerBodyMRV(baseMRV:weeklyRunningKm:)`
  - `SpeedEngine.validateSprintMeasurement(distanceMeters:source:)`, `SpeedEngine.compute240fpsSprint(distanceMeters:startFrame:endFrame:)`, `SpeedEngine.filterGPSPoints(_:)`, `SpeedEngine.trimExportRoute(_:trimMeters:)`
  - `JumpPowerEngine.compute240fpsJump(takeoffFrame:landingFrame:extendedLandingConfirmed:)`, `JumpPowerEngine.sargentHeight(touchCm:standingReachCm:)`, `JumpPowerEngine.sayersPower(heightCm:massKg:jumpType:)`, `JumpPowerEngine.samozinoMeanPower(massKg:heightM:pushOffHeightM:)`, `JumpPowerEngine.auditJumpTest(_:phase:clearance:)`
  - `EnergyEngine.bmr(massKg:heightCm:ageYears:sex:bodyFatPct:method:)`, `EnergyEngine.minettiNetRunningCost(massKg:segments:)`, `EnergyEngine.deduplicatePedometerSteps(totalDailySteps:runIntervals:)`, `EnergyEngine.strengthEAT(durationMinutes:workingSets:)`, `EnergyEngine.adaptiveTDEE(logs:weighIns:holdOutActive:previousTDEE:)`
  - `NutritionValidator.validateOpenFoodFactsItem(kcal100g:protein100g:carbs100g:fat100g:fiber100g:)`, `NutritionValidator.convertRawCooked(grams:factor:toCooked:)`, `NutritionValidator.micronutrientCoverage(meals:)`
  - `FatigueEngine.localRecoveryRemaining(initialFatigue:hoursElapsed:t90Hours:eccentricPeakHours:isWeeks1To3:readinessMultiplier:)`, `FingerTapTest.evaluate(timestamps:baselineTaps:)`
  - `TrainingLoadEngine.computeUncoupledEWMA(streams:dayIndex:)`
  - `BiomarkerEngine.coverageCount(enteredAreas:)`, `BiomarkerEngine.convertUnit(analyte:value:fromUnit:toUnit:)`, `BiomarkerEngine.vermeulenFreeTestosterone(totalTNmolL:shbgNmolL:albuminGL:)`, `BiomarkerEngine.molarTCRatio(testosteroneNmolL:cortisolNmolL:)`
  - `HydrationEngine.truncateCoordinates(lat:lon:)`, `HydrationEngine.dailyTargetMl(massKg:tempC:humidityPct:isIndoor:creatineDay:weatherCacheAgeHours:)`, `HydrationEngine.sweatRateLPerHour(preKg:postKg:ingestedL:durationHours:)`, `HydrationEngine.sodiumGuidanceMgPerL(durationMinutes:)`
  - `SleepEngine.ewmaSleepDebt(nights:targetHours:)`, `SleepEngine.caffeineRemainingFraction(hoursSinceLastDose:halfLifeHours:)`, `SleepEngine.parseDeepLink(_ url: URL)`
  - `CoachNLPEngine.parse(_ text: String)`, `PIIScrubber.scrub(_ text: String)`

---

## 5. Anonymous Clinical Test Fixtures (Zero PII/PHI)

All Swift and Python tests use strictly anonymous parametric fixtures:
- **Anonymous Adolescent Athlete Profile (`fixture_adolescent_spine`):**
  - `ageYears = 17`, `massKg = 70.0`, `heightCm = 171.0`, `sex = .male`
  - `phase = .phase1`, `plyometricsCleared = false`, `sprintsCleared = false`
  - `lordosisDeg = 65.3`, `pelvicObliquityMm = 8.0`, `labCoverage = 0` (`0/6`)
  - `weeklyPEBlocks`: `Mon 11:00–12:20`, `Fri 08:00–09:20`
  - `homeEquipment`: `barKg = 7.5`, `dumbbellHandleKg = 2.0`, `dumbbellCount = 2`, `plates = [10.0: 4, 5.0: 4]`, `hasRack = false`, `hasBearings = false`
- **Synthetic PII Canary Fixture (dynamically constructed at test runtime, never stored literally in repo):**
  - Dynamically assembled synthetic name, synthetic 8-digit ID, synthetic DICOM UID prefix, synthetic portal query parameter, and synthetic local document path.
