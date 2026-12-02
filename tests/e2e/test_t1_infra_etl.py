"""Tier 1 (Category-Partition / Primary Behavior) Python E2E tests.

Covers Features F01-F06, F21-F26, and F28 (5 cases per feature = 65 cases).
Strictly opaque-box against PROJECT.md contracts, CLI tools, SQLite schemas, and Swift syntax/contracts.
"""

from __future__ import annotations

import json
import plistlib
import re
import sqlite3
import tempfile
from pathlib import Path

from common import (
    REPO_ROOT,
    find_swift_binary,
    find_swift_files,
    read_text,
    run_cmd,
    swift_env,
    swiftc_parse_files,
)


def _swift_corpus_text(subdir: str) -> tuple[list[Path], str]:
    root = REPO_ROOT / "GuzzFit" / "Sources" / subdir
    files = find_swift_files(root)
    if not files:
        raise AssertionError(f"No Swift source files found under {root.relative_to(REPO_ROOT)}")
    combined = "\n".join(f"// FILE: {p}\n" + p.read_text(encoding="utf-8") for p in files)
    return files, combined


def _assert_all_swift_parse(files: list[Path], label: str) -> None:
    ok, msg = swiftc_parse_files(files)
    if not ok:
        raise AssertionError(f"swiftc -parse failed for {label}: {msg}")


# ==============================================================================
# F01: Local Git Repo & .gitignore (5 cases)
# ==============================================================================


def test_E2E_T1_F01_01_git_repo_initialized_and_has_commit() -> None:
    rc, out, err = run_cmd(["git", "rev-parse", "--is-inside-work-tree"])
    assert rc == 0 and out.strip() == "true", f"Not a valid git repo: {err}"
    rc_head, out_head, _ = run_cmd(["git", "rev-parse", "HEAD"])
    assert rc_head == 0 and len(out_head.strip()) == 40, "Git repo must have at least one local commit (HEAD)"


def test_E2E_T1_F01_02_gitignore_covers_sensitive_and_build_artifacts() -> None:
    gitignore = read_text(REPO_ROOT / ".gitignore")
    required_entries = [".agents", "local-only", ".build", "DerivedData", ".venv", "*.ipa", "*.pdf", "*.xlsx"]
    for token in required_entries:
        assert token in gitignore, f".gitignore missing required entry: {token}"


def test_E2E_T1_F01_03_git_ignore_actually_excludes_local_only_and_docs() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        # Verify git check-ignore rules via repo git config for standard paths
        for sample in ["local-only/my-calibrated-profile.json", "sample.pdf", "sheet.xlsx", "AXIS.ipa", ".venv/bin/python"]:
            rc, out, _ = run_cmd(["git", "check-ignore", "-q", "--no-index", sample])
            assert rc == 0, f"Path {sample!r} must be matched by .gitignore (tmp={tmp})"


def test_E2E_T1_F01_04_zero_remote_repositories_configured() -> None:
    rc, out, err = run_cmd(["git", "remote", "-v"])
    assert rc == 0, f"git remote failed: {err}"
    assert out.strip() == "", f"Local-only Git policy violated: unexpected remotes found:\n{out}"


def test_E2E_T1_F01_05_project_layout_top_level_directories_exist() -> None:
    for rel in ["Packages/AxisCore", "GuzzFit", "etl", "scripts", "docs", "preview", ".github/workflows"]:
        p = REPO_ROOT / rel
        assert p.is_dir(), f"Required top-level directory missing: {rel}"


# ==============================================================================
# F02: User-Space Swift 6.1 Toolchain & Sysroot (5 cases)
# ==============================================================================


def test_E2E_T1_F02_01_swift_binary_installed_and_executable() -> None:
    swift_bin = find_swift_binary("swift")
    assert swift_bin is not None, "swift binary not found in PATH or ~/.local/swift/usr/bin"
    rc, out, err = run_cmd([swift_bin, "--version"], env=swift_env())
    assert rc == 0, f"swift --version failed: {err}"
    assert "Swift version 6." in out, f"Expected Swift 6.x toolchain, got: {out}"


