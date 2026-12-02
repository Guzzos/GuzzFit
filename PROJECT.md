# Project: AXIS Fitness (iOS Native — Swift + SwiftUI + GRDB + XcodeGen)

> **Privacy Rule:** ZERO PII/PHI in Git-tracked files. Personal user calibration lives strictly in `local-only/my-calibrated-profile.json` (gitignored) and on-device encrypted storage.
> **Target Platform:** iPhone 13 (iOS 26.1, 60 Hz OLED, 4 GB RAM; scaling to 120 Hz ProMotion) via SideStore (Free Apple ID: 0 Widgets, 0 Live Activities, 0 App Extensions, no HealthKit/CloudKit/APNs).
> **Git Policy:** 100% local repository only. Never push or create remote repositories autonomously.

---

## Architecture

- **Pure Cross-Platform Scientific Core (`Packages/AxisCore`):** Swift 6.1 SPM package depending solely on `Foundation` and `GRDB.swift >= 7.0.0` (`SQLITE_ENABLE_FTS5`), with Apple-only crypto abstracted behind `AESGCMProvider`. Compiles and runs `swift test` natively on Linux (Debian 12 / Ubuntu CI) and ARM64 LLVM on iOS. All daily clinical/scientific rules flow through one deterministic orchestrator: `PrescriptionEngine`.
- **Dual Physical SQLite Databases:**
  - `axis_foods.db` (Read-Only, `PRAGMA journal_mode = DELETE; VACUUM;`): Precompiled at build-time by `etl/build_foods_db.py` from live ARGENFOODS (`2026-03-17`), curated Rioplatense-translated USDA, and sanitized Argentine EAN `779...` Open Food Facts items, with `FTS5 tokenize='unicode61 remove_diacritics 2'` and strict anti-garbage validation.
  - `axis_user.db` (Read-Write, `WAL`, `busy_timeout = 5000`, `NSFileProtectionCompleteUntilFirstUserAuthentication`): Transactional `PRAGMA user_version` migrations with pre-migration `.bak` copy, `PRAGMA integrity_check`, `DatabaseRecoveryView`, immutable snapshots in `meal_logs` & `workout_logs`, and GPS buffer table for locked-screen background runs.
- **Native iOS Application (`GuzzFit/`):** Generated via XcodeGen (`project.yml`, iOS `17.0` deployment target compatible with iPhone 13 iOS `26.1` and Xcode `16.4` on `macos-15`). Isolates all Apple-only frameworks (`SwiftUI`, `CryptoKit`, `Security`, `LocalAuthentication`, `CoreLocation`, `CoreMotion`, `AVFoundation`, `Speech`, `Vision`, `VisionKit`, `UserNotifications`, `UIKit`) inside `GuzzFit/Sources/Services/` & `Features/`.
- **Interactive Local Preview (`preview/index.html`):** Zero-dependency standalone HTML/SVG/JS browser inspector validating the interactive "Personita Parada" anatomical body map (Front/Back, Region Zoom, nearest-centroid `>= 44 pt` hit-testing, 4 overlay modes) and the Instagram OLED / Outdoor High-Contrast screens.
- **CI/CD & SideStore (`scripts/`, `docs/`, `.github/workflows/`):** Automated anti-PII scanner (SHA-256 hashes + structural regexes, zero raw PII even in script), SideStore manifest/entitlements/0-extension validator, `ci-linux.yml` (`ubuntu-latest`), `build-ios-ipa.yml` (`macos-15`), and `docs/source.json` 1-tap feed.

---

## Feature Inventory

Every feature from Step 0 Survey (`survey_env_calibration.md`, `survey_etl_infra.md`, `survey_features_science.md`, and all 29 `FM-*`) is assigned to a milestone below:

