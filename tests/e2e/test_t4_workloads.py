"""Tier 4 (Real-World User & CI Workload Scenarios) Python E2E tests (6 cases)."""

from __future__ import annotations

import json
import sqlite3
import tempfile
from pathlib import Path

from common import (
    REPO_ROOT,
    audit_e2e_zero_pii,
    find_swift_binary,
    find_swift_files,
    read_text,
    run_cmd,
    swift_env,
    swiftc_parse_files,
)


def test_E2E_T4_01_full_sidestore_release_prep_dry_run_workload() -> None:
    """End-to-end CI/SideStore release prep: anti-PII -> validate_sidestore -> ETL build -> source.json update -> re-validate."""
    rc1, o1, e1 = run_cmd(["python3", str(REPO_ROOT / "scripts" / "check_anti_pii.py")])
    assert rc1 == 0, f"Step 1 anti-PII failed:\n{o1}\n{e1}"

    rc2, o2, e2 = run_cmd(["python3", str(REPO_ROOT / "scripts" / "validate_sidestore.py")])
    assert rc2 == 0, f"Step 2 SideStore manifest check failed:\n{o2}\n{e2}"

    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        tmp_db = tmp_path / "axis_foods.db"
        rc3, o3, e3 = run_cmd(["python3", str(REPO_ROOT / "etl" / "build_foods_db.py"), "--from-cache", "--output", str(tmp_db)], timeout=120)
        assert rc3 == 0, f"Step 3 ETL build failed:\n{o3}\n{e3}"

        tmp_ipa = tmp_path / "GuzzFit-1.0.0.ipa"
        tmp_ipa.write_bytes(b"PK\x03\x04SYNTHETIC_IPA_ARCHIVE" + tmp_db.read_bytes()[:1024])
        tmp_src = tmp_path / "source.json"
        rc4, o4, e4 = run_cmd([
            "python3",
            str(REPO_ROOT / "scripts" / "generate_source_json.py"),
            "--ipa", str(tmp_ipa),
            "--version", "1.0.0",
            "--build", "1",
            "--output", str(tmp_src),
        ])
        assert rc4 == 0, f"Step 4 generate_source_json failed:\n{o4}\n{e4}"

        rc5, o5, e5 = run_cmd(["python3", str(REPO_ROOT / "scripts" / "validate_sidestore.py"), "--source-json", str(tmp_src)])
        assert rc5 == 0, f"Step 5 re-validation of generated source.json failed:\n{o5}\n{e5}"


def test_E2E_T4_02_complete_nutritional_etl_to_fts5_query_workload() -> None:
    """End-to-end ETL -> FTS5 search -> raw/cooked -> 3-state NULL -> EAN-779 lookup workload."""
    with tempfile.TemporaryDirectory() as tmp:
        db_path = Path(tmp) / "axis_foods.db"
        rc, out, err = run_cmd(["python3", str(REPO_ROOT / "etl" / "build_foods_db.py"), "--from-cache", "--output", str(db_path)], timeout=120)
        assert rc == 0, f"ETL failed:\n{out}\n{err}"

        conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
        try:
            meta = dict(conn.execute("SELECT key, value FROM meta;").fetchall())
            assert "schema_version" in meta
            # Verify Argentine synonyms & diacritics-insensitive search
            for term in ['"palta"*', '"atun"*', '"fideos"*']:
                hits = conn.execute("SELECT COUNT(*) FROM foods_fts WHERE foods_fts MATCH ?;", (term,)).fetchone()[0]
                assert hits >= 1, f"Expected FTS5 matches for {term}"

            # Verify EAN-779 barcode lookup returns valid macro-checked item
            ean_row = conn.execute(
                "SELECT barcode, name_es, kcal_100g, protein_100g, carbs_100g, fat_100g FROM foods WHERE barcode LIKE '779%' LIMIT 1;"
            ).fetchone()
            assert ean_row is not None and ean_row[0].startswith("779")

            # Verify NULL micronutrients preserved on ARGENFOODS
            null_cnt = conn.execute("SELECT COUNT(*) FROM foods WHERE source='argenfoods' AND vit_d_ug IS NULL;").fetchone()[0]
            assert null_cnt > 300
        finally:
            conn.close()


