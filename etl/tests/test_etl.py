import json
import sqlite3
import subprocess
import sys
import time
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
ETL_DIR = REPO_ROOT / "etl"
SCRIPT = ETL_DIR / "build_foods_db.py"
PROD_DB = REPO_ROOT / "AXISApp" / "Resources" / "axis_foods.db"

sys.path.insert(0, str(ETL_DIR))
import build_foods_db as etl  # noqa: E402


def _sanitize_fts_query(raw: str) -> str:
    import re
    import unicodedata

    norm = unicodedata.normalize("NFC", raw)
    cleaned = "".join(ch if ch.isalnum() else " " for ch in norm)
    reserved = {"AND", "OR", "NOT", "NEAR"}
    tokens = [t for t in cleaned.split() if t.upper() not in reserved]
    return " ".join(f'"{t}"*' for t in tokens)


def test_synonyms_ar_contains_rioplatense_pairs_and_yields() -> None:
    data = json.loads((ETL_DIR / "synonyms_ar.json").read_text(encoding="utf-8"))
    assert len(data) >= 25
    assert "aguacate" in data["palta"]["synonyms"]
    assert "plátano" in data["banana"]["synonyms"]
    assert "patata" in data["papa"]["synonyms"]
    assert "boniato" in data["batata"]["synonyms"]
    assert data["arroz"]["raw_to_cooked_factor"] == pytest.approx(2.8)
    assert data["fideos"]["raw_to_cooked_factor"] == pytest.approx(2.3)
    assert data["pollo"]["raw_to_cooked_factor"] == pytest.approx(0.75)
    assert data["carne vacuna"]["raw_to_cooked_factor"] == pytest.approx(0.72)


def test_anti_garbage_validator_enforces_atwater_and_bounds() -> None:
    # Valid chicken breast
    assert etl.validate_food_macros(120.0, 23.0, 0.0, 2.6)
    # Valid oil
    assert etl.validate_food_macros(900.0, 0.0, 0.0, 100.0)
    # High-fiber tolerance (<= 0.20)
    # 4*10 + 4*40 + 9*2 = 218 vs 250 -> 12.8% ok; 260 -> 16.15% allowed only if fiber >= 8
    assert etl.validate_food_macros(260.0, 10.0, 40.0, 2.0, fiber=10.0)
    assert not etl.validate_food_macros(260.0, 10.0, 40.0, 2.0, fiber=2.0)
    # Impossible > 920 kcal or P+C+F > 105 or zero/negative kcal
    assert not etl.validate_food_macros(0.0, 0.0, 0.0, 0.0)
    assert not etl.validate_food_macros(950.0, 0.0, 0.0, 100.0)
    assert not etl.validate_food_macros(400.0, 50.0, 50.0, 10.0)  # sum = 110 > 105


def test_infoods_tag_normalization_and_missing_tokens() -> None:
    assert etl._normalize_infoods_tag("<CHOCDF >") == "<CHOCDF>"
    assert etl._normalize_infoods_tag(" <water> ") == "<WATER>"
    assert etl.parse_number("...") is None
    assert etl.parse_number("") is None
    assert etl.parse_number(None) is None
    assert etl.parse_number("12,5") == pytest.approx(12.5)