| # | Feature | Description | Milestone | Source |
|---|---|---|---|---|
| 1 | Local Git Repo & `.gitignore` | Clean local Git repo ignoring `.agents/`, `local-only/`, `.build/`, `DerivedData/`, `.venv/`, `*.ipa`, `*.pdf`, `*.xlsx` | M1 | ORIGINAL_REQUEST, survey_1 |
| 2 | User-Space Swift 6.1 Toolchain & Sysroot | Non-root Swift 6.1 + `libsqlite3-dev` user-space setup in `~/.local/` so `swift test` and `swiftc -parse` execute locally | M1 | survey_1, survey_2 |
| 3 | Anti-PII / Anti-PHI Gate (`FM-UX-01`, `FM-VERIF-01`) | `scripts/check_anti_pii.py` using SHA-256 normalized token hashes + structural regexes (zero raw PII in script) failing on leaks | M1 | survey_1, premortem |
| 4 | SideStore Manifest & Entitlements (`FM-ARCH-02`) | Empty `<dict/>` `.entitlements`, 0 `.appex`, full 8 `NS*UsageDescription` keys + `UIBackgroundModes: [location, audio]` + `axis://` | M1 | survey_2, premortem |
| 5 | XcodeGen + CI Workflows + `source.json` (`FM-ARCH-03`) | `GuzzFit/project.yml`, `ci-linux.yml`, `build-ios-ipa.yml` (`macos-15` + ad-hoc codesign audit), `validate_sidestore.py`, `generate_source_json.py`, `docs/source.json` | M1 | survey_2, premortem |
| 6 | ARGENFOODS + USDA + OFF EAN-779 ETL (`FM-PERF-01`, `FM-SCI-6B`) | `etl/build_foods_db.py` parsing real ARGENFOODS `2026-03-17` `.xls` (`'...'` -> `NULL`, duplicate `<ENERC>`, `Grasas.xls`), USDA JSON, OFF `779...` cache/live, synonyms, raw<->cooked yields, anti-garbage validator, FTS5 DB | M2 | survey_2, survey_3 |
| 7 | `FoodsDatabase` RO FTS5 + Query Sanitizer (`FM-PERF-01`) | `<5 ms` RO open, `unicode61 remove_diacritics 2`, strips `-`, `%`, `*`, `"`, `:`, operators (`"coca-cola"`, `"70%"`, `"atun"`) | M2 | survey_2, survey_3 |
| 8 | `UserDatabase` GRDB Resilience & Immutable Snapshots (`FM-STRUCT-01`, `FM-STRUCT-02`) | `WAL`, `busy_timeout=5000`, `PRAGMA user_version` migrations + `.bak`, `integrity_check`, GPS run buffer, immutable `meal_logs`/`workout_logs` | M2 | survey_2, survey_3 |
| 9 | `BackupEnvelope` & AES-256-GCM (`FM-ARCH-01`) | `VACUUM INTO` atomic snapshot + `AESGCMProvider` protocol + PBKDF2 + SHA-256 checksum `.axisbackup` round-trip | M2 | survey_2, survey_3 |
| 10 | `LogicalClock` `UTC-3` & `04:00 AM` Cutoff (`FM-SCI-6A`) | `America/Argentina/Buenos_Aires` logical day mapping `00:00–03:59` to previous day | M3 | survey_3 |
| 11 | `SpineEngine` 4-Vector Motor & Phase Gates (`FM-MED-01`, `FM-MED-02`, `FM-MED-03`) | `0-3` vectors (`axial`, `extension_facet`, `psoas_L2_traction`, `flexion_torsion`), Phase 1-4 gates (`plyometricsCleared=false`, `sprintsCleared=false`), `0-1/2-3/≥4` traffic light, 24h delayed check-in, 5 red flags, `~8 mm` obliquity tracking, 4-wk ramp w/ 2x PE | M3 | survey_1, survey_3 |
| 12 | Guided 4-Min Spinal Warmup & Excel Safe Substitutions (`FM-MED-02`) | `Aplastando la pared`, `Levantando el cielo`, `Gato-Vaca`, McGill Big 3 (`0.0` fatigue/hypertrophy); 1-tap safe substitutions for Etapa 1 & PPL rows 1005–1030 | M3 | survey_1, survey_3 |
| 13 | `PlateLoader` & `StrengthEngine` (`FM-SCI-2A`, `FM-SCI-2B`) | Home `{7.5..67.5}`, 2 DB `{2,12,22,32}`, 1 DB `{2..42}`, Loose `{5,10}`, `Casa/Gimnasio/Parque`, `+10 kg` `1.15x` gate, microplates, `e1RM` strictly `1..10 reps & RIR<=3`, BW effective load, unilateral lower-body | M3 | survey_1, survey_3 |
| 14 | `HypertrophyEngine` (`FM-SCI-1A`, `FM-SCI-1B`) | `FFMI_norm` (Kouri `6.3` w/ `±0.9` US Navy band), Casey Butt, `WHtR`, L/R `mm`, decoupled `1.0/0.5/0.0` (`RIR<=4`), running-discounted lower-body MRV | M3 | survey_3 |
| 15 | `SpeedEngine` & `JumpPowerEngine` (`FM-SCI-3A`, `FM-SCI-4A`, `FM-SCI-4B`) | Ban GPS `<100m`/`Vmax`, `240 fps` MySprint & MyJump 2 (`4.17 ms`), Sargent wall test, Sayers CMJ/SJ (`±300 W`), Samozino `h_PO`, EUR, Phase 3-4 DropJump/F-V gates, GPS filter (`<=8m`, `<=6 m/s²`), `200m` trim | M3 | survey_3 |
| 16 | `EnergyEngine` & `NutritionValidator` (`FM-SCI-6A`, `FM-SCI-6B`) | Schofield/Henry `<19` + Mifflin + Katch-McArdle, Minetti NET + `CMAltimeter` clamp `[-0.45,+0.45]`, `CMPedometer` dedup, conservative EAT, non-circular TEF, 21-28d Adaptive TDEE w/ hold-out, 3-state micros `% kcal coverage`, OFF validator | M3 | survey_3 |
| 17 | `FatigueEngine`, `TrainingLoadEngine` & `FingerTap` (`FM-SCI-5A`, `FM-SCI-5B`) | `tau = T_90%/2.303`, DOMS gamma/double-exp `24-48h`, RBE `1.5x` wks 1-3, `±20%` modulation, 3 decoupled EWMA ACWR streams w/ 28d cold-start, Foster sRPE/monotony/strain, 10s Finger-Tap CNS | M3 | survey_3 |
| 18 | `BiomarkerEngine` (`0/6` Explorer) (`FM-SCI-7A`) | Non-diagnostic `0/6` bar, Level 1 & 2 checklists, pre-draw protocol, AR unit conversions + sanity checks, molar `T/C`, Vermeulen Free T, 1-page medical report | M3 | survey_3 |
| 19 | `HydrationEngine` & `SleepEngine` (`FM-SCI-7B`, `FM-SCI-7C`) | `35 ml/kg` + Heat Index + 2-dec coords + 6h cache + indoor fallback + sweat rate + Na `500-700 mg/L` + 14-28d creatine; bounded EWMA sleep debt (`+1.5h` cap, `null!=0`), lumbar wake, mate/caffeine half-life | M3 | survey_3 |
| 20 | `CoachNLPEngine`, `PIIScrubber` & `PrescriptionEngine` (`FM-STRUCT-02`, `FM-UX-01`, `FM-UX-02`) | Rioplatense NLP parser + ~500-token PII scrubber + deterministic clinical overrides + single `PrescriptionEngine` cross-module orchestrator | M3 | survey_3 |
| 21 | Native iOS Security, Storage & Audio Services (`FM-ARCH-01`, `FM-UX-01`, `FM-UX-02`) | `CryptoBackupService` (`CryptoKit` + `UIDocumentPicker` + file protection), `KeychainService`, `BiometricAuthService` (FaceID), `AudioCoachService` (`AVAudioSession .playback/.duckOthers/.mixWithOthers` + `es-AR->es-419->es-ES`), `NotificationService` (Day 5/6, `<=25`) | M4 | survey_2, survey_3 |
| 22 | Native iOS Sensors, Vision, Weather & PDF Services (`FM-ARCH-03`, `FM-SCI-3A`, `FM-SCI-4A`) | `LocationRunService`, `MotionPedometerService` (7d backfill/dedup, `CMAltimeter`, `CMMotionActivityManager`), `VideoAnalysisService` (`240 fps` + EAN barcode), `OCRService` (`VisionKit`), `WeatherHydrationService` (Open-Meteo 2-dec), `PDFReportService` | M4 | survey_2, survey_3 |
| 23 | App Shell, Design System, Onboarding & Recovery (`FM-PERF-02`, `FM-STRUCT-01`, `FM-UX-02`) | `GuzzFit`, `AppContainer`, `DeepLinkRouter` (`axis://sleep/wake`), `DatabaseRecoveryView`, OLED & Outdoor High-Contrast Design System, `MainTabView`, `+` `QuickActionSheet`, `ActiveSessionBar`, 60s `OnboardingFlow` | M4 | survey_2, survey_3 |
| 24 | Home Feed, 4-Ring `StoriesBar` & Interactive BodyMap (`FM-PERF-02`, `FM-UX-02`) | `HomeFeedView` (4-ring `375pt` `StoriesBar`, Week-1 unlock, above-fold `Sesión de Hoy`, `80%` consistency, `Modo Mínimo`), `InteractiveBodyMapView` (Front/Back, Region Zoom, nearest-centroid `>=44pt`, 4 overlay modes) | M5 | survey_3 |
| 25 | 1-Tap Train, Outdoor Run & 240fps Lab Views (`FM-UX-02`, `FM-SCI-3A`, `FM-SCI-4A`) | `TrainHubView`, `SpinalWarmupView`, `StrengthSessionView` (1-tap L/R, immediate SQLite save, dismiss lock, `PlateLoaderSheet`, `FormulaModal`), `RunActiveView` (Outdoor High-Contrast, `<165 spm` cue, `200m` trim), `AthleticsLabView` (`240 fps` scrubbers, Sargent, MySprint, Finger-Tap) | M5 | survey_3 |
| 26 | Nutrition, Coach & Profile/Studies/Photos/Backups Views (`FM-UX-01`, `FM-UX-02`) | `NutritionView` (FTS5, Barcode, OCR, Quick-4, Recipes, `+1 cda aceite`, Repeat Yesterday, Social Meal, TDEE chart), `CoachView` (voice/dictation + editable card + 8s Undo + BYOK Gemini), `ProfileView` (Radar, FaceID Photos w/ ghost silhouette, `StudiesView` `0/6`, `EquipmentView`, `BackupsView`, `SettingsView`) | M5 | survey_3 |
| 27 | Standalone Interactive HTML/SVG Preview (`preview/index.html`) | Browser-inspectable "Personita Parada" SVG (Front/Back, Region Zoom, nearest-centroid `>=44pt`, 4 modes) + Instagram OLED & Outdoor High-Contrast multi-screen mockup inspector | M5 | ORIGINAL_REQUEST, survey_3 |
| 28 | E2E Verification, Tier 5 Adversarial Hardening, Local Profile & Clean Local Git Repo | `TEST_READY.md` Tiers 1-4 E2E pass + Tier 5 Challenger gap audit/fixes + `local-only/my-calibrated-profile.json` (untracked) + clean local Git commit (`0` PII, `0` pushes) | M6 | ORIGINAL_REQUEST, survey_1 |

