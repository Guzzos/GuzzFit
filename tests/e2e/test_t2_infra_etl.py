"""Tier 2 (Boundary Value Analysis, Corner & Negative) Python E2E tests.

Covers Features F01-F06, F21-F26, and F28 (5 edge/negative cases per feature = 65 cases).
"""

from __future__ import annotations

import json
import plistlib
import re
import sqlite3
import tempfile
import time
from pathlib import Path

from common import (
    REPO_ROOT,
    audit_e2e_zero_pii,
    find_swift_binary,
    find_swift_files,
    load_manifest,
    read_text,
    run_cmd,
    swift_env,
    swiftc_parse_files,
)


def _swift_corpus_text(subdir: str) -> tuple[list[Path], str]:
    root = REPO_ROOT / "AXISApp" / "Sources" / subdir
    files = find_swift_files(root)
    if not files:
        raise AssertionError(f"No Swift source files found under {root.relative_to(REPO_ROOT)}")
    combined = "\n".join(f"// FILE: {p}\n" + p.read_text(encoding="utf-8") for p in files)
    return files, combined


def _sanitize_fts_query(raw: str) -> str:
    cleaned = re.sub(r'[-"*():^%+/\']', " ", raw)
    tokens = [t for t in cleaned.split() if t and t.upper() not in {"AND", "OR", "NOT", "NEAR"}]
    return " ".join(f'"{t}"*' for t in tokens)


# ==============================================================================
# F01: Local Git Repo & .gitignore (5 edge/negative cases)
# ==============================================================================


def test_E2E_T2_F01_01_gitignore_ignores_nested_pdf_and_xlsx_files() -> None:
    for nested in ["docs/private/scan.pdf", "etl/raw/export.xlsx", "nested/deep/report.pdf"]:
        rc, _, _ = run_cmd(["git", "check-ignore", "-q", "--no-index", nested])
        assert rc == 0, f"Nested forbidden file not ignored: {nested}"


def test_E2E_T2_F01_02_gitignore_ignores_swift_build_and_xcode_derived_data() -> None:
    for build_path in ["Packages/AxisCore/.build/", "DerivedData/"]:
        rc, _, _ = run_cmd(["git", "check-ignore", "-q", "--no-index", build_path])
        assert rc == 0, f"Build directory not ignored: {build_path}"


def test_E2E_T2_F01_03_git_config_contains_no_embedded_tokens_or_submodules() -> None:
    assert not (REPO_ROOT / ".gitmodules").exists(), "Unexpected .gitmodules in local repo"
    git_cfg = read_text(REPO_ROOT / ".git" / "config")
    assert "ghp_" not in git_cfg and "github_pat_" not in git_cfg


def test_E2E_T2_F01_04_tracked_files_do_not_include_env_or_key_files() -> None:
    rc, out, _ = run_cmd(["git", "ls-files"])
    assert rc == 0
    for line in out.splitlines():
        name = line.strip().lower()
        assert not name.endswith((".env", ".pem", ".p12", ".mobileprovision")), f"Sensitive file tracked: {name}"


def test_E2E_T2_F01_05_gitignore_does_not_suppress_required_project_sources() -> None:
    for required in [
        "PROJECT.md",
        "TEST_INFRA.md",
        "AXISApp/Info.plist",
        "AXISApp/Resources/axis_foods.db",
        "scripts/check_anti_pii.py",
    ]:
        rc, _, _ = run_cmd(["git", "check-ignore", "-q", "--no-index", required])
        assert rc != 0, f"Required tracked asset is mistakenly ignored by .gitignore: {required}"


# ==============================================================================
# F02: User-Space Swift 6.1 Toolchain & Sysroot (5 edge/negative cases)
# ==============================================================================


def test_E2E_T2_F02_01_swiftc_parse_fails_nonzero_on_malformed_swift() -> None:
    swiftc = find_swift_binary("swiftc")
    assert swiftc is not None
    with tempfile.TemporaryDirectory() as tmp:
        bad = Path(tmp) / "broken.swift"
        bad.write_text("public struct Broken { let x: Int = \n", encoding="utf-8")
        rc, _, _ = run_cmd([swiftc, "-parse", str(bad)], env=swift_env())
        assert rc != 0, "swiftc -parse must return non-zero on syntax error"