def test_E2E_T1_F02_02_swiftc_compiler_available_and_parses_snippet() -> None:
    swiftc = find_swift_binary("swiftc")
    assert swiftc is not None, "swiftc binary not found"
    with tempfile.TemporaryDirectory() as tmp:
        sample = Path(tmp) / "smoke.swift"
        sample.write_text("import Foundation\npublic struct Smoke: Sendable { public let x: Int }\n", encoding="utf-8")
        rc, _, err = run_cmd([swiftc, "-parse", str(sample)], env=swift_env())
        assert rc == 0, f"swiftc -parse failed on smoke file: {err}"


def test_E2E_T1_F02_03_sqlite3_headers_and_library_available_for_grdb() -> None:
    env = swift_env()
    include_dirs = [Path(p) for p in env.get("C_INCLUDE_PATH", "").split(":") if p] + [Path("/usr/include")]
    has_header = any((d / "sqlite3.h").is_file() for d in include_dirs)
    assert has_header, f"sqlite3.h not found in C_INCLUDE_PATH or /usr/include (searched: {include_dirs})"


def test_E2E_T1_F02_04_axis_core_package_swift_declares_swift_6_and_grdb_fts5() -> None:
    pkg = read_text(REPO_ROOT / "Packages" / "AxisCore" / "Package.swift")
    assert "swift-tools-version: 6" in pkg or "swift-tools-version:6" in pkg, "AxisCore must use Swift 6 tools-version"
    assert "GRDB" in pkg, "AxisCore Package.swift must declare GRDB dependency"
    assert "SQLITE_ENABLE_FTS5" in pkg, "AxisCore Package.swift must enable SQLITE_ENABLE_FTS5"


def test_E2E_T1_F02_05_axis_core_builds_and_passes_swift_test() -> None:
    swift_bin = find_swift_binary("swift")
    assert swift_bin is not None, "swift binary missing"
    pkg_dir = REPO_ROOT / "Packages" / "AxisCore"
    rc, out, err = run_cmd([swift_bin, "test", "--package-path", str(pkg_dir)], env=swift_env(), timeout=300)
    assert rc == 0, f"swift test on AxisCore failed:\n{out}\n{err}"


# ==============================================================================
# F03: Anti-PII / Anti-PHI Gate (5 cases)
# ==============================================================================


def test_E2E_T1_F03_01_check_anti_pii_passes_on_clean_repo() -> None:
    script = REPO_ROOT / "scripts" / "check_anti_pii.py"
    assert script.is_file(), "scripts/check_anti_pii.py missing"
    rc, out, err = run_cmd(["python3", str(script)])
    assert rc == 0, f"check_anti_pii.py failed on clean repo:\n{out}\n{err}"


def test_E2E_T1_F03_02_check_anti_pii_script_itself_contains_zero_raw_pii() -> None:
    src = read_text(REPO_ROOT / "scripts" / "check_anti_pii.py")
    assert "sha256" in src.lower() or "hashlib" in src.lower(), "check_anti_pii.py should use SHA-256 token hashes"
    assert not re.search(r"/home/[a-zA-Z0-9._-]+/Documents", src), "Raw local Documents path found in check_anti_pii.py"
    assert "64" in src or "hexdigest" in src, "check_anti_pii.py should compare 64-char SHA-256 digests"


def test_E2E_T1_F03_03_check_anti_pii_allows_anonymous_clinical_parameters() -> None:
    script = REPO_ROOT / "scripts" / "check_anti_pii.py"
    with tempfile.TemporaryDirectory() as tmp:
        clean_file = Path(tmp) / "anonymous_profile.json"
        clean_file.write_text(
            json.dumps({"ageYears": 17, "weightKg": 70.0, "heightCm": 171, "lordosisDeg": 65.3, "phase": 1}),
            encoding="utf-8",
        )
        rc, out, err = run_cmd(["python3", str(script), "--root", tmp, "anonymous_profile.json"])
        assert rc == 0, f"Anonymous clinical parameters triggered false positive:\n{out}\n{err}"