---

## Milestones

| # | Name | Scope | Dependencies | Status |
|---|---|---|---|---|
| M1 | Foundation, Toolchain, Anti-PII & SideStore CI Infra | Git repo init, `.gitignore`, user-space Swift 6.1 + SQLite sysroot, `Package.swift`, `scripts/` (`check_anti_pii.py`, `validate_sidestore.py`, `generate_source_json.py`), XcodeGen `project.yml`, `Info.plist`, `.entitlements`, `docs/source.json`, `.github/workflows/` | none | DONE |
| M2 | Nutritional ETL (`axis_foods.db`) & GRDB Persistence Layer | `etl/build_foods_db.py` + real ARGENFOODS/USDA/OFF EAN-779 `axis_foods.db` + `etl/tests/test_etl.py`, `AxisCore` `Models/` & `Storage/` (`FoodsDatabase`, `UserDatabase`, `BackupEnvelope` + `AESGCMProvider`) + persistence/backup tests | M1 | DONE |
| M3 | `AxisCore` Scientific, Clinical Spine, 4-Pillar & Coach NLP Engines | All `AxisCore/Engine/` & `Localization/` modules (`LogicalClock`, `SpineEngine`, `PlateLoader`, `StrengthEngine`, `HypertrophyEngine`, `SpeedEngine`, `JumpPowerEngine`, `EnergyEngine`, `NutritionValidator`, `FatigueEngine`, `TrainingLoadEngine`, `BiomarkerEngine`, `HydrationEngine`, `SleepEngine`, `CoachNLPEngine`, `PIIScrubber`, `PrescriptionEngine`) + exhaustive `AxisCoreTests` (`swift test`) | M1, M2 | DONE |
| M4 | `GuzzFit` iOS Services, Sensors, Security & Native UI Shell | All `GuzzFit/Sources/Services/` (CryptoKit, Keychain, FaceID, CoreLocation, CoreMotion, AVFoundation 240fps/Audio, VisionKit OCR, Open-Meteo, Notifications, PDF), `App/` (`DeepLinkRouter`, `DatabaseRecoveryView`), `DesignSystem/` (OLED + Outdoor), `MainTabView`, `ActiveSessionBar`, `OnboardingFlow` + `swiftc -parse` validation | M1, M2, M3 | DONE |
| M5 | `GuzzFit` SwiftUI Feature Screens & Interactive HTML/SVG Preview | All `GuzzFit/Sources/Features/` (`Home`, `BodyMap`, `Train`, `Run`, `AthleticsLab`, `Nutrition`, `Coach`, `Profile`), `swiftc -parse` across entire app, AND standalone interactive `preview/index.html` with automated JS/DOM validation | M3, M4 | DONE |
| M6 | Final Milestone: E2E Tiers 1–4 Pass, Tier 5 Adversarial Hardening & Local Git Commit | Wait for `TEST_READY.md`, pass E2E Tiers 1→2→3→4, run Tier 5 Challenger adversarial coverage hardening, generate gitignored `local-only/my-calibrated-profile.json`, run all gates (`check_anti_pii.py`, `validate_sidestore.py`, `test_etl.py`, `swift test`, `swiftc -parse`), clean local `git commit` | M1, M2, M3, M4, M5 | DONE |
| E2E | E2E Testing Track (Parallel) | Opaque-box requirement-driven E2E suite (`tests/e2e/`) across Tiers 1-4 covering all 28 features (`>= 5` T1, `>= 5` T2, `>= N` T3, `>= max(5, N/2)` T4), publishing `TEST_READY.md` | M1 (for runner interfaces) | DONE |