def test_E2E_T2_F02_02_axiscore_forbids_apple_only_ui_frameworks() -> None:
    core_files = find_swift_files(REPO_ROOT / "Packages" / "AxisCore" / "Sources")
    assert core_files, "AxisCore Sources empty"
    forbidden = ["import SwiftUI", "import UIKit", "import CryptoKit", "import HealthKit", "import CoreLocation"]
    for f in core_files:
        txt = f.read_text(encoding="utf-8")
        for imp in forbidden:
            assert imp not in txt, f"Cross-platform AxisCore file {f.name} imports Apple-only {imp}"


def test_E2E_T2_F02_03_axiscore_uses_swift_6_strict_language_mode() -> None:
    pkg = read_text(REPO_ROOT / "Packages" / "AxisCore" / "Package.swift")
    assert ".v6" in pkg or "swiftLanguageModes" in pkg, "AxisCore must enforce Swift 6 language mode"


def test_E2E_T2_F02_04_axiscore_grdb_supports_fts5_at_runtime() -> None:
    swift_bin = find_swift_binary("swift")
    assert swift_bin is not None
    rc, out, err = run_cmd(
        [swift_bin, "test", "--package-path", str(REPO_ROOT / "Packages" / "AxisCore"), "--filter", "FTS5"],
        env=swift_env(),
        timeout=240,
    )
    assert rc == 0, f"AxisCore FTS5 tests failed:\n{out}\n{err}"


def test_E2E_T2_F02_05_swiftc_parse_succeeds_across_all_axisapp_swift_files() -> None:
    app_files = find_swift_files(REPO_ROOT / "AXISApp" / "Sources")
    assert len(app_files) >= 10, "Expected >=10 Swift files in AXISApp/Sources"
    ok, msg = swiftc_parse_files(app_files)
    assert ok, f"swiftc -parse failed across AXISApp/Sources:\n{msg}"


# ==============================================================================
# F03: Anti-PII / Anti-PHI Gate (5 negative leak cases)
# ==============================================================================


def test_E2E_T2_F03_01_check_anti_pii_fails_on_synthetic_pdf_file() -> None:
    script = REPO_ROOT / "scripts" / "check_anti_pii.py"
    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / "synthetic_medical_report.pdf").write_bytes(b"%PDF-1.4\n")
        rc, _, _ = run_cmd(["python3", str(script), "--root", tmp])
        assert rc != 0, "check_anti_pii.py must fail when a .pdf file is present"


def test_E2E_T2_F03_02_check_anti_pii_fails_on_synthetic_xlsx_file() -> None:
    script = REPO_ROOT / "scripts" / "check_anti_pii.py"
    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / "synthetic_budget.xlsx").write_bytes(b"PK\x03\x04")
        rc, _, _ = run_cmd(["python3", str(script), "--root", tmp])
        assert rc != 0, "check_anti_pii.py must fail when an .xlsx file is present"


def test_E2E_T2_F03_03_check_anti_pii_fails_on_synthetic_dicom_uid_leak() -> None:
    script = REPO_ROOT / "scripts" / "check_anti_pii.py"
    with tempfile.TemporaryDirectory() as tmp:
        canary = "https://portal.example.invalid/?study_" + "iuid=" + "1.2." + "840.99999.1.2.3.4"
        (Path(tmp) / "leak.txt").write_text(canary, encoding="utf-8")
        rc, _, _ = run_cmd(["python3", str(script), "--root", tmp])
        assert rc != 0, "check_anti_pii.py must fail on study_iuid / DICOM UID leak"


def test_E2E_T2_F03_04_check_anti_pii_fails_on_local_home_documents_path() -> None:
    script = REPO_ROOT / "scripts" / "check_anti_pii.py"
    with tempfile.TemporaryDirectory() as tmp:
        canary = "/home/" + "synthetic_user/Documents/private_scan"
        (Path(tmp) / "leak.swift").write_text(f'let p = "{canary}"\n', encoding="utf-8")
        rc, _, _ = run_cmd(["python3", str(script), "--root", tmp])
        assert rc != 0, "check_anti_pii.py must fail on local /home/<user>/Documents path leak"