def test_from_cache_builds_fast_valid_sqlite_db(tmp_path: Path) -> None:
    out_db = tmp_path / "axis_foods_test.db"
    t0 = time.monotonic()
    proc = subprocess.run(
        [sys.executable, str(SCRIPT), "--from-cache", "--output", str(out_db)],
        capture_output=True,
        text=True,
        check=False,
    )
    elapsed = time.monotonic() - t0
    assert proc.returncode == 0, f"ETL failed:\n{proc.stdout}\n{proc.stderr}"
    assert elapsed < 5.0, f"--from-cache took too long: {elapsed:.2f}s"
    assert out_db.is_file() and out_db.stat().st_size > 100_000

    conn = sqlite3.connect(f"file:{out_db}?mode=ro", uri=True)
    try:
        jm = conn.execute("PRAGMA journal_mode;").fetchone()[0]
        assert jm.lower() == "delete"

        counts = dict(conn.execute("SELECT source, COUNT(*) FROM foods GROUP BY source;").fetchall())
        assert counts["argenfoods"] >= 400
        assert counts["usda_curated"] >= 100
        assert counts["off_ar"] >= 500

        # Untested ARGENFOODS nutrients remain SQL NULL
        null_vitd = conn.execute(
            "SELECT COUNT(*) FROM foods WHERE source='argenfoods' AND vit_d_ug IS NULL;"
        ).fetchone()[0]
        assert null_vitd == counts["argenfoods"]

        # USDA fills Vit D / B12 / Magnesium
        usda_enriched = conn.execute(
            "SELECT COUNT(*) FROM foods WHERE source='usda_curated' AND (vit_d_ug IS NOT NULL OR vit_b12_ug IS NOT NULL OR magnesium_mg IS NOT NULL);"
        ).fetchone()[0]
        assert usda_enriched >= 60

        # Duplicate <ENERC> never stores kJ as kcal in Grasas
        oils = conn.execute(
            "SELECT name_es, kcal_100g FROM foods WHERE source='argenfoods' AND fat_100g >= 95;"
        ).fetchall()
        assert len(oils) >= 10
        for name, kcal in oils:
            assert 850 <= kcal <= 920, f"Unexpected kcal={kcal} for {name}"

        # FTS5 diacritics & synonyms
        assert len(conn.execute("SELECT name_es FROM foods_fts WHERE foods_fts MATCH ?;", (_sanitize_fts_query("atun"),)).fetchall()) >= 1
        assert len(conn.execute("SELECT name_es FROM foods_fts WHERE foods_fts MATCH ?;", (_sanitize_fts_query("palta"),)).fetchall()) >= 1
        assert len(conn.execute("SELECT name_es FROM foods_fts WHERE foods_fts MATCH ?;", (_sanitize_fts_query("aguacate"),)).fetchall()) >= 1

        # Punctuation sanitization never triggers FTS5 syntax error
        for adv in ["coca-cola", "70%", "OR NOT AND * : ()"]:
            q = _sanitize_fts_query(adv)
            if q:
                conn.execute("SELECT name_es FROM foods_fts WHERE foods_fts MATCH ? LIMIT 5;", (q,)).fetchall()
    finally:
        conn.close()


def test_production_axis_foods_db_matches_cache_build(tmp_path: Path) -> None:
    import hashlib

    assert PROD_DB.is_file(), "AXISApp/Resources/axis_foods.db must exist"
    rebuilt1 = tmp_path / "rebuilt1.db"
    rebuilt2 = tmp_path / "rebuilt2.db"
    subprocess.run(
        [sys.executable, str(SCRIPT), "--from-cache", "--output", str(rebuilt1)],
        check=True,
        capture_output=True,
    )
    subprocess.run(
        [sys.executable, str(SCRIPT), "--from-cache", "--output", str(rebuilt2)],
        check=True,
        capture_output=True,
    )

    h_prod = hashlib.sha256(PROD_DB.read_bytes()).hexdigest()
    h1 = hashlib.sha256(rebuilt1.read_bytes()).hexdigest()
    h2 = hashlib.sha256(rebuilt2.read_bytes()).hexdigest()
    assert h1 == h2, "Two --from-cache builds must produce byte-identical SHA-256 hashes"
    assert h_prod == h1, "Production axis_foods.db must match --from-cache build byte-for-byte"


def test_infer_state_edge_cases() -> None:
    assert etl.infer_state("Arveja, semilla, fresca, enlatada") == "packaged"
    assert etl.infer_state("Durazno, pulpa, envasado al natural") == "packaged"
    assert etl.infer_state("Vacuno, en conserva, enlatado") == "packaged"
    assert etl.infer_state("Cerdo, jamón crudo") == "packaged"
    assert etl.infer_state("Huevo de gallina, poché") == "cooked"
    assert etl.infer_state("Arveja, semilla, fresca, cruda") == "raw"
    assert etl.infer_state("Paleta, cruda") == "raw"


