# TEST_READY — AXIS Fitness E2E Verification Suite

> **Zero PII/PHI Guarantee:** This document and the entire `tests/e2e/` suite contain zero personally identifiable or protected health information (PII/PHI).

The opaque-box, requirement-driven 4-tier E2E test suite (`tests/e2e/`) is complete, structurally verified (`328/328` cases mapped and passing `run_e2e.py --mode structure --tier all`), and ready for milestone and final M6 execution. See `TEST_INFRA.md` for full interface contracts, oracles, and anonymous fixture specifications.

---

## Test Runner

```bash
# Full E2E execution across all 4 tiers and all 3 backends (Python + Swift 6.1 + Node v22)
python3 tests/e2e/run_e2e.py --mode full --tier all

# Structural, AST, syntax, manifest, and zero-PII verification
python3 tests/e2e/run_e2e.py --mode structure --tier all

# Single-tier execution with JSON output
python3 tests/e2e/run_e2e.py --mode full --tier 1 --json
```

---

## Coverage Summary

| Tier | Methodology | Minimum Required | Implemented |
|---|---|---:|---:|
| **Tier 1** | Category-Partition (Equivalence Classes) | >= 140 (`5 × 28`) | **140** |
| **Tier 2** | Boundary Value Analysis (BVA) & Negative/Error Paths | >= 140 (`5 × 28`) | **140** |
| **Tier 3** | Pairwise & Cross-Feature Integration | >= 28 | **32** |
| **Tier 4** | Real-World Workload Scenarios | >= 14 | **16** |
| **Total** | **All Tiers (`1–4`)** | **>= 322** | **328** |

- **Backends:** Python (`150` cases across `test_t1_infra_etl.py`, `test_t2_infra_etl.py`, `test_t3_integration.py`, `test_t4_workloads.py`), Swift 6.1 (`162` cases in `tests/e2e/swift_e2e/`), Node v22 (`16` cases in `tests/e2e/preview_dom_e2e.mjs`).
- **Structure Gate (`run_e2e.py --mode structure --tier all`):** `140/140` Tier 1, `140/140` Tier 2, `32/32` Tier 3, `16/16` Tier 4 (`328` total), `PASS`.

---

## Feature Checklist