def test_E2E_T4_03_anti_pii_leak_injection_and_containment_workload() -> None:
    """Simulate accidental leaks of PDF, XLSX, DICOM UID, and affiliate headers, ensuring gate catches and clears each."""
    script = REPO_ROOT / "scripts" / "check_anti_pii.py"
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "clean.swift").write_text("let profile = (age: 17, weightKg: 70.0, heightCm: 171)\n", encoding="utf-8")
        assert run_cmd(["python3", str(script), "--root", str(root)])[0] == 0

        canary_files = [
            (root / "doc.pdf", b"%PDF-1.4\n"),
            (root / "sheet.xlsx", b"PK\x03\x04"),
            (root / "uid.txt", ("study_" + "iuid=1.2." + "840.99999.1").encode("utf-8")),
            (root / "id.json", ("N° Afiliado" + ": 99887766").encode("utf-8")),
        ]
        for path, payload in canary_files:
            path.write_bytes(payload)
            rc_dirty, _, _ = run_cmd(["python3", str(script), "--root", str(root)])
            assert rc_dirty != 0, f"check_anti_pii.py missed injected leak: {path.name}"
            path.unlink()

        assert run_cmd(["python3", str(script), "--root", str(root)])[0] == 0


def test_E2E_T4_04_full_ios_app_and_core_static_integration_workload() -> None:
    """Verify AxisCore unit suite + swiftc -parse over every SwiftUI/Service/App file in GuzzFit."""
    swift_bin = find_swift_binary("swift")
    assert swift_bin is not None
    rc, out, err = run_cmd([swift_bin, "test", "--package-path", str(REPO_ROOT / "Packages" / "AxisCore")], env=swift_env(), timeout=300)
    assert rc == 0, f"AxisCore swift test failed:\n{out}\n{err}"

    app_files = find_swift_files(REPO_ROOT / "GuzzFit" / "Sources")
    assert len(app_files) >= 15, f"Expected >= 15 GuzzFit Swift files, found {len(app_files)}"
    ok, msg = swiftc_parse_files(app_files)
    assert ok, f"swiftc -parse failed:\n{msg}"


def test_E2E_T4_05_full_ux_screen_inventory_and_anti_friction_audit_workload() -> None:
    """Verify every required screen, modal, safety lock, and service hook exists in GuzzFit/Sources."""
    app_files = find_swift_files(REPO_ROOT / "GuzzFit" / "Sources")
    corpus = "\n".join(f.read_text(encoding="utf-8") for f in app_files)
    required_symbols = [
        "MainTabView", "QuickActionSheet", "ActiveSessionBar", "OnboardingFlow",
        "HomeFeedView", "StoriesBar", "InteractiveBodyMapView",
        "TrainHubView", "SpinalWarmupView", "StrengthSessionView", "PlateLoaderSheet",
        "RunActiveView", "AthleticsLabView", "NutritionView", "CoachView",
        "ProfileView", "ProgressPhotosView", "StudiesView", "EquipmentView",
        "BackupsView", "SettingsView", "DatabaseRecoveryView",
        "interactiveDismissDisabled", "notifyOthersOnDeactivation",
    ]
    for sym in required_symbols:
        assert sym in corpus, f"Required UX/app contract symbol missing in GuzzFit/Sources: {sym}"


def test_E2E_T4_06_local_profile_and_clean_local_git_state_workload() -> None:
    """Verify gitignored local calibrated profile, zero remotes, clean tracked tree, and zero E2E PII."""
    profile_path = REPO_ROOT / "local-only" / "my-calibrated-profile.json"
    data = json.loads(read_text(profile_path))
    assert data["weightKg"] == 70.0 and data["heightCm"] == 171
    assert data["plyometricsCleared"] is False and data["sprintsCleared"] is False

    rc_rem, out_rem, _ = run_cmd(["git", "remote", "-v"])
    assert rc_rem == 0 and out_rem.strip() == ""

    rc_ls, out_ls, _ = run_cmd(["git", "ls-files", "local-only/"])
    assert rc_ls == 0 and out_ls.strip() == ""

    assert audit_e2e_zero_pii() == []