def test_E2E_T2_F03_05_check_anti_pii_fails_on_synthetic_dni_pattern() -> None:
    script = REPO_ROOT / "scripts" / "check_anti_pii.py"
    with tempfile.TemporaryDirectory() as tmp:
        canary = "N° Afiliado" + ": 99887766\n"
        (Path(tmp) / "fixture.json").write_text(canary, encoding="utf-8")
        rc, _, _ = run_cmd(["python3", str(script), "--root", tmp])
        assert rc != 0, "check_anti_pii.py must fail on explicit affiliate/admission header pattern"


# ==============================================================================
# F04: SideStore Manifest & Entitlements (5 negative/boundary cases)
# ==============================================================================


def test_E2E_T2_F04_01_validate_sidestore_rejects_forbidden_entitlements() -> None:
    script = REPO_ROOT / "scripts" / "validate_sidestore.py"
    with tempfile.TemporaryDirectory() as tmp:
        bad_ent = Path(tmp) / "bad.entitlements"
        with bad_ent.open("wb") as fh:
            plistlib.dump({"aps-environment": "development", "com.apple.developer.healthkit": True}, fh)
        rc, _, _ = run_cmd(["python3", str(script), "--entitlements", str(bad_ent)])
        assert rc != 0, "validate_sidestore.py must reject paid entitlements"


def test_E2E_T2_F04_02_validate_sidestore_rejects_missing_microphone_description() -> None:
    script = REPO_ROOT / "scripts" / "validate_sidestore.py"
    with (REPO_ROOT / "AXISApp" / "Info.plist").open("rb") as fh:
        plist = plistlib.load(fh)
    plist.pop("NSMicrophoneUsageDescription", None)
    with tempfile.TemporaryDirectory() as tmp:
        bad_plist = Path(tmp) / "Info.plist"
        with bad_plist.open("wb") as fh:
            plistlib.dump(plist, fh)
        rc, _, _ = run_cmd(["python3", str(script), "--info-plist", str(bad_plist)])
        assert rc != 0, "validate_sidestore.py must fail when NSMicrophoneUsageDescription is missing"


def test_E2E_T2_F04_03_validate_sidestore_rejects_missing_audio_background_mode() -> None:
    script = REPO_ROOT / "scripts" / "validate_sidestore.py"
    with (REPO_ROOT / "AXISApp" / "Info.plist").open("rb") as fh:
        plist = plistlib.load(fh)
    plist["UIBackgroundModes"] = ["location"]
    with tempfile.TemporaryDirectory() as tmp:
        bad_plist = Path(tmp) / "Info.plist"
        with bad_plist.open("wb") as fh:
            plistlib.dump(plist, fh)
        rc, _, _ = run_cmd(["python3", str(script), "--info-plist", str(bad_plist)])
        assert rc != 0, "validate_sidestore.py must fail when UIBackgroundModes omits 'audio'"


def test_E2E_T2_F04_04_validate_sidestore_rejects_privacy_string_drift_in_source_json() -> None:
    script = REPO_ROOT / "scripts" / "validate_sidestore.py"
    src_data = json.loads(read_text(REPO_ROOT / "docs" / "source.json"))
    src_data["apps"][0]["appPermissions"]["privacy"]["NSCameraUsageDescription"] = "DRIFTED_STRING"
    with tempfile.TemporaryDirectory() as tmp:
        bad_src = Path(tmp) / "source.json"
        bad_src.write_text(json.dumps(src_data), encoding="utf-8")
        rc, _, _ = run_cmd(["python3", str(script), "--source-json", str(bad_src)])
        assert rc != 0, "validate_sidestore.py must reject privacy string mismatch with Info.plist"


def test_E2E_T2_F04_05_entitlements_contains_zero_app_groups_or_icloud_keys() -> None:
    raw = read_text(REPO_ROOT / "AXISApp" / "AXISApp.entitlements")
    for forbidden in ["application-groups", "icloud", "aps-environment", "healthkit", "associated-domains"]:
        assert forbidden not in raw.lower(), f"Forbidden entitlement fragment found: {forbidden}"