---

## Interface Contracts

### `AxisCore` ↔ `GuzzFit`
- `PrescriptionEngine.evaluate(snapshot: DailySnapshot, now: Date) -> DailyPrescription`
- `SpineEngine.assessCheckIn(pain: Int, context: PainContext, zone: LumbarZone, redFlags: RedFlagChecklist) -> SpineTrafficLight`
- `SpineEngine.auditExercise(_ id: ExerciseID, phase: TrainingPhase, clearance: SpineClearance, trafficLight: SpineTrafficLight) -> ExerciseAuditResult` (returns `.allowed`, `.blocked(reason)`, or `.substitute(safeId, reason)`)
- `PlateLoader.reachableLoads(mode: LoadMode, profile: EquipmentProfile) -> [Double]` and `canAdvanceBarbellLoad(from: Double, to: Double, e1RM: Double, lumbarCompensating: Bool) -> LoadAdvanceDecision`
- `FoodsDatabase.search(query: String, limit: Int) throws -> [FoodItem]` (always sanitizes `query` before `MATCH`) and `lookupBarcode(_ ean: String) throws -> FoodItem?`
- `UserDatabase` (`GRDB DatabasePool`, `WAL`, `busy_timeout = 5000`): exposes `logMealSnapshot(_:)`, `logWorkoutSet(_:)`, `appendRunGPSBatch(_:)`, `recoverActiveRunSession()`, `exportEncryptedBackup(passphrase:provider:)`, `restoreEncryptedBackup(data:passphrase:provider:)`.
- `AESGCMProvider` protocol in `AxisCore`: `seal(_ data: Data, key: Data) throws -> Data` and `open(_ combined: Data, key: Data) throws -> Data` (implemented with `CryptoKit` in `GuzzFit`, pure/OpenSSL/test-verified AEAD in `AxisCoreTests` on Linux).

