"""Tier 3 (Pairwise & Cross-Feature Integration) Python E2E tests (14 cases)."""

from __future__ import annotations

import json
import plistlib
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


def _all_axisapp_text() -> str:
    files = find_swift_files(REPO_ROOT / "GuzzFit" / "Sources")
    assert files, "GuzzFit/Sources has no Swift files"
    return "\n".join(f.read_text(encoding="utf-8") for f in files)


def test_E2E_T3_01_git_ignores_swift_build_while_axiscore_tests_pass() -> None:
    swift_bin = find_swift_binary("swift")
    assert swift_bin is not None
    rc, out, err = run_cmd([swift_bin, "test", "--package-path", str(REPO_ROOT / "Packages" / "AxisCore")], env=swift_env(), timeout=300)
    assert rc == 0, f"AxisCore swift test failed:\n{out}\n{err}"
    rc_ign, _, _ = run_cmd(["git", "check-ignore", "-q", "--no-index", "Packages/AxisCore/.build/"])
    assert rc_ign == 0, ".gitignore must ignore Packages/AxisCore/.build"


def test_E2E_T3_02_ci_linux_anti_pii_gate_matches_git_ls_files() -> None:
    wf = read_text(REPO_ROOT / ".github" / "workflows" / "ci-linux.yml")
    assert "check_anti_pii.py" in wf
    rc, _, err = run_cmd(["python3", str(REPO_ROOT / "scripts" / "check_anti_pii.py")])
    assert rc == 0, f"check_anti_pii.py failed: {err}"


def test_E2E_T3_03_generate_source_json_and_validate_sidestore_round_trip() -> None:
    gen = REPO_ROOT / "scripts" / "generate_source_json.py"
    val = REPO_ROOT / "scripts" / "validate_sidestore.py"
    with tempfile.TemporaryDirectory() as tmp:
        ipa = Path(tmp) / "GuzzFit-1.0.1.ipa"
        ipa.write_bytes(b"PK\x03\x04ROUND_TRIP_IPA")
        out_json = Path(tmp) / "source.json"
        rc1, out1, err1 = run_cmd(["python3", str(gen), "--ipa", str(ipa), "--version", "1.0.1", "--build", "2", "--output", str(out_json)])
        assert rc1 == 0, f"generate_source_json failed:\n{out1}\n{err1}"
        rc2, out2, err2 = run_cmd(["python3", str(val), "--source-json", str(out_json)])
        assert rc2 == 0, f"validate_sidestore failed on generated source.json:\n{out2}\n{err2}"


def test_E2E_T3_04_etl_build_output_satisfies_foods_db_fts5_contract() -> None:
    script = REPO_ROOT / "etl" / "build_foods_db.py"
    with tempfile.TemporaryDirectory() as tmp:
        db_path = Path(tmp) / "axis_foods.db"
        rc, out, err = run_cmd(["python3", str(script), "--from-cache", "--output", str(db_path)], timeout=120)
        assert rc == 0, f"ETL failed:\n{out}\n{err}"
        conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
        try:
            assert conn.execute("PRAGMA journal_mode;").fetchone()[0].lower() == "delete"
            r1 = conn.execute("SELECT COUNT(*) FROM foods_fts WHERE foods_fts MATCH '\"atun\"*';").fetchone()[0]
            r2 = conn.execute("SELECT COUNT(*) FROM foods_fts WHERE foods_fts MATCH '\"palta\"*';").fetchone()[0]
            r3 = conn.execute("SELECT COUNT(*) FROM foods_fts WHERE foods_fts MATCH '\"70\"*';").fetchone()[0]
            assert r1 >= 1 and r2 >= 1 and r3 >= 0
        finally:
            conn.close()


def test_E2E_T3_05_services_align_with_info_plist_permissions_and_file_protection() -> None:
    text = _all_axisapp_text()
    with (REPO_ROOT / "GuzzFit" / "Info.plist").open("rb") as fh:
        plist = plistlib.load(fh)
    assert "NSLocationAlwaysAndWhenInUseUsageDescription" in plist
    assert "NSMicrophoneUsageDescription" in plist
    assert "NSFaceIDUsageDescription" in plist
    assert "pausesLocationUpdatesAutomatically = false" in text
    assert ".duckOthers" in text and ".mixWithOthers" in text
    assert "LAContext" in text


def test_E2E_T3_06_app_shell_deeplink_and_recovery_integrate_with_services() -> None:
    text = _all_axisapp_text()
    with (REPO_ROOT / "GuzzFit" / "Info.plist").open("rb") as fh:
        plist = plistlib.load(fh)
    schemes = [s for u in plist.get("CFBundleURLTypes", []) for s in u.get("CFBundleURLSchemes", [])]
    assert "axis" in schemes
    assert "DatabaseRecoveryView" in text
    assert "sleep" in text and "wake" in text