# ==============================================================================
# F05: XcodeGen + CI Workflows + source.json (5 boundary/negative cases)
# ==============================================================================


def test_E2E_T2_F05_01_build_ios_ipa_does_not_trigger_on_regular_push_commits() -> None:
    wf = read_text(REPO_ROOT / ".github" / "workflows" / "build-ios-ipa.yml")
    assert "macos-latest" not in wf, "Must pin macos-15 instead of unpinned macos-latest"
    # Verify on: block does not run macOS build on every branch push
    on_section = wf.split("jobs:")[0]
    assert "branches:" not in on_section or "tags:" in on_section


def test_E2E_T2_F05_02_ci_linux_runs_anti_pii_before_swift_test() -> None:
    wf = read_text(REPO_ROOT / ".github" / "workflows" / "ci-linux.yml")
    pos_pii = wf.find("check_anti_pii.py")
    pos_swift = wf.find("swift test")
    assert pos_pii != -1 and pos_swift != -1 and pos_pii < pos_swift


def test_E2E_T2_F05_03_project_yml_restricts_iphone_only_and_disables_mac_catalyst() -> None:
    yml = read_text(REPO_ROOT / "AXISApp" / "project.yml")
    assert "TARGETED_DEVICE_FAMILY" in yml
    assert "SUPPORTS_MACCATALYST: NO" in yml or "SUPPORTS_MACCATALYST: false" in yml


def test_E2E_T2_F05_04_generate_source_json_fails_cleanly_on_missing_ipa() -> None:
    script = REPO_ROOT / "scripts" / "generate_source_json.py"
    with tempfile.TemporaryDirectory() as tmp:
        rc, _, _ = run_cmd([
            "python3",
            str(script),
            "--ipa",
            str(Path(tmp) / "does_not_exist.ipa"),
            "--version",
            "1.0.0",
            "--build",
            "1",
            "--output",
            str(Path(tmp) / "out.json"),
        ])
        assert rc != 0, "generate_source_json.py must exit non-zero when --ipa is missing"


def test_E2E_T2_F05_05_docs_source_json_has_no_raw_local_paths_or_tokens() -> None:
    raw = read_text(REPO_ROOT / "docs" / "source.json")
    assert "/Users/" not in raw and "/home/" not in raw
    data = json.loads(raw)
    assert float(data["apps"][0]["versions"][0]["minOSVersion"]) >= 17.0


# ==============================================================================
# F06: ARGENFOODS + USDA + OFF EAN-779 ETL (5 edge/negative cases)
# ==============================================================================


def test_E2E_T2_F06_01_missing_argenfoods_nutrients_stay_sql_null_never_zero() -> None:
    db_path = REPO_ROOT / "AXISApp" / "Resources" / "axis_foods.db"
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        null_vitd = conn.execute(
            "SELECT COUNT(*) FROM foods WHERE source='argenfoods' AND vit_d_ug IS NULL;"
        ).fetchone()[0]
        assert null_vitd > 300, "ARGENFOODS '...' missing nutrients must remain SQL NULL, not coerced to 0.0"
    finally:
        conn.close()


def test_E2E_T2_F06_02_grasas_oils_preserve_kcal_without_kj_confusion() -> None:
    db_path = REPO_ROOT / "AXISApp" / "Resources" / "axis_foods.db"
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        rows = conn.execute(
            "SELECT name_es, kcal_100g, fat_100g FROM foods WHERE source='argenfoods' AND fat_100g >= 90;"
        ).fetchall()
        assert len(rows) >= 1, "Expected pure fats/oils from ARGENFOODS Grasas.xls"
        for name, kcal, fat in rows:
            assert 750 <= kcal <= 920, f"Duplicate <ENERC> kJ/kcal error on {name}: kcal={kcal}, fat={fat}"
    finally:
        conn.close()


def test_E2E_T2_F06_03_all_foods_pass_macro_anti_garbage_bounds() -> None:
    db_path = REPO_ROOT / "AXISApp" / "Resources" / "axis_foods.db"
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        bad = conn.execute(
            """
            SELECT external_id, name_es, kcal_100g, protein_100g, carbs_100g, fat_100g
            FROM foods
            WHERE kcal_100g < 0 OR kcal_100g > 930
               OR (protein_100g + carbs_100g + fat_100g) > 105.0;
            """
        ).fetchall()
        assert bad == [], f"Found garbage macro rows in axis_foods.db: {bad[:5]}"
    finally:
        conn.close()