### `etl/build_foods_db.py` ↔ `FoodsDatabase` (`axis_foods.db`)
- Output path: `GuzzFit/Resources/axis_foods.db` (`PRAGMA journal_mode=DELETE`, `VACUUM`ed).
- Tables: `meta(key, value)`, `foods(id, external_id, barcode, source, name_es, brand, category, synonyms_es, state, raw_to_cooked_factor, serving_name, serving_grams, kcal_100g, protein_100g, carbs_100g, fat_100g, fiber_100g, sat_fat_100g, sodium_mg, potassium_mg, calcium_mg, iron_mg, zinc_mg, phosphorus_mg, magnesium_mg, vit_c_mg, vit_d_ug, vit_b12_ug, folate_ug, omega3_g, cholesterol_mg, quality_score)`, `foods_fts(name_es, brand, synonyms_es, category)`.

### `GuzzFit` ↔ SideStore / CI (`scripts/`)
- `GuzzFit/Info.plist` privacy descriptions must match `docs/source.json` `apps[0].appPermissions.privacy` verbatim; `GuzzFit/GuzzFit.entitlements` must be `<dict/>` (`appPermissions.entitlements = []`); 0 `.appex` in `.app/PlugIns/`.
- `scripts/check_anti_pii.py` must return exit code `0` on `git ls-files` (and non-zero if any PII/PHI token hash or forbidden file extension appears).