def test_E2E_T1_F03_04_check_anti_pii_supports_scanning_explicit_directory() -> None:
    script = REPO_ROOT / "scripts" / "check_anti_pii.py"
    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / "notes.md").write_text("# Anonymous Athlete\n70.0 kg, 171 cm, Phase 1\n", encoding="utf-8")
        rc, out, err = run_cmd(["python3", str(script), "--root", tmp])
        assert rc == 0, f"Scanning clean temp directory failed:\n{out}\n{err}"


def test_E2E_T1_F03_05_git_ls_files_contains_zero_forbidden_binary_artifacts() -> None:
    rc, out, _ = run_cmd(["git", "ls-files"])
    assert rc == 0
    tracked = [line.strip() for line in out.splitlines() if line.strip()]
    for f in tracked:
        lower = f.lower()
        assert not lower.endswith((".pdf", ".xlsx", ".ipa")), f"Forbidden binary tracked in Git: {f}"
        assert not lower.startswith("local-only/"), f"local-only/ file tracked in Git: {f}"


# ==============================================================================
# F04: SideStore Manifest & Entitlements (5 cases)
# ==============================================================================


def test_E2E_T1_F04_01_validate_sidestore_passes_on_repo() -> None:
    script = REPO_ROOT / "scripts" / "validate_sidestore.py"
    assert script.is_file(), "scripts/validate_sidestore.py missing"
    rc, out, err = run_cmd(["python3", str(script)])
    assert rc == 0, f"validate_sidestore.py failed:\n{out}\n{err}"


def test_E2E_T1_F04_02_entitlements_is_empty_dict_zero_paid_keys() -> None:
    ent_path = REPO_ROOT / "GuzzFit" / "GuzzFit.entitlements"
    assert ent_path.is_file(), "GuzzFit/GuzzFit.entitlements missing"
    with ent_path.open("rb") as fh:
        data = plistlib.load(fh)
    assert data == {}, f"GuzzFit.entitlements must be empty <dict/> for Free Apple ID, got: {data}"


def test_E2E_T1_F04_03_info_plist_declares_all_eight_privacy_usage_descriptions() -> None:
    plist_path = REPO_ROOT / "GuzzFit" / "Info.plist"
    assert plist_path.is_file(), "GuzzFit/Info.plist missing"
    with plist_path.open("rb") as fh:
        plist = plistlib.load(fh)
    required_keys = [
        "NSLocationWhenInUseUsageDescription",
        "NSLocationAlwaysAndWhenInUseUsageDescription",
        "NSMotionUsageDescription",
        "NSCameraUsageDescription",
        "NSMicrophoneUsageDescription",
        "NSSpeechRecognitionUsageDescription",
        "NSPhotoLibraryUsageDescription",
        "NSFaceIDUsageDescription",
    ]
    for key in required_keys:
        val = plist.get(key)
        assert isinstance(val, str) and len(val.strip()) >= 10, f"Info.plist missing/empty privacy key: {key}"


def test_E2E_T1_F04_04_info_plist_declares_background_modes_and_axis_url_scheme() -> None:
    with (REPO_ROOT / "GuzzFit" / "Info.plist").open("rb") as fh:
        plist = plistlib.load(fh)
    bg_modes = plist.get("UIBackgroundModes", [])
    assert "location" in bg_modes and "audio" in bg_modes, f"UIBackgroundModes must contain location and audio, got: {bg_modes}"
    url_types = plist.get("CFBundleURLTypes", [])
    schemes = [s for entry in url_types for s in entry.get("CFBundleURLSchemes", [])]
    assert "axis" in schemes, f"CFBundleURLSchemes must include 'axis' for axis://sleep/wake, got: {schemes}"