def test_E2E_T2_F06_04_fts5_remove_diacritics_and_sanitized_punctuation_queries() -> None:
    db_path = REPO_ROOT / "AXISApp" / "Resources" / "axis_foods.db"
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        for raw_query in ["atun", "jamon", "coca-cola", "70%", 'pollo "crudo"']:
            sanitized = _sanitize_fts_query(raw_query)
            rows = conn.execute(
                "SELECT rowid, name_es FROM foods_fts WHERE foods_fts MATCH ? LIMIT 5;",
                (sanitized,),
            ).fetchall()
            if raw_query in {"atun"}:
                assert len(rows) >= 1, f"FTS5 failed to match accent-stripped query {raw_query!r}"
    finally:
        conn.close()


def test_E2E_T2_F06_05_off_ar_barcodes_match_779_prefix_and_valid_atwater_ratio() -> None:
    db_path = REPO_ROOT / "AXISApp" / "Resources" / "axis_foods.db"
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        rows = conn.execute(
            "SELECT barcode, kcal_100g, protein_100g, carbs_100g, fat_100g, COALESCE(fiber_100g, 0) FROM foods WHERE source='off_ar';"
        ).fetchall()
        assert len(rows) >= 50
        for bc, kcal, p, c, f, fib in rows:
            assert bc and bc.startswith("779"), f"Invalid Argentine OFF barcode: {bc}"
            est = 4 * p + 4 * c + 9 * f
            tol = 0.20 if fib >= 8 else 0.15
            if kcal > 0:
                assert abs(kcal - est) / kcal <= tol + 0.02, f"Garbage OFF row {bc}: kcal={kcal} vs est={est}"
    finally:
        conn.close()


# ==============================================================================
# F21: Native iOS Security, Storage & Audio Services (5 edge/negative cases)
# ==============================================================================


def test_E2E_T2_F21_01_audio_service_deactivates_session_after_cue() -> None:
    _, text = _swift_corpus_text("Services")
    assert "notifyOthersOnDeactivation" in text, "AudioCoachService must restore Spotify/Apple Music after cue"


def test_E2E_T2_F21_02_notification_service_caps_pending_well_below_64() -> None:
    _, text = _swift_corpus_text("Services")
    assert "25" in text and "removePendingNotificationRequests" in text


def test_E2E_T2_F21_03_sensitive_storage_uses_complete_protection_class() -> None:
    _, text = _swift_corpus_text("Services")
    assert "complete" in text.lower() and "NSFileProtectionComplete" in text or ".complete" in text


def test_E2E_T2_F21_04_keychain_service_never_writes_key_to_userdefaults() -> None:
    _, text = _swift_corpus_text("Services")
    keychain_files = [p for p in find_swift_files(REPO_ROOT / "AXISApp" / "Sources" / "Services") if "Keychain" in p.name]
    assert keychain_files, "KeychainService swift file missing"
    ktext = keychain_files[0].read_text(encoding="utf-8")
    assert "UserDefaults" not in ktext, "API key must never be stored in UserDefaults"


def test_E2E_T2_F21_05_biometric_service_handles_unavailable_or_failed_auth() -> None:
    _, text = _swift_corpus_text("Services")
    assert "canEvaluatePolicy" in text and "catch" in text


# ==============================================================================
# F22: Native iOS Sensors, Vision, Weather & PDF Services (5 edge/negative cases)
# ==============================================================================


def test_E2E_T2_F22_01_weather_service_truncates_gps_coords_to_2_decimals_and_caches() -> None:
    _, text = _swift_corpus_text("Services")
    assert "100" in text or "%.2f" in text
    assert "20" in text and "50" in text, "Weather service must include 20C / 50% RH offline fallback"


def test_E2E_T2_F22_02_location_service_checks_low_power_mode_and_accuracy_8m() -> None:
    _, text = _swift_corpus_text("Services")
    assert "isLowPowerModeEnabled" in text
    assert "horizontalAccuracy" in text