---

## Code Layout

```text
axis-fitness/
├── .gitignore
├── .github/workflows/
│   ├── ci-linux.yml
│   └── build-ios-ipa.yml
├── PROJECT.md
├── docs/
│   └── source.json
├── scripts/
│   ├── check_anti_pii.py
│   ├── validate_sidestore.py
│   └── generate_source_json.py
├── etl/
│   ├── build_foods_db.py
│   ├── synonyms_ar.json
│   ├── usda_curated_es.json
│   ├── cache/
│   └── tests/
│       └── test_etl.py
├── Packages/
│   └── AxisCore/
│       ├── Package.swift
│       ├── Sources/AxisCore/
│       │   ├── Models/
│       │   ├── Engine/
│       │   ├── Storage/
│       │   └── Localization/
│       └── Tests/AxisCoreTests/
├── GuzzFit/
│   ├── project.yml
│   ├── Info.plist
│   ├── GuzzFit.entitlements
│   ├── Resources/
│   │   ├── axis_foods.db
│   │   └── Assets.xcassets/
│   └── Sources/
│       ├── App/
│       ├── DesignSystem/
│       ├── Services/
│       └── Features/
├── preview/
│   └── index.html
├── tests/
│   └── e2e/
└── local-only/               # GITIGNORED — never committed
    └── my-calibrated-profile.json
```