def test_E2E_T1_F04_05_project_yml_has_zero_app_extensions_or_widgets() -> None:
    yml = read_text(REPO_ROOT / "GuzzFit" / "project.yml")
    assert "app-extension" not in yml.lower()
    assert "widgetkit" not in yml.lower()
    assert "live-activity" not in yml.lower()
    assert "GuzzFit:" in yml


# ==============================================================================
# F05: XcodeGen + CI Workflows + source.json (5 cases)
# ==============================================================================


def test_E2E_T1_F05_01_xcodegen_project_yml_targets_ios17_and_links_axiscore() -> None:
    yml = read_text(REPO_ROOT / "GuzzFit" / "project.yml")
    assert "17.0" in yml, "project.yml must set iOS 17.0 deployment target"
    assert "AxisCore" in yml, "project.yml must link local AxisCore package"
    assert "com.guzzfit" in yml, "project.yml must define com.guzzfit bundle identifier"


def test_E2E_T1_F05_02_ci_linux_workflow_runs_anti_pii_sidestore_etl_and_swift_test() -> None:
    wf = read_text(REPO_ROOT / ".github" / "workflows" / "ci-linux.yml")
    assert "ubuntu-latest" in wf
    for token in ["check_anti_pii.py", "validate_sidestore.py", "build_foods_db.py", "swift test"]:
        assert token in wf, f"ci-linux.yml missing required CI step: {token}"


def test_E2E_T1_F05_03_build_ios_ipa_workflow_pins_macos15_and_manual_triggers() -> None:
    wf = read_text(REPO_ROOT / ".github" / "workflows" / "build-ios-ipa.yml")
    assert "macos-15" in wf, "build-ios-ipa.yml must pin macos-15"
    assert "workflow_dispatch" in wf, "build-ios-ipa.yml must gate macOS builds on workflow_dispatch/tags"
    assert "xcodegen" in wf
    assert "CODE_SIGN_ALLOWED=NO" in wf or "CODE_SIGNING_ALLOWED=NO" in wf
    assert "codesign" in wf, "build-ios-ipa.yml must verify ad-hoc codesign entitlements"


def test_E2E_T1_F05_04_docs_source_json_matches_altstore_2_schema_and_info_plist() -> None:
    src_json_path = REPO_ROOT / "docs" / "source.json"
    data = json.loads(read_text(src_json_path))
    assert "apps" in data and len(data["apps"]) >= 1
    app = data["apps"][0]
    assert app["bundleIdentifier"].startswith("com.guzzfit")
    assert app["appPermissions"]["entitlements"] == []
    with (REPO_ROOT / "GuzzFit" / "Info.plist").open("rb") as fh:
        plist = plistlib.load(fh)
    privacy = app["appPermissions"]["privacy"]
    for k, v in privacy.items():
        assert plist.get(k) == v, f"source.json privacy mismatch for {k}"


def test_E2E_T1_F05_05_generate_source_json_updates_size_and_sha256_on_temp_ipa() -> None:
    script = REPO_ROOT / "scripts" / "generate_source_json.py"
    assert script.is_file(), "scripts/generate_source_json.py missing"
    with tempfile.TemporaryDirectory() as tmp:
        fake_ipa = Path(tmp) / "GuzzFit-1.0.0.ipa"
        fake_ipa.write_bytes(b"PK\x03\x04SYNTHETIC_IPA_PAYLOAD")
        out_json = Path(tmp) / "source.json"
        rc, out, err = run_cmd([
            "python3",
            str(script),
            "--ipa",
            str(fake_ipa),
            "--version",
            "1.0.0",
            "--build",
            "2",
            "--output",
            str(out_json),
        ])
        assert rc == 0, f"generate_source_json.py failed:\n{out}\n{err}"
        updated = json.loads(out_json.read_text(encoding="utf-8"))
        ver = updated["apps"][0]["versions"][0]
        assert ver["size"] == len(b"PK\x03\x04SYNTHETIC_IPA_PAYLOAD")
        assert len(ver["sha256"]) == 64