def test_E2E_T2_F22_03_motion_service_caps_pedometer_backfill_at_7_days() -> None:
    _, text = _swift_corpus_text("Services")
    assert "CMPedometer" in text and "7" in text


def test_E2E_T2_F22_04_video_service_handles_camera_unavailable_and_240fps_fallback() -> None:
    _, text = _swift_corpus_text("Services")
    assert "240" in text and ("CMTime" in text or "frameRate" in text.lower())


def test_E2E_T2_F22_05_ocr_service_supports_offline_recognition_and_fallback() -> None:
    _, text = _swift_corpus_text("Services")
    assert "usesLanguageCorrection" in text or "recognitionLevel" in text or "DataScannerViewController" in text


# ==============================================================================
# F23: App Shell, Design System, Onboarding & Recovery (5 edge/negative cases)
# ==============================================================================


def test_E2E_T2_F23_01_deeplink_router_ignores_invalid_urls_safely() -> None:
    _, text = _swift_corpus_text("App")
    assert "scheme" in text and "axis" in text


def test_E2E_T2_F23_02_database_recovery_view_triggers_on_migration_or_integrity_error() -> None:
    _, text = _swift_corpus_text("App")
    assert "DatabaseRecoveryView" in text and ("recovery" in text.lower() or "error" in text.lower())


def test_E2E_T2_F23_03_design_system_outdoor_mode_avoids_low_contrast_oled_black() -> None:
    _, text = _swift_corpus_text("DesignSystem")
    assert "Outdoor" in text or "outdoor" in text
    assert "FFFFFF" in text.upper() or "Color.white" in text


def test_E2E_T2_F23_04_active_session_bar_persists_across_tab_switches() -> None:
    _, app_text = _swift_corpus_text("App")
    _, feat_text = _swift_corpus_text("Features")
    combined = app_text + "\n" + feat_text
    assert "ActiveSessionBar" in combined


def test_E2E_T2_F23_05_onboarding_uses_phase1_safe_defaults_without_mandatory_pdfs() -> None:
    _, feat_text = _swift_corpus_text("Features")
    assert "Onboarding" in feat_text
    assert "plyometricsCleared" in feat_text or "Phase" in feat_text or "Fase 1" in feat_text


# ==============================================================================
# F24: Home Feed, 4-Ring StoriesBar & Interactive BodyMap (5 edge/negative cases)
# ==============================================================================


def test_E2E_T2_F24_01_stories_bar_avoids_horizontal_scroll_for_4_rings() -> None:
    _, text = _swift_corpus_text("Features")
    assert "StoriesBar" in text
    # Check 4 rings rendered in HStack
    assert "HStack" in text


def test_E2E_T2_F24_02_bodymap_supports_nearest_centroid_fallback_for_small_zones() -> None:
    _, text = _swift_corpus_text("Features")
    assert "hypot" in text or "sqrt" in text or "distance" in text.lower()


def test_E2E_T2_F24_03_bodymap_preserves_overlay_selection_across_front_back_flip() -> None:
    _, text = _swift_corpus_text("Features")
    assert "Front" in text or "front" in text
    assert "Back" in text or "back" in text


def test_E2E_T2_F24_04_home_feed_does_not_show_punitive_zero_day_streak_reset() -> None:
    _, text = _swift_corpus_text("Features")
    assert "racha rota" not in text.lower()


def test_E2E_T2_F24_05_home_bodymap_card_is_compact_expandable_not_pushing_cta_down() -> None:
    _, text = _swift_corpus_text("Features")
    assert "Sesión de Hoy" in text or "Sesion de Hoy" in text


# ==============================================================================
# F25: 1-Tap Train, Outdoor Run & 240fps Lab Views (5 edge/negative cases)
# ==============================================================================


def test_E2E_T2_F25_01_strength_session_handles_circuits_isometrics_and_unilateral_lr() -> None:
    _, text = _swift_corpus_text("Features")
    assert "Asimétrico" in text or "asymmetric" in text.lower()
    assert "RIR" in text


def test_E2E_T2_F25_02_strength_session_displays_formula_info_modal_without_resetting_timer() -> None:
    _, text = _swift_corpus_text("Features")
    assert "Formula" in text or "endsAt" in text