def test_yield_factors_and_states_regression() -> None:
    conn = sqlite3.connect(f"file:{PROD_DB}?mode=ro", uri=True)
    try:
        rows = {
            eid: (state, factor, syn)
            for eid, state, factor, syn in conn.execute(
                """
                SELECT external_id, state, raw_to_cooked_factor, synonyms_es
                FROM foods
                WHERE external_id IN (
                    'argenfoods:14', 'argenfoods:15', 'argenfoods:17',
                    'argenfoods:54', 'argenfoods:56', 'argenfoods:57', 'argenfoods:58',
                    'argenfoods:164', 'argenfoods:184', 'argenfoods:204', 'argenfoods:207',
                    'argenfoods:211', 'argenfoods:215', 'argenfoods:219', 'argenfoods:221',
                    'argenfoods:226', 'argenfoods:235', 'argenfoods:247', 'argenfoods:255',
                    'argenfoods:349',
                    'usda:2514747', 'usda:2515380', 'usda:2262072', 'usda:321358',
                    'usda:2646175', 'usda:2684443', 'usda:334194'
                )
                """
            ).fetchall()
        }

        assert rows["argenfoods:14"][1] == pytest.approx(3.5)
        assert rows["argenfoods:15"][1] == pytest.approx(3.5)
        assert rows["argenfoods:17"][0] == "packaged"
        assert rows["argenfoods:17"][1] is None

        # Fresh & canned peas do not get dry-legume 2.2x rehydration factor, while dry peas keep 2.2x
        assert rows["argenfoods:54"][0] == "raw"
        assert rows["argenfoods:54"][1] is None
        assert "guisante" in (rows["argenfoods:54"][2] or "").lower()
        assert rows["argenfoods:56"][0] == "packaged"
        assert rows["argenfoods:56"][1] is None
        assert "guisante" in (rows["argenfoods:56"][2] or "").lower()
        assert rows["argenfoods:57"][0] == "raw"
        assert rows["argenfoods:57"][1] == pytest.approx(2.2)
        assert rows["argenfoods:58"][0] == "raw"
        assert rows["argenfoods:58"][1] == pytest.approx(2.2)

        assert rows["argenfoods:164"][1] == pytest.approx(0.80)
        assert rows["argenfoods:184"][1] == pytest.approx(0.80)
        assert rows["argenfoods:211"][1] is None
        assert rows["argenfoods:215"][0] == "packaged"
        assert rows["argenfoods:215"][1] is None
        assert rows["argenfoods:219"][0] == "raw"
        assert rows["argenfoods:219"][1] is None
        assert rows["argenfoods:235"][1] is None
        assert rows["argenfoods:221"][1] == pytest.approx(0.75)
        assert rows["argenfoods:226"][0] == "raw"
        assert rows["argenfoods:226"][1] == pytest.approx(0.72)
        assert rows["argenfoods:247"][0] == "raw"
        assert rows["argenfoods:247"][1] == pytest.approx(0.72)
        assert rows["argenfoods:255"][0] == "raw"
        assert rows["argenfoods:255"][1] == pytest.approx(0.72)
        assert rows["argenfoods:349"][0] == "cooked"
        assert rows["argenfoods:349"][1] is None

        assert rows["usda:2514747"][1] == pytest.approx(0.75)
        assert rows["usda:2515380"][1] is None
        assert rows["usda:2646175"][1] == pytest.approx(0.72)
        assert rows["usda:2684443"][0] == "raw"
        assert rows["usda:2684443"][1] == pytest.approx(0.80)
        assert "pescado" in (rows["usda:2684443"][2] or "").lower()

        # No soda/gaseosa/cola synonyms on shrimp/prawns tail meat
        for eid in ("argenfoods:204", "argenfoods:207"):
            assert rows[eid][0] == "raw"
            assert rows[eid][1] == pytest.approx(0.80)
            syn_low = (rows[eid][2] or "").lower()
            for bad_tok in ("gaseosa", "refresco", "soda", "cola", "bebida carbonatada"):
                assert bad_tok not in syn_low, f"Unexpected {bad_tok!r} in {eid}: {syn_low}"

        # No pasta synonyms on anchovy paste, liver paste, peanut butter, or hummus
        for eid in ("argenfoods:211", "argenfoods:235", "usda:2262072", "usda:321358"):
            syn_low = (rows[eid][2] or "").lower()
            for bad_tok in ("tallarines", "ravioles", "ñoquis", "fideos"):
                assert bad_tok not in syn_low, f"Unexpected {bad_tok!r} in {eid}: {syn_low}"

        # All raw fish/shellfish across all sources (ARGENFOODS + USDA) have 0.80 yield
        bad_fish = conn.execute(
            """
            SELECT external_id, raw_to_cooked_factor
            FROM foods
            WHERE category IN ('Pescados y Mariscos', 'Seafood', 'Productos del mar')
              AND state='raw'
              AND (raw_to_cooked_factor IS NULL OR ABS(raw_to_cooked_factor - 0.80) > 1e-6)
            """
        ).fetchall()
        assert bad_fish == [], f"Raw fish/shellfish missing 0.80 yield: {bad_fish}"

        # No single-word stopword tokens in comma-split synonyms_es
        for eid, syn in conn.execute("SELECT external_id, synonyms_es FROM foods WHERE synonyms_es IS NOT NULL"):
            tokens = [t.strip().lower() for t in syn.split(",")]
            for sw in ("de", "en", "agua"):
                assert sw not in tokens, f"Stopword token {sw!r} in {eid}: {syn}"
    finally:
        conn.close()