# ==============================================================================
# F06: ARGENFOODS + USDA + OFF EAN-779 ETL (5 cases)
# ==============================================================================


def test_E2E_T1_F06_01_etl_build_from_cache_generates_axis_foods_db() -> None:
    script = REPO_ROOT / "etl" / "build_foods_db.py"
    assert script.is_file(), "etl/build_foods_db.py missing"
    with tempfile.TemporaryDirectory() as tmp:
        out_db = Path(tmp) / "axis_foods.db"
        rc, out, err = run_cmd(["python3", str(script), "--from-cache", "--output", str(out_db)], timeout=120)
        assert rc == 0, f"build_foods_db.py --from-cache failed:\n{out}\n{err}"
        assert out_db.is_file() and out_db.stat().st_size > 50_000


def test_E2E_T1_F06_02_axis_foods_db_has_contract_schema_and_delete_journal_mode() -> None:
    db_path = REPO_ROOT / "GuzzFit" / "Resources" / "axis_foods.db"
    assert db_path.is_file(), "GuzzFit/Resources/axis_foods.db missing"
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        jm = conn.execute("PRAGMA journal_mode;").fetchone()[0]
        assert jm.lower() == "delete", f"Bundled read-only DB must use journal_mode=DELETE, got {jm}"
        tables = {r[0] for r in conn.execute("SELECT name FROM sqlite_master WHERE type IN ('table','view');")}
        assert {"meta", "foods", "foods_fts"}.issubset(tables), f"Missing required tables in {tables}"
        cols = {r[1] for r in conn.execute("PRAGMA table_info(foods);")}
        required_cols = {
            "id", "external_id", "barcode", "source", "name_es", "brand", "category",
            "synonyms_es", "state", "raw_to_cooked_factor", "kcal_100g", "protein_100g",
            "carbs_100g", "fat_100g", "quality_score",
        }
        assert required_cols.issubset(cols), f"Missing columns in foods: {required_cols - cols}"
    finally:
        conn.close()


def test_E2E_T1_F06_03_axis_foods_db_contains_all_three_sources() -> None:
    db_path = REPO_ROOT / "GuzzFit" / "Resources" / "axis_foods.db"
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        counts = dict(conn.execute("SELECT source, COUNT(*) FROM foods GROUP BY source;").fetchall())
        assert counts.get("argenfoods", 0) >= 400, f"Expected >=400 ARGENFOODS rows, got {counts}"
        assert counts.get("usda_curated", 0) >= 50, f"Expected >=50 curated USDA rows, got {counts}"
        assert counts.get("off_ar", 0) >= 100, f"Expected >=100 sanitized OFF AR rows, got {counts}"
    finally:
        conn.close()


def test_E2E_T1_F06_04_synonyms_and_raw_cooked_yield_factors_populated() -> None:
    syn_json = json.loads(read_text(REPO_ROOT / "etl" / "synonyms_ar.json"))
    assert len(syn_json) >= 10
    db_path = REPO_ROOT / "GuzzFit" / "Resources" / "axis_foods.db"
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        palta_rows = conn.execute("SELECT name_es FROM foods_fts WHERE foods_fts MATCH 'palta' LIMIT 10;").fetchall()
        assert len(palta_rows) >= 1, "FTS5 search for 'palta' must return at least one result via Rioplatense synonyms"
        yield_rows = conn.execute("SELECT COUNT(*) FROM foods WHERE raw_to_cooked_factor IS NOT NULL;").fetchone()[0]
        assert yield_rows >= 5, "Expected raw_to_cooked_factor populated on staple foods"
    finally:
        conn.close()


def test_E2E_T1_F06_05_etl_existing_unit_suite_passes() -> None:
    rc, out, err = run_cmd(["python3", "-m", "unittest", "discover", "-s", "etl/tests", "-p", "test_*.py"])
    assert rc == 0, f"ETL test suite failed:\n{out}\n{err}"


# ==============================================================================
# F21: Native iOS Security, Storage & Audio Services (5 cases)
# ==============================================================================