| ID | Feature (`PROJECT.md`) | Milestone | Backend | Tier 1 | Tier 2 | Tier 3 / Tier 4 Coverage | Status |
|---|---|---|---|---:|---:|---|---|
| `F01` | Local Git Repo & `.gitignore` | M1 | Python | 5 | 5 | `T3-01`, `T4-01` | Ready (commit check finalized at M6) |
| `F02` | User-Space Swift 6.1 Toolchain & Sysroot | M1 | Python | 5 | 5 | `T3-01`, `T4-01` | Ready (`T2_F02_05` awaits M4/M5 `GuzzFit/Sources`) |
| `F03` | Anti-PII / Anti-PHI Gate (`check_anti_pii.py`) | M1 | Python | 5 | 5 | `T3-02`, `T4-03` | Verified (`10/10` T1+T2 PASS) |
| `F04` | SideStore Manifest & Entitlements (`FM-ARCH-02`) | M1 | Python | 5 | 5 | `T3-03`, `T4-01` | Verified (`10/10` T1+T2 PASS) |
| `F05` | XcodeGen + CI Workflows + `source.json` (`FM-ARCH-03`) | M1 | Python | 5 | 5 | `T3-03`, `T4-01` | Verified (`10/10` T1+T2 PASS) |
| `F06` | ARGENFOODS + USDA + OFF EAN-779 ETL (`FM-PERF-01`, `FM-SCI-6B`) | M2 | Python | 5 | 5 | `T3-04`, `T4-02` | Verified (`10/10` T1+T2 PASS) |
| `F07` | `FoodsDatabase` RO FTS5 + Query Sanitizer (`FM-PERF-01`) | M2 | Swift + Python | 5 | 5 | `T3-04`, `T3-20`, `T4-02` | Ready |
| `F08` | `UserDatabase` GRDB Resilience & Immutable Snapshots | M2 | Swift | 5 | 5 | `T3-19`, `T3-20`, `T4-11` | Ready |
| `F09` | `BackupEnvelope` & AES-256-GCM (`FM-ARCH-01`) | M2 | Swift | 5 | 5 | `T3-19`, `T4-11` | Ready |
| `F10` | `LogicalClock` `UTC-3` & `04:00 AM` Cutoff (`FM-SCI-6A`) | M3 | Swift | 5 | 5 | `T3-11`, `T4-12` | Ready |
| `F11` | `SpineEngine` 4-Vector Motor & Phase Gates (`FM-MED-01/02/03`) | M3 | Swift | 5 | 5 | `T3-09`, `T3-10`, `T4-09`, `T4-10` | Ready |
| `F12` | Guided 4-Min Spinal Warmup & Excel Safe Substitutions | M3 | Swift | 5 | 5 | `T3-09`, `T4-09` | Ready |
| `F13` | `PlateLoader` & `StrengthEngine` (`FM-SCI-2A/2B`) | M3 | Swift | 5 | 5 | `T3-10`, `T4-11` | Ready |
| `F14` | `HypertrophyEngine` (`FM-SCI-1A/1B`) | M3 | Swift | 5 | 5 | `T3-14`, `T4-09` | Ready |
| `F15` | `SpeedEngine` & `JumpPowerEngine` (`FM-SCI-3A`, `FM-SCI-4A/4B`) | M3 | Swift | 5 | 5 | `T3-15`, `T4-12`, `T4-16` | Ready |
| `F16` | `EnergyEngine` & `NutritionValidator` (`FM-SCI-6A/6B`) | M3 | Swift | 5 | 5 | `T3-11`, `T3-12`, `T3-20`, `T4-15` | Ready |
| `F17` | `FatigueEngine`, `TrainingLoadEngine` & `FingerTap` (`FM-SCI-5A/5B`) | M3 | Swift | 5 | 5 | `T3-14`, `T3-16`, `T4-09`, `T4-10` | Ready |
| `F18` | `BiomarkerEngine` (`0/6` Explorer) (`FM-SCI-7A`) | M3 | Swift | 5 | 5 | `T3-17`, `T4-13` | Ready |
| `F19` | `HydrationEngine` & `SleepEngine` (`FM-SCI-7B/7C`) | M3 | Swift | 5 | 5 | `T3-12`, `T3-13`, `T4-12` | Ready |
| `F20` | `CoachNLPEngine`, `PIIScrubber` & `PrescriptionEngine` | M3 | Swift | 5 | 5 | `T3-18`, `T3-21`, `T3-22`, `T4-14` | Ready |
| `F21` | Native iOS Security, Storage & Audio Services | M4 | Python | 5 | 5 | `T3-05`, `T3-06`, `T4-04` | Ready |
| `F22` | Native iOS Sensors, Vision, Weather & PDF Services | M4 | Python | 5 | 5 | `T3-05`, `T3-07`, `T4-04` | Ready |
| `F23` | App Shell, Design System, Onboarding & Recovery | M4 | Python | 5 | 5 | `T3-06`, `T3-08`, `T4-04` | Ready |
| `F24` | Home Feed, 4-Ring `StoriesBar` & Interactive BodyMap | M5 | Python | 5 | 5 | `T3-07`, `T3-23`, `T4-05` | Ready |
| `F25` | 1-Tap Train, Outdoor Run & 240fps Lab Views | M5 | Python | 5 | 5 | `T3-07`, `T3-24`, `T4-05` | Ready |
| `F26` | Nutrition, Coach & Profile/Studies/Photos/Backups Views | M5 | Python | 5 | 5 | `T3-08`, `T3-25`, `T4-05` | Ready |
| `F27` | Standalone Interactive HTML/SVG Preview (`preview/index.html`) | M5 | Node v22 | 5 | 5 | `T3-23..T3-26`, `T4-07`, `T4-08` | Ready |
| `F28` | E2E Verification, Local Profile & Clean Local Git Repo | M6 | Python | 5 | 5 | `T3-27..T3-32`, `T4-06` | Ready |