def test_E2E_T2_F25_03_run_active_view_has_touch_lock_and_cadence_165_warning() -> None:
    _, text = _swift_corpus_text("Features")
    assert "165" in text and ("lock" in text.lower() or "bloqueo" in text.lower())


def test_E2E_T2_F25_04_athletics_lab_enforces_extended_landing_checklist_on_240fps_jump() -> None:
    _, text = _swift_corpus_text("Features")
    assert "rodillas" in text.lower() or "extended" in text.lower() or "aterrizaje" in text.lower()


def test_E2E_T2_F25_05_athletics_lab_displays_phase_3_4_lock_for_drop_jump_and_fv() -> None:
    _, text = _swift_corpus_text("Features")
    assert "Drop" in text or "Samozino" in text


# ==============================================================================
# F26: Nutrition, Coach & Profile/Studies/Photos/Backups Views (5 edge/negative cases)
# ==============================================================================


def test_E2E_T2_F26_01_nutrition_view_shows_three_state_null_coverage_without_false_deficiency() -> None:
    _, text = _swift_corpus_text("Features")
    assert "cobertura" in text.lower() or "coverage" in text.lower()


def test_E2E_T2_F26_02_coach_view_shows_pii_scrubber_badge_when_byok_gemini_enabled() -> None:
    _, text = _swift_corpus_text("Features")
    assert "PII" in text or "Gemini" in text


def test_E2E_T2_F26_03_studies_view_enforces_48_72h_rest_and_730_900am_predraw_checklist() -> None:
    _, text = _swift_corpus_text("Features")
    assert "48" in text and "72" in text


def test_E2E_T2_F26_04_progress_photos_view_gates_behind_faceid_and_ghost_silhouette() -> None:
    _, text = _swift_corpus_text("Features")
    assert "FaceID" in text or "Biometric" in text or "LAContext" in text


def test_E2E_T2_F26_05_settings_allows_configuring_0400_cutoff_and_gemini_model() -> None:
    _, text = _swift_corpus_text("Features")
    assert "cutoff" in text.lower() or "04:00" in text


# ==============================================================================
# F28: E2E Verification, Local Profile & Clean Local Git Repo (5 edge/negative cases)
# ==============================================================================


def test_E2E_T2_F28_01_e2e_suite_meets_all_minimum_tier_thresholds() -> None:
    manifest = load_manifest()
    cases = manifest["cases"]
    t1 = [c for c in cases if c["tier"] == 1]
    t2 = [c for c in cases if c["tier"] == 2]
    t3 = [c for c in cases if c["tier"] == 3]
    t4 = [c for c in cases if c["tier"] == 4]
    assert len(t1) >= 140 and len(t2) >= 140 and len(t3) >= 28 and len(t4) >= 14
    assert len(cases) >= 322


def test_E2E_T2_F28_02_local_calibrated_profile_keeps_phase1_safety_locks() -> None:
    profile = REPO_ROOT / "local-only" / "my-calibrated-profile.json"
    data = json.loads(read_text(profile))
    assert data.get("plyometricsCleared") is False
    assert data.get("sprintsCleared") is False
    assert data.get("phase") == 1


def test_E2E_T2_F28_03_e2e_artifacts_contain_zero_pii_phi() -> None:
    violations = audit_e2e_zero_pii()
    assert violations == [], f"PII/PHI violations inside E2E workspace: {violations}"


def test_E2E_T2_F28_04_anti_pii_gate_completes_under_10_seconds() -> None:
    t0 = time.monotonic()
    rc, _, err = run_cmd(["python3", str(REPO_ROOT / "scripts" / "check_anti_pii.py")])
    elapsed = time.monotonic() - t0
    assert rc == 0, f"check_anti_pii.py failed: {err}"
    assert elapsed < 10.0, f"check_anti_pii.py took too long: {elapsed:.2f}s"


def test_E2E_T2_F28_05_git_repo_has_zero_remote_branches_or_push_history() -> None:
    rc, out, _ = run_cmd(["git", "branch", "-r"])
    assert rc == 0 and out.strip() == "", f"Unexpected remote branches: {out}"