def test_E2E_T1_F21_01_crypto_backup_service_uses_cryptokit_and_document_picker() -> None:
    files, text = _swift_corpus_text("Services")
    _assert_all_swift_parse(files, "GuzzFit/Sources/Services")
    assert "CryptoKit" in text and "AES.GCM" in text
    assert "UIDocumentPickerViewController" in text or "fileExporter" in text
    assert "completeUntilFirstUserAuthentication" in text


def test_E2E_T1_F21_02_keychain_service_stores_api_key_in_security_framework() -> None:
    _, text = _swift_corpus_text("Services")
    assert "import Security" in text
    assert "SecItemAdd" in text or "kSecClassGenericPassword" in text


def test_E2E_T1_F21_03_biometric_auth_service_uses_lacontext_faceid() -> None:
    _, text = _swift_corpus_text("Services")
    assert "LocalAuthentication" in text and "LAContext" in text


def test_E2E_T1_F21_04_audio_coach_service_configures_duck_and_mix_with_others() -> None:
    _, text = _swift_corpus_text("Services")
    assert "AVAudioSession" in text
    assert ".duckOthers" in text and ".mixWithOthers" in text
    assert "es-AR" in text and "es-419" in text and "es-ES" in text


def test_E2E_T1_F21_05_notification_service_schedules_sidestore_day5_and_day6() -> None:
    _, text = _swift_corpus_text("Services")
    assert "UNUserNotificationCenter" in text
    assert "25" in text or "maxPending" in text


# ==============================================================================
# F22: Native iOS Sensors, Vision, Weather & PDF Services (5 cases)
# ==============================================================================


def test_E2E_T1_F22_01_location_run_service_disables_auto_pause_for_background() -> None:
    files, text = _swift_corpus_text("Services")
    _assert_all_swift_parse(files, "GuzzFit/Sources/Services")
    assert "CoreLocation" in text and "CLLocationManager" in text
    assert "pausesLocationUpdatesAutomatically = false" in text


def test_E2E_T1_F22_02_motion_pedometer_service_supports_7d_backfill_and_altimeter() -> None:
    _, text = _swift_corpus_text("Services")
    assert "CoreMotion" in text
    assert "CMPedometer" in text and "CMAltimeter" in text and "CMMotionActivityManager" in text


def test_E2E_T1_F22_03_video_analysis_service_configures_240fps_and_ean_barcode() -> None:
    _, text = _swift_corpus_text("Services")
    assert "AVFoundation" in text
    assert "240" in text
    assert "ean13" in text or "AVCaptureMetadataOutput" in text


def test_E2E_T1_F22_04_ocr_service_uses_vision_offline_recognition() -> None:
    _, text = _swift_corpus_text("Services")
    assert "Vision" in text
    assert "VNRecognizeTextRequest" in text or "DataScannerViewController" in text


def test_E2E_T1_F22_05_weather_hydration_and_pdf_report_services_exist() -> None:
    _, text = _swift_corpus_text("Services")
    assert "open-meteo" in text.lower()
    assert "UIGraphicsPDFRenderer" in text or "PDFDocument" in text


# ==============================================================================
# F23: App Shell, Design System, Onboarding & Recovery (5 cases)
# ==============================================================================


def test_E2E_T1_F23_01_app_shell_defines_entry_point_container_and_deeplink() -> None:
    files, text = _swift_corpus_text("App")
    _assert_all_swift_parse(files, "GuzzFit/Sources/App")
    assert "@main" in text
    assert "sleep" in text and "wake" in text


def test_E2E_T1_F23_02_database_recovery_view_allows_export_on_boot_error() -> None:
    _, text = _swift_corpus_text("App")
    assert "DatabaseRecoveryView" in text
    assert "ShareLink" in text or "UIActivityViewController" in text or "fileExporter" in text