def test_fts5_search_precision_and_bidirectional_dialects() -> None:
    conn = sqlite3.connect(f"file:{PROD_DB}?mode=ro", uri=True)
    try:
        # "atun" top hit is genuine tuna and excludes unrelated species
        tuna_hits = conn.execute(
            """
            SELECT foods.external_id, foods.name_es
            FROM foods JOIN foods_fts ON foods.id = foods_fts.rowid
            WHERE foods_fts MATCH ?
            ORDER BY (bm25(foods_fts, 4.0, 1.5, 3.0, 0.5) * foods.quality_score) ASC, foods.id ASC
            LIMIT 10
            """,
            (_sanitize_fts_query("atun"),),
        ).fetchall()
        assert len(tuna_hits) >= 3
        assert "atún" in tuna_hits[0][1].lower() or "atun" in tuna_hits[0][1].lower()
        for eid, name in tuna_hits:
            low = name.lower()
            assert not any(sp in low for sp in ("caballa", "merluza", "salmón", "salmon", "bacalao")), (
                f"Cross-species hit {eid} ({name}) returned for 'atun'"
            )

        # "tallarines" excludes anchovy paste, liver paste, peanut butter, hummus
        pasta_hits = conn.execute(
            """
            SELECT foods.external_id, foods.name_es
            FROM foods JOIN foods_fts ON foods.id = foods_fts.rowid
            WHERE foods_fts MATCH ?
            ORDER BY (bm25(foods_fts, 4.0, 1.5, 3.0, 0.5) * foods.quality_score) ASC, foods.id ASC
            LIMIT 20
            """,
            (_sanitize_fts_query("tallarines"),),
        ).fetchall()
        pasta_ids = {eid for eid, _ in pasta_hits}
        assert pasta_ids.isdisjoint({"argenfoods:211", "argenfoods:235", "usda:2262072", "usda:321358"})

        # "bife" excludes chicken, turkey, and fish/shellfish
        bife_hits = conn.execute(
            """
            SELECT foods.external_id, foods.category, foods.name_es
            FROM foods JOIN foods_fts ON foods.id = foods_fts.rowid
            WHERE foods_fts MATCH ?
            """,
            (_sanitize_fts_query("bife"),),
        ).fetchall()
        assert len(bife_hits) >= 5
        for eid, cat, name in bife_hits:
            low = name.lower()
            assert cat != "Pescados y Mariscos", f"Fish hit {eid} ({name}) returned for 'bife'"
            assert not any(w in low for w in ("pollo", "pavo", "merluza", "caballa")), (
                f"Non-beef hit {eid} ({name}) returned for 'bife'"
            )

        # "refresco" and "gaseosa" exclude shrimp/prawns tail meat
        for term in ("refresco", "gaseosa"):
            soda_hits = conn.execute(
                """
                SELECT foods.external_id, foods.category, foods.name_es
                FROM foods JOIN foods_fts ON foods.id = foods_fts.rowid
                WHERE foods_fts MATCH ?
                ORDER BY (bm25(foods_fts, 4.0, 1.5, 3.0, 0.5) * foods.quality_score) ASC, foods.id ASC
                LIMIT 20
                """,
                (_sanitize_fts_query(term),),
            ).fetchall()
            assert len(soda_hits) >= 3
            soda_ids = {eid for eid, _, _ in soda_hits}
            assert soda_ids.isdisjoint({"argenfoods:204", "argenfoods:207"})
            for eid, cat, name in soda_hits:
                assert cat not in ("Pescados y Mariscos", "Carnes y Aves"), (
                    f"Non-beverage hit {eid} ({cat}: {name}) returned for {term!r}"
                )

        # Bidirectional Rioplatense dialect pairs
        for a, b in [("palta", "aguacate"), ("banana", "platano"), ("papa", "patata"), ("batata", "boniato"), ("choclo", "maiz")]:
            ids_a = {
                r[0]
                for r in conn.execute(
                    "SELECT rowid FROM foods_fts WHERE foods_fts MATCH ? LIMIT 20;",
                    (_sanitize_fts_query(a),),
                ).fetchall()
            }
            ids_b = {
                r[0]
                for r in conn.execute(
                    "SELECT rowid FROM foods_fts WHERE foods_fts MATCH ? LIMIT 20;",
                    (_sanitize_fts_query(b),),
                ).fetchall()
            }
            assert ids_a & ids_b, f"Expected bidirectional overlap between {a!r} and {b!r}"
    finally:
        conn.close()