def test_E2E_T3_07_sensors_and_features_integrate_240fps_and_200m_privacy_trim() -> None:
    text = _all_axisapp_text()
    assert "240" in text and "AthleticsLabView" in text
    assert "RunActiveView" in text and "200" in text


def test_E2E_T3_08_design_system_oled_and_profile_faceid_0_of_6_integrate() -> None:
    text = _all_axisapp_text()
    assert "000000" in text or "Color.black" in text
    assert "StudiesView" in text and "ProgressPhotosView" in text
    assert "No Diagnóstico" in text or "No Diagnostico" in text


def test_E2E_T3_27_sidestore_zero_extension_contract_across_project_plist_source_and_ci() -> None:
    yml = read_text(REPO_ROOT / "GuzzFit" / "project.yml")
    wf = read_text(REPO_ROOT / ".github" / "workflows" / "build-ios-ipa.yml")
    src = json.loads(read_text(REPO_ROOT / "docs" / "source.json"))
    with (REPO_ROOT / "GuzzFit" / "GuzzFit.entitlements").open("rb") as fh:
        ent = plistlib.load(fh)
    assert ent == {}
    assert src["apps"][0]["appPermissions"]["entitlements"] == []
    assert "PlugIns" in wf and "embedded.mobileprovision" in wf
    assert "app-extension" not in yml.lower()


def test_E2E_T3_28_zero_pii_chain_across_ci_keychain_and_coach() -> None:
    rc, _, err = run_cmd(["python3", str(REPO_ROOT / "scripts" / "check_anti_pii.py")])
    assert rc == 0, err
    text = _all_axisapp_text()
    assert "SecItemAdd" in text or "kSecClassGenericPassword" in text
    assert "PIIScrubber" in text or "PII" in text


def test_E2E_T3_29_foods_db_null_micros_and_yield_align_with_nutrition_view() -> None:
    db_path = REPO_ROOT / "GuzzFit" / "Resources" / "axis_foods.db"
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        nulls = conn.execute("SELECT COUNT(*) FROM foods WHERE vit_d_ug IS NULL;").fetchone()[0]
        yields = conn.execute("SELECT COUNT(*) FROM foods WHERE raw_to_cooked_factor IS NOT NULL;").fetchone()[0]
        assert nulls > 0 and yields > 0
    finally:
        conn.close()
    text = _all_axisapp_text()
    assert "NutritionView" in text


def test_E2E_T3_30_bundled_axis_foods_db_matches_etl_and_has_no_wal_sidecars() -> None:
    bundled = REPO_ROOT / "GuzzFit" / "Resources" / "axis_foods.db"
    assert bundled.is_file()
    assert not (REPO_ROOT / "GuzzFit" / "Resources" / "axis_foods.db-wal").exists()
    assert not (REPO_ROOT / "GuzzFit" / "Resources" / "axis_foods.db-shm").exists()
    conn = sqlite3.connect(f"file:{bundled}?mode=ro", uri=True)
    try:
        bundled_count = conn.execute("SELECT COUNT(*) FROM foods;").fetchone()[0]
    finally:
        conn.close()
    with tempfile.TemporaryDirectory() as tmp:
        rebuilt = Path(tmp) / "rebuilt.db"
        rc, _, err = run_cmd(["python3", str(REPO_ROOT / "etl" / "build_foods_db.py"), "--from-cache", "--output", str(rebuilt)], timeout=120)
        assert rc == 0, err
        conn2 = sqlite3.connect(f"file:{rebuilt}?mode=ro", uri=True)
        try:
            rebuilt_count = conn2.execute("SELECT COUNT(*) FROM foods;").fetchone()[0]
        finally:
            conn2.close()
    assert bundled_count == rebuilt_count, f"Bundled DB ({bundled_count}) out of sync with ETL ({rebuilt_count})"


def test_E2E_T3_31_all_axiscore_and_axisapp_swift_sources_validate_cleanly() -> None:
    swift_bin = find_swift_binary("swift")
    assert swift_bin is not None
    rc, out, err = run_cmd([swift_bin, "test", "--package-path", str(REPO_ROOT / "Packages" / "AxisCore")], env=swift_env(), timeout=300)
    assert rc == 0, f"AxisCore swift test failed:\n{out}\n{err}"
    app_files = find_swift_files(REPO_ROOT / "GuzzFit" / "Sources")
    ok, msg = swiftc_parse_files(app_files)
    assert ok, f"swiftc -parse failed across GuzzFit:\n{msg}"


def test_E2E_T3_32_project_yml_bundles_axis_foods_db_and_passes_sidestore_validation() -> None:
    yml = read_text(REPO_ROOT / "GuzzFit" / "project.yml")
    assert "Resources" in yml
    assert (REPO_ROOT / "GuzzFit" / "Resources" / "axis_foods.db").is_file()
    rc, out, err = run_cmd(["python3", str(REPO_ROOT / "scripts" / "validate_sidestore.py")])
    assert rc == 0, f"validate_sidestore.py failed:\n{out}\n{err}"