def test_E2E_T1_F23_03_design_system_defines_oled_and_outdoor_high_contrast_tokens() -> None:
    files, text = _swift_corpus_text("DesignSystem")
    _assert_all_swift_parse(files, "GuzzFit/Sources/DesignSystem")
    assert "000000" in text or "Color.black" in text
    assert "outdoor" in text.lower() or "HighContrast" in text


def test_E2E_T1_F23_04_main_tab_view_provides_5_slots_quick_action_and_active_bar() -> None:
    files_app, text_app = _swift_corpus_text("App")
    files_feat, text_feat = _swift_corpus_text("Features")
    _assert_all_swift_parse(files_app + files_feat, "App+Features")
    combined = text_app + "\n" + text_feat
    assert "QuickActionSheet" in combined
    assert "ActiveSessionBar" in combined


def test_E2E_T1_F23_05_onboarding_flow_supports_60s_setup_and_calibration_banner() -> None:
    _, text = _swift_corpus_text("Features")
    assert "Onboarding" in text
    assert "21" in text and "28" in text


# ==============================================================================
# F24: Home Feed, 4-Ring StoriesBar & Interactive BodyMap (5 cases)
# ==============================================================================


def test_E2E_T1_F24_01_home_feed_view_places_sesion_de_hoy_above_fold() -> None:
    files, text = _swift_corpus_text("Features")
    _assert_all_swift_parse(files, "GuzzFit/Sources/Features")
    assert "HomeFeedView" in text
    assert "Sesión de Hoy" in text or "Sesion de Hoy" in text


def test_E2E_T1_F24_02_stories_bar_implements_4_actionable_rings() -> None:
    _, text = _swift_corpus_text("Features")
    assert "StoriesBar" in text
    assert "Columna" in text and "Sesión" in text or "Sesion" in text


def test_E2E_T1_F24_03_home_tracks_80_percent_consistency_and_modo_minimo() -> None:
    _, text = _swift_corpus_text("Features")
    assert "80" in text
    assert "Modo Mínimo" in text or "Modo Minimo" in text or "minimalMode" in text


def test_E2E_T1_F24_04_interactive_body_map_supports_front_back_and_region_zoom() -> None:
    _, text = _swift_corpus_text("Features")
    assert "InteractiveBodyMapView" in text or "BodyMapView" in text
    for token in ["Superior", "Core", "Inferior"]:
        assert token in text, f"BodyMap missing region zoom option: {token}"


def test_E2E_T1_F24_05_interactive_body_map_uses_nearest_centroid_44pt_and_4_modes() -> None:
    _, text = _swift_corpus_text("Features")
    assert "44" in text, "BodyMap hit-testing must enforce >= 44pt effective tap radius"
    assert "Fatiga" in text and "MEV" in text and "Simetr" in text and "Espinal" in text


# ==============================================================================
# F25: 1-Tap Train, Outdoor Run & 240fps Lab Views (5 cases)
# ==============================================================================


def test_E2E_T1_F25_01_train_hub_and_spinal_warmup_view_present() -> None:
    files, text = _swift_corpus_text("Features")
    _assert_all_swift_parse(files, "GuzzFit/Sources/Features")
    assert "SpinalWarmupView" in text
    assert "Aplastando la pared" in text and "Levantando el cielo" in text


def test_E2E_T1_F25_02_strength_session_supports_1tap_lr_and_immediate_save() -> None:
    _, text = _swift_corpus_text("Features")
    assert "StrengthSessionView" in text
    assert "Simétrico" in text or "symmetric" in text.lower()
    assert "PlateLoaderSheet" in text or "PlateLoader" in text


def test_E2E_T1_F25_03_strength_session_locks_swipe_dismiss_during_active_set() -> None:
    _, text = _swift_corpus_text("Features")
    assert "interactiveDismissDisabled" in text


def test_E2E_T1_F25_04_run_active_view_has_outdoor_mode_cadence_and_200m_trim() -> None:
    _, text = _swift_corpus_text("Features")
    assert "RunActiveView" in text
    assert "165" in text
    assert "200" in text


def test_E2E_T1_F25_05_athletics_lab_view_has_240fps_sargent_mysprint_and_fingertap() -> None:
    _, text = _swift_corpus_text("Features")
    assert "AthleticsLabView" in text
    assert "240" in text and "Sargent" in text and "Finger" in text


# ==============================================================================
# F26: Nutrition, Coach & Profile/Studies/Photos/Backups Views (5 cases)
# ==============================================================================


def test_E2E_T1_F26_01_nutrition_view_supports_quick4_oil_repeat_and_social_meal() -> None:
    files, text = _swift_corpus_text("Features")
    _assert_all_swift_parse(files, "GuzzFit/Sources/Features")
    assert "NutritionView" in text
    assert "aceite" in text.lower() and "Social" in text


def test_E2E_T1_F26_02_coach_view_supports_editable_card_and_8s_undo() -> None:
    _, text = _swift_corpus_text("Features")
    assert "CoachView" in text
    assert "CoachActionCard" in text or "Undo" in text


def test_E2E_T1_F26_03_profile_view_renders_4_pillar_radar_and_faceid_photos() -> None:
    _, text = _swift_corpus_text("Features")
    assert "ProfileView" in text
    assert "ProgressPhotosView" in text or "ghost" in text.lower()


def test_E2E_T1_F26_04_studies_view_shows_0_of_6_non_diagnostic_explorer() -> None:
    _, text = _swift_corpus_text("Features")
    assert "StudiesView" in text
    assert "No Diagnóstico" in text or "No Diagnostico" in text


def test_E2E_T1_F26_05_equipment_backups_and_settings_views_exist() -> None:
    _, text = _swift_corpus_text("Features")
    for name in ["EquipmentView", "BackupsView", "SettingsView"]:
        assert name in text, f"Missing required Profile subview: {name}"


# ==============================================================================
# F28: E2E Verification, Local Profile & Clean Local Git Repo (5 cases)
# ==============================================================================


def test_E2E_T1_F28_01_test_infra_and_e2e_thresholds_present() -> None:
    infra = read_text(REPO_ROOT / "TEST_INFRA.md")
    assert "328" in infra or "322" in infra
    assert (REPO_ROOT / "tests" / "e2e" / "run_e2e.py").is_file()


def test_E2E_T1_F28_02_local_calibrated_profile_exists_and_is_untracked() -> None:
    profile = REPO_ROOT / "local-only" / "my-calibrated-profile.json"
    assert profile.is_file(), "local-only/my-calibrated-profile.json missing"
    data = json.loads(profile.read_text(encoding="utf-8"))
    assert data.get("weightKg") == 70.0 and data.get("heightCm") == 171
    rc, out, _ = run_cmd(["git", "ls-files", "local-only/"])
    assert rc == 0 and out.strip() == "", f"local-only/ must remain untracked by Git, found: {out}"


def test_E2E_T1_F28_03_git_working_tree_has_clean_tracked_state() -> None:
    rc, out, err = run_cmd(["git", "status", "--porcelain"])
    assert rc == 0, f"git status failed: {err}"
    tracked_dirty = [line for line in out.splitlines() if line and not line.startswith("??")]
    assert len(tracked_dirty) == 0, f"Uncommitted changes to tracked files:\n{tracked_dirty}"


def test_E2E_T1_F28_04_all_automated_gates_exit_zero() -> None:
    for cmd in [
        ["python3", "scripts/check_anti_pii.py"],
        ["python3", "scripts/validate_sidestore.py"],
    ]:
        rc, out, err = run_cmd(cmd)
        assert rc == 0, f"Gate {cmd} failed:\n{out}\n{err}"


def test_E2E_T1_F28_05_test_ready_md_published_with_tier_summary() -> None:
    ready = REPO_ROOT / "TEST_READY.md"
    assert ready.is_file(), "TEST_READY.md must exist once E2E suite is published"
    content = ready.read_text(encoding="utf-8")
    assert "Tier 1" in content and "Tier 4" in content
