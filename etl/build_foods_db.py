#!/usr/bin/env python3
"""
AXIS Fitness — Reproducible Nutritional ETL Pipeline (`etl/build_foods_db.py`).

Sources:
1. ARGENFOODS (UNLu, 2026-03-17 canonical 10 .xls + CarnesAG.xls & PescadosAG.xls enrichment)
2. USDA FoodData Central Foundation Foods (2026-10-29 JSON, Rioplatense curated subset)
3. Open Food Facts Argentina (EAN 779... API v2 sanitized snapshot)

Usage:
    python3 etl/build_foods_db.py --from-cache
    python3 etl/build_foods_db.py --refresh-off
    python3 etl/build_foods_db.py --refresh-all
"""

from __future__ import annotations

import argparse
import datetime as dt
import gzip
import io
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import time
import unicodedata
import zipfile
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
ETL_DIR = Path(__file__).resolve().parent
CACHE_DIR = ETL_DIR / "cache"
RAW_CACHE_DIR = ETL_DIR / "raw_cache"
DEFAULT_OUTPUT = REPO_ROOT / "AXISApp" / "Resources" / "axis_foods.db"

ARGENFOODS_BASE_URL = "https://www.argenfood.unlu.edu.ar/Tablas/Grupo/"
ARGENFOODS_CANONICAL_FILES = [
    ("Carnes.xls", "Carnes y Aves"),
    ("Cereales.xls", "Cereales y Pastas"),
    ("Frutas.xls", "Frutas"),
    ("Grasas.xls", "Grasas y Aceites"),
    ("Huevo.xls", "Huevos"),
    ("Leche.xls", "Lácteos"),
    ("Misc.xls", "Misceláneos"),
    ("Pescados.xls", "Pescados y Mariscos"),
    ("ProdAz.xls", "Productos Azucarados"),
    ("Vegetales.xls", "Vegetales"),
]
ARGENFOODS_ENRICHMENT_FILES = ["CarnesAG.xls", "PescadosAG.xls"]

USDA_FOUNDATION_URL = (
    "https://fdc.nal.usda.gov/fdc-datasets/"
    "FoodData_Central_foundation_food_json_2026-10-29.zip"
)
OFF_SEARCH_URL = "https://search.openfoodfacts.org/search"
OFF_API_URL = "https://world.openfoodfacts.org/api/v2/search"
USER_AGENT = "AXIS-Fitness-ETL/1.0"

ARGENFOODS_CACHE = CACHE_DIR / "argenfoods_sanitized.jsonl.gz"
USDA_CACHE = CACHE_DIR / "usda_curated_sanitized.jsonl.gz"
OFF_CACHE = CACHE_DIR / "off_ar_779_sanitized.jsonl.gz"

SCHEMA_VERSION = "1"

QUALITY_SCORES = {
    "argenfoods": 1.2,
    "usda_curated": 1.1,
    "off_ar": 1.0,
}

MISSING_TOKENS = {"", "...", "-", "tr", "nd", "n/d", "na", "n/a"}


def strip_accents(text: str) -> str:
    decomposed = unicodedata.normalize("NFKD", text)
    return "".join(ch for ch in decomposed if not unicodedata.combining(ch))


def normalize_text(text: str) -> str:
    return re.sub(r"\s+", " ", strip_accents(text).lower()).strip()


def parse_number(value: Any) -> float | None:
    if value is None:
        return None
    if isinstance(value, (int, float)):
        if isinstance(value, bool):
            return None
        f = float(value)
        return None if (f != f) else f  # guard NaN
    raw = str(value).strip()
    if raw.lower() in MISSING_TOKENS:
        return None
    # Handle comma decimals from Spanish spreadsheets
    cleaned = raw.replace(",", ".")
    try:
        f = float(cleaned)
        return None if (f != f) else f
    except ValueError:
        return None


def validate_food_macros(
    kcal: float | None,
    protein: float | None,
    carbs: float | None,
    fat: float | None,
    fiber: float | None = None,
) -> bool:
    """Strict Anti-Garbage Validator (FM-SCI-6B)."""
    if kcal is None or protein is None or carbs is None or fat is None:
        return False
    if not (0.0 < kcal <= 920.0):
        return False
    if not (0.0 <= protein <= 100.0 and 0.0 <= carbs <= 100.0 and 0.0 <= fat <= 100.0):
        return False
    if protein + carbs + fat > 105.0:
        return False
    est_kcal = 4.0 * protein + 4.0 * carbs + 9.0 * fat
    tol = 0.20 if (fiber is not None and fiber >= 8.0) else 0.15
    if abs(kcal - est_kcal) / kcal > tol:
        return False
    return True


DEFAULT_CACHE_BUILT_AT = "2026-11-22T00:00:00Z"


def infer_state(name_es: str, default: str = "unknown") -> str:
    norm = normalize_text(name_es)
    # Check packaged/canned and cured deli markers BEFORE raw/fresco/crudo
    if (
        re.search(r"\b(?:enlatad[oa]s?|envasad[oa]s?|conservas?)\b", norm)
        or re.search(r"\bjamon\s+crudo\b", norm)
        or re.search(r"\bpan\b", norm)
    ):
        return "packaged"
    # Check explicit raw tokens BEFORE cooked tokens like "asado" (cut name: tira de asado)
    if re.search(r"\b(?:crudos?|crudas?|raw)\b", norm):
        return "raw"
    if any(w in norm for w in ("cocido", "cocida", "hervido", "hervida", "asado", "asada", "parrilla", "horno", "frito", "frita", "estofado", "braised", "cooked", "poche")):
        return "cooked"
    if any(w in norm for w in ("fresco", "fresca", "seco", "seca")):
        return "raw"
    if any(w in norm for w in ("mermelada", "dulce de", "galletita", "queso", "yogur", "leche", "mayonesa", "aceite", "margarina", "salchicha", "jamon", "mortadela", "chocolat", "pasta de")):
        return "packaged"
    return default


def load_synonyms_config() -> dict[str, Any]:
    path = ETL_DIR / "synonyms_ar.json"
    with path.open("r", encoding="utf-8") as fh:
        return json.load(fh)


def enrich_synonyms_and_yield(
    rows: list[dict[str, Any]],
    syn_cfg: dict[str, Any],
) -> list[dict[str, Any]]:
    """Populate `synonyms_es` and default `raw_to_cooked_factor` using `synonyms_ar.json`."""
    prepared_rules: list[tuple[int, int, re.Pattern[str], list[str], float | None, set[str] | None, set[str], re.Pattern[str] | None, re.Pattern[str] | None, set[str]]] = []
    for idx, (key, entry) in enumerate(syn_cfg.items()):
        out_syns = [key] + list(entry.get("synonyms", []))
        triggers = list(entry.get("triggers", out_syns))
        norm_triggers = [normalize_text(t) for t in triggers if normalize_text(t)]
        if not norm_triggers:
            continue
        pattern = re.compile(
            r"(?<![a-z0-9])(?:" + "|".join(re.escape(nt) for nt in norm_triggers) + r")(?![a-z0-9])"
        )
        factor = entry.get("raw_to_cooked_factor")
        priority = int(entry.get("priority", 0))
        allowed_cats_raw = entry.get("allowed_categories")
        allowed_cats = {normalize_text(c) for c in allowed_cats_raw} if allowed_cats_raw else None
        excluded_cats = {normalize_text(c) for c in entry.get("excluded_categories", [])}
        exclude_terms = [normalize_text(t) for t in entry.get("exclude_terms", []) if normalize_text(t)]
        exclude_pattern = (
            re.compile(r"(?<![a-z0-9])(?:" + "|".join(re.escape(t) for t in exclude_terms) + r")(?![a-z0-9])")
            if exclude_terms
            else None
        )
        yield_exclude_terms = [normalize_text(t) for t in entry.get("yield_exclude_terms", []) if normalize_text(t)]
        yield_exclude_pattern = (
            re.compile(r"(?<![a-z0-9])(?:" + "|".join(re.escape(t) for t in yield_exclude_terms) + r")(?![a-z0-9])")
            if yield_exclude_terms
            else None
        )
        yield_states = set(entry.get("yield_states") or ("raw", "unknown"))
        prepared_rules.append((
            -priority,
            idx,
            pattern,
            out_syns,
            float(factor) if factor is not None else None,
            allowed_cats,
            excluded_cats,
            exclude_pattern,
            yield_exclude_pattern,
            yield_states,
        ))

    prepared_rules.sort(key=lambda r: (r[0], r[1]))

    for row in rows:
        name_norm = normalize_text(row["name_es"])
        existing_syn = str(row.get("synonyms_es") or "").strip()
        existing_norm = normalize_text(existing_syn)
        searchable = f" {name_norm} {existing_norm} "
        cat_norm = normalize_text(str(row.get("category") or ""))

        matched_syns: list[str] = []
        if existing_syn:
            for part in existing_syn.split(","):
                cleaned = part.strip()
                if cleaned and cleaned not in matched_syns:
                    matched_syns.append(cleaned)

        for _, _, pattern, out_syns, factor, allowed_cats, excluded_cats, exclude_pattern, yield_exclude_pattern, yield_states in prepared_rules:
            if allowed_cats is not None and cat_norm not in allowed_cats:
                continue
            if cat_norm in excluded_cats:
                continue
            if exclude_pattern is not None and exclude_pattern.search(searchable):
                continue
            if pattern.search(searchable):
                for s in out_syns:
                    if s not in matched_syns:
                        matched_syns.append(s)
                if (
                    row.get("raw_to_cooked_factor") is None
                    and factor is not None
                    and row.get("state") in yield_states
                    and row.get("category") not in ("Grasas y Aceites", "Productos Azucarados")
                    and (yield_exclude_pattern is None or not yield_exclude_pattern.search(searchable))
                ):
                    row["raw_to_cooked_factor"] = factor

        row["synonyms_es"] = ", ".join(dict.fromkeys(matched_syns)) if matched_syns else None
    return rows


# ==============================================================================
# 1. ARGENFOODS (.xls via xlrd with LibreOffice + openpyxl fallback)
# ==============================================================================


def _read_xls_sheet_rows(xls_path: Path) -> list[list[Any]]:
    try:
        import xlrd  # type: ignore

        wb = xlrd.open_workbook(str(xls_path))
        sh = wb.sheet_by_index(0)
        return [[sh.cell_value(r, c) for c in range(sh.ncols)] for r in range(sh.nrows)]
    except Exception:
        # LibreOffice headless -> .xlsx -> openpyxl fallback
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run(
                [
                    "libreoffice",
                    "--headless",
                    "--convert-to",
                    "xlsx",
                    "--outdir",
                    tmp,
                    str(xls_path),
                ],
                check=True,
                capture_output=True,
            )
            xlsx_path = Path(tmp) / f"{xls_path.stem}.xlsx"
            import openpyxl  # type: ignore

            wb = openpyxl.load_workbook(str(xlsx_path), data_only=True)
            sh = wb.active
            return [[cell.value for cell in row] for row in sh.iter_rows()]


def _normalize_infoods_tag(raw: Any) -> str:
    if raw is None:
        return ""
    return re.sub(r"\s+", "", str(raw)).upper()


def _parse_argenfoods_canonical_file(xls_path: Path, category: str) -> list[dict[str, Any]]:
    rows = _read_xls_sheet_rows(xls_path)
    if len(rows) < 8:
        return []

    r5 = [str(v or "").strip() for v in rows[4]]
    r6 = [_normalize_infoods_tag(v) for v in rows[5]]
    r7 = [str(v or "").strip() for v in rows[6]]

    col_map: dict[str, int] = {}
    for idx, tag in enumerate(r6):
        if tag == "<ENERC>":
            header_l = r5[idx].lower() if idx < len(r5) else ""
            code = r7[idx] if idx < len(r7) else ""
            if "kcal" in header_l or code.startswith("2*"):
                col_map["ENERC_KCAL"] = idx
            elif "kj" in header_l or code.startswith("26*"):
                col_map["ENERC_KJ"] = idx
        elif tag:
            col_map[tag] = idx

    def cell(row: list[Any], tag: str) -> float | None:
        idx = col_map.get(tag)
        if idx is None or idx >= len(row):
            return None
        return parse_number(row[idx])

    parsed: list[dict[str, Any]] = []
    is_grasas = xls_path.name.lower() == "grasas.xls"

    for row in rows[7:]:
        if not row:
            continue
        nid = parse_number(row[0])
        if nid is None or nid <= 0:
            continue
        food_id = int(round(nid))
        name = re.sub(r"\s+", " ", str(row[1] or "")).strip()
        if not name:
            continue

        kcal = cell(row, "ENERC_KCAL")
        if kcal is None:
            kj = cell(row, "ENERC_KJ")
            if kj is not None and kj > 0:
                kcal = round(kj / 4.184, 1)

        protein = cell(row, "<PROTCNT>")
        fat = cell(row, "<FAT>")
        carbs_tot = cell(row, "<CHOCDF>")
        carbs_avl = cell(row, "<CHOAVLDF>")
        fiber = cell(row, "<FIBTG>")

        if is_grasas:
            # Grasas.xls omits PROTCNT and CHOCDF columns
            if fat is not None and fat >= 50.0:
                protein = 0.0
                carbs = 0.0
            else:
                carbs = None
        else:
            carbs = carbs_tot if carbs_tot is not None else carbs_avl
            # In ARGENFOODS, trace/absent macros (e.g. fat in Batata/Pomelo or carbs in meats/cheeses/butter)
            # are recorded as '...' or ''. Default to 0.0 ONLY if at least one macro is present and
            # the remaining macros explain kcal within strict Atwater tolerance.
            if kcal is not None and any(m is not None for m in (protein, carbs, fat)):
                protein = 0.0 if protein is None else protein
                carbs = 0.0 if carbs is None else carbs
                fat = 0.0 if fat is None else fat

        if not validate_food_macros(kcal, protein, carbs, fat, fiber):
            continue

        item: dict[str, Any] = {
            "external_id": f"argenfoods:{food_id}",
            "argenfoods_num": food_id,
            "barcode": None,
            "source": "argenfoods",
            "name_es": name,
            "brand": None,
            "category": category,
            "synonyms_es": None,
            "state": infer_state(name),
            "raw_to_cooked_factor": None,
            "serving_name": "100 g",
            "serving_grams": 100.0,
            "kcal_100g": round(float(kcal), 2),
            "protein_100g": round(float(protein), 2),
            "carbs_100g": round(float(carbs), 2),
            "fat_100g": round(float(fat), 2),
            "fiber_100g": round(fiber, 2) if fiber is not None else None,
            "sat_fat_100g": cell(row, "<FASAT>"),
            "sodium_mg": cell(row, "<NA>"),
            "potassium_mg": cell(row, "<K>"),
            "calcium_mg": cell(row, "<CA>"),
            "iron_mg": cell(row, "<FE>"),
            "zinc_mg": cell(row, "<ZN>"),
            "phosphorus_mg": cell(row, "<P>"),
            "magnesium_mg": None,
            "vit_c_mg": cell(row, "<VITC>"),
            "vit_d_ug": None,
            "vit_b12_ug": None,
            "folate_ug": None,
            "omega3_g": cell(row, "<FAPUN3>"),
            "cholesterol_mg": cell(row, "<CHOLE>"),
            "quality_score": QUALITY_SCORES["argenfoods"],
        }
        parsed.append(item)
    return parsed


def _apply_argenfoods_enrichment(
    items_by_num: dict[int, dict[str, Any]],
    carnes_ag_path: Path,
    pescados_ag_path: Path,
) -> None:
    if carnes_ag_path.is_file():
        rows = _read_xls_sheet_rows(carnes_ag_path)
        if len(rows) >= 8:
            r6 = [_normalize_infoods_tag(v) for v in rows[5]]
            col = {tag: idx for idx, tag in enumerate(r6) if tag}
            for row in rows[7:]:
                nid = parse_number(row[0]) if row else None
                if nid is None or int(round(nid)) not in items_by_num:
                    continue
                target = items_by_num[int(round(nid))]
                for tag, field in (
                    ("<FASAT>", "sat_fat_100g"),
                    ("<FAPUN3>", "omega3_g"),
                    ("<CHOLE>", "cholesterol_mg"),
                ):
                    idx = col.get(tag)
                    if idx is not None and idx < len(row) and target.get(field) is None:
                        val = parse_number(row[idx])
                        if val is not None:
                            target[field] = round(val, 3)

    if pescados_ag_path.is_file():
        rows = _read_xls_sheet_rows(pescados_ag_path)
        if len(rows) >= 8:
            r6 = [_normalize_infoods_tag(v) for v in rows[5]]
            col = {tag: idx for idx, tag in enumerate(r6) if tag}
            for row in rows[7:]:
                nid = parse_number(row[0]) if row else None
                if nid is None or int(round(nid)) not in items_by_num:
                    continue
                target = items_by_num[int(round(nid))]
                if target.get("omega3_g") is None:
                    omega_parts: list[float] = []
                    for tag in ("<F20D5>", "<F22D6>", "<F18D3>"):
                        idx = col.get(tag)
                        if idx is not None and idx < len(row):
                            val = parse_number(row[idx])
                            if val is not None:
                                omega_parts.append(val)
                    if omega_parts:
                        target["omega3_g"] = round(sum(omega_parts), 3)


def parse_argenfoods_from_raw_cache(raw_dir: Path = RAW_CACHE_DIR) -> list[dict[str, Any]]:
    items_by_num: dict[int, dict[str, Any]] = {}
    for fn, category in ARGENFOODS_CANONICAL_FILES:
        parsed = _parse_argenfoods_canonical_file(raw_dir / fn, category)
        for item in parsed:
            num = item.pop("argenfoods_num")
            items_by_num[num] = item

    _apply_argenfoods_enrichment(
        items_by_num,
        raw_dir / "CarnesAG.xls",
        raw_dir / "PescadosAG.xls",
    )
    return sorted(items_by_num.values(), key=lambda x: x["external_id"])


def fetch_and_parse_argenfoods() -> list[dict[str, Any]]:
    import requests  # type: ignore

    RAW_CACHE_DIR.mkdir(parents=True, exist_ok=True)
    session = requests.Session()
    session.headers.update({"User-Agent": USER_AGENT})

    all_files = [fn for fn, _ in ARGENFOODS_CANONICAL_FILES] + ARGENFOODS_ENRICHMENT_FILES
    for fn in all_files:
        dest = RAW_CACHE_DIR / fn
        url = ARGENFOODS_BASE_URL + fn
        resp = session.get(url, timeout=30)
        resp.raise_for_status()
        dest.write_bytes(resp.content)

    return parse_argenfoods_from_raw_cache(RAW_CACHE_DIR)


# ==============================================================================
# 2. USDA Foundation Foods (Curated Rioplatense Spanish Subset)
# ==============================================================================


def fetch_and_parse_usda() -> list[dict[str, Any]]:
    import requests  # type: ignore

    RAW_CACHE_DIR.mkdir(parents=True, exist_ok=True)
    zip_path = RAW_CACHE_DIR / "usda_foundation.zip"
    if not zip_path.is_file() or zip_path.stat().st_size < 100_000:
        resp = requests.get(
            USDA_FOUNDATION_URL,
            timeout=60,
            headers={"User-Agent": USER_AGENT},
        )
        resp.raise_for_status()
        zip_path.write_bytes(resp.content)

    curated_path = ETL_DIR / "usda_curated_es.json"
    curated_specs = json.loads(curated_path.read_text(encoding="utf-8"))
    spec_by_id = {int(s["fdc_id"]): s for s in curated_specs}

    with zipfile.ZipFile(zip_path) as zf:
        json_name = [n for n in zf.namelist() if n.endswith(".json")][0]
        raw_data = json.loads(zf.read(json_name))

    foundation_foods = raw_data.get("FoundationFoods", [])
    by_fdc: dict[int, dict[str, Any]] = {int(f["fdcId"]): f for f in foundation_foods}

    results: list[dict[str, Any]] = []
    for fdc_id, spec in spec_by_id.items():
        food = by_fdc.get(fdc_id)
        if not food:
            continue

        nutrients: dict[str, float] = {}
        for fn in food.get("foodNutrients", []):
            nut = fn.get("nutrient", {})
            num = str(nut.get("number") or "").strip()
            amount = fn.get("amount")
            if not num or amount is None:
                continue
            unit = str(nut.get("unitName") or "").upper()
            if num == "208" and unit != "KCAL":
                continue
            nutrients[num] = float(amount)

        kcal = nutrients.get("208")
        if kcal is None:
            kcal = nutrients.get("957")
        if kcal is None:
            kcal = nutrients.get("958")

        protein = nutrients.get("203", 0.0)
        fat = nutrients.get("204", 0.0)
        carbs = nutrients.get("205", 0.0)
        fiber = nutrients.get("291")

        if not validate_food_macros(kcal, protein, carbs, fat, fiber):
            continue

        folate = nutrients.get("435") if "435" in nutrients else nutrients.get("417")

        omega3_parts = [nutrients[k] for k in ("621", "629", "631", "851") if k in nutrients]
        omega3 = round(sum(omega3_parts), 3) if omega3_parts else None

        item = {
            "external_id": f"usda:{fdc_id}",
            "barcode": None,
            "source": "usda_curated",
            "name_es": spec["name_es"],
            "brand": None,
            "category": spec["category"],
            "synonyms_es": spec.get("synonyms") or food.get("description", ""),
            "state": spec.get("state", "unknown"),
            "raw_to_cooked_factor": None,
            "serving_name": spec.get("serving_name", "100 g"),
            "serving_grams": float(spec.get("serving_grams", 100.0)),
            "kcal_100g": round(float(kcal), 2),
            "protein_100g": round(float(protein), 2),
            "carbs_100g": round(float(carbs), 2),
            "fat_100g": round(float(fat), 2),
            "fiber_100g": round(fiber, 2) if fiber is not None else None,
            "sat_fat_100g": round(nutrients["606"], 3) if "606" in nutrients else None,
            "sodium_mg": round(nutrients["307"], 2) if "307" in nutrients else None,
            "potassium_mg": round(nutrients["306"], 2) if "306" in nutrients else None,
            "calcium_mg": round(nutrients["301"], 2) if "301" in nutrients else None,
            "iron_mg": round(nutrients["303"], 2) if "303" in nutrients else None,
            "zinc_mg": round(nutrients["309"], 2) if "309" in nutrients else None,
            "phosphorus_mg": round(nutrients["305"], 2) if "305" in nutrients else None,
            "magnesium_mg": round(nutrients["304"], 2) if "304" in nutrients else None,
            "vit_c_mg": round(nutrients["401"], 2) if "401" in nutrients else None,
            "vit_d_ug": round(nutrients["328"], 2) if "328" in nutrients else None,
            "vit_b12_ug": round(nutrients["418"], 2) if "418" in nutrients else None,
            "folate_ug": round(folate, 2) if folate is not None else None,
            "omega3_g": omega3,
            "cholesterol_mg": round(nutrients["601"], 2) if "601" in nutrients else None,
            "quality_score": QUALITY_SCORES["usda_curated"],
        }
        results.append(item)
    return sorted(results, key=lambda x: x["external_id"])


# ==============================================================================
# 3. Open Food Facts Argentina (EAN 779...)
# ==============================================================================


def _parse_serving_grams(serving_size: str | None) -> float | None:
    if not serving_size:
        return None
    m = re.search(r"(\d+(?:[.,]\d+)?)\s*(g|gr|ml)\b", serving_size.lower())
    if not m:
        return None
    val = float(m.group(1).replace(",", "."))
    if 0.5 <= val <= 2000.0:
        return round(val, 1)
    return None


def _extract_off_brand(raw_brands: Any) -> str | None:
    if isinstance(raw_brands, list):
        for b in raw_brands:
            s = str(b).strip()
            if s:
                return s
        return None
    if isinstance(raw_brands, str):
        first = raw_brands.split(",")[0].strip()
        return first or None
    return None


def _extract_off_name(prod: dict[str, Any]) -> str:
    for key in ("product_name_es", "product_name"):
        val = prod.get(key)
        if isinstance(val, dict):
            val = val.get("es") or val.get("en") or next(iter(val.values()), "")
        if isinstance(val, str) and val.strip():
            return re.sub(r"\s+", " ", val).strip()
    return ""


def _extract_off_category(raw_cat: Any) -> str:
    if isinstance(raw_cat, list):
        cat = str(raw_cat[0]).strip() if raw_cat else ""
    else:
        cat = str(raw_cat or "").split(",")[0].strip()
    if cat.startswith("en:") or cat.startswith("es:"):
        cat = cat[3:].replace("-", " ").title()
    return (cat or "Envasados Argentina")[:80]


def fetch_and_parse_off_ar(pages: int = 38, page_size: int = 100) -> list[dict[str, Any]]:
    import requests  # type: ignore

    session = requests.Session()
    session.headers.update({"User-Agent": USER_AGENT})

    seen_barcodes: set[str] = set()
    seen_name_brand: set[tuple[str, str]] = set()
    results: list[dict[str, Any]] = []

    fields = "code,product_name,product_name_es,brands,categories,quantity,serving_size,nutriments"

    for page in range(1, pages + 1):
        products: list[dict[str, Any]] = []
        resp = None
        for attempt in range(4):
            try:
                r = session.get(
                    OFF_SEARCH_URL,
                    params={
                        "q": 'countries_tags:"en:argentina" AND code:779*',
                        "page_size": str(page_size),
                        "page": str(page),
                        "fields": fields,
                    },
                    timeout=20,
                )
                if r.status_code in (429, 500, 502, 503, 504):
                    time.sleep(1.0 * (2**attempt))
                    continue
                r.raise_for_status()
                resp = r
                break
            except requests.RequestException:
                time.sleep(1.0 * (2**attempt))

        if resp is not None:
            payload = resp.json()
            products = payload.get("hits") or payload.get("products") or []
        else:
            # Fallback to API v2
            try:
                r2 = session.get(
                    OFF_API_URL,
                    params={
                        "countries_tags_en": "argentina",
                        "page_size": str(page_size),
                        "page": str(page),
                        "fields": fields,
                    },
                    timeout=20,
                )
                if r2.status_code == 200:
                    products = r2.json().get("products") or []
            except requests.RequestException:
                pass

        if not products:
            if resp is not None:
                break
            print(f"[OFF] Skipping page {page} after retries.", file=sys.stderr)
            continue

        for prod in products:
            code = str(prod.get("code") or "").strip()
            if not re.match(r"^779\d{5,10}$", code):
                continue
            if code in seen_barcodes:
                continue

            name = _extract_off_name(prod)
            if len(name) < 2:
                continue

            brand = _extract_off_brand(prod.get("brands"))
            nb_key = (normalize_text(name), normalize_text(brand or ""))
            if nb_key in seen_name_brand:
                continue

            nut = prod.get("nutriments") or {}
            kcal = parse_number(nut.get("energy-kcal_100g"))
            if kcal is None:
                kj = parse_number(nut.get("energy-kj_100g"))
                if kj is not None and kj > 0:
                    kcal = round(kj / 4.184, 1)

            protein = parse_number(nut.get("proteins_100g"))
            carbs = parse_number(nut.get("carbohydrates_100g"))
            fat = parse_number(nut.get("fat_100g"))
            fiber = parse_number(nut.get("fiber_100g"))

            if not validate_food_macros(kcal, protein, carbs, fat, fiber):
                continue

            sat_fat = parse_number(nut.get("saturated-fat_100g"))
            sodium_g = parse_number(nut.get("sodium_100g"))
            salt_g = parse_number(nut.get("salt_100g"))
            sodium_mg: float | None = None
            if sodium_g is not None and 0.0 <= sodium_g <= 40.0:
                sodium_mg = round(sodium_g * 1000.0, 1)
            elif salt_g is not None and 0.0 <= salt_g <= 100.0:
                sodium_mg = round(salt_g * 400.0, 1)

            category = _extract_off_category(prod.get("categories"))
            serving_raw = str(prod.get("serving_size") or "").strip() or None
            serving_grams = _parse_serving_grams(serving_raw)

            seen_barcodes.add(code)
            seen_name_brand.add(nb_key)

            results.append({
                "external_id": f"off:{code}",
                "barcode": code,
                "source": "off_ar",
                "name_es": name,
                "brand": brand,
                "category": category,
                "synonyms_es": None,
                "state": "packaged",
                "raw_to_cooked_factor": None,
                "serving_name": serving_raw or "100 g",
                "serving_grams": serving_grams or 100.0,
                "kcal_100g": round(float(kcal), 2),
                "protein_100g": round(float(protein), 2),
                "carbs_100g": round(float(carbs), 2),
                "fat_100g": round(float(fat), 2),
                "fiber_100g": round(fiber, 2) if fiber is not None else None,
                "sat_fat_100g": round(sat_fat, 2) if sat_fat is not None else None,
                "sodium_mg": sodium_mg,
                "potassium_mg": None,
                "calcium_mg": None,
                "iron_mg": None,
                "zinc_mg": None,
                "phosphorus_mg": None,
                "magnesium_mg": None,
                "vit_c_mg": None,
                "vit_d_ug": None,
                "vit_b12_ug": None,
                "folate_ug": None,
                "omega3_g": None,
                "cholesterol_mg": None,
                "quality_score": QUALITY_SCORES["off_ar"],
            })

        time.sleep(0.25)

    return sorted(results, key=lambda x: x["external_id"])


# ==============================================================================
# Cache I/O & SQLite Builder (stdlib only for --from-cache!)
# ==============================================================================


def write_jsonl_gz(path: Path, rows: list[dict[str, Any]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as raw_fh:
        with gzip.GzipFile(fileobj=raw_fh, mode="wb", mtime=0) as gz:
            with io.TextIOWrapper(gz, encoding="utf-8") as txt:
                for row in rows:
                    txt.write(json.dumps(row, ensure_ascii=False, sort_keys=True) + "\n")


def read_jsonl_gz(path: Path) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    with gzip.open(path, "rt", encoding="utf-8") as gz:
        for line in gz:
            line = line.strip()
            if line:
                rows.append(json.loads(line))
    return rows


def build_sqlite_database(
    rows: list[dict[str, Any]],
    output_path: Path,
    built_at_utc: str | None = None,
) -> dict[str, int]:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_str = tempfile.mkstemp(prefix="axis_foods_", suffix=".db", dir=str(output_path.parent))
    os.close(fd)
    tmp_path = Path(tmp_str)

    counts = {"argenfoods": 0, "usda_curated": 0, "off_ar": 0}
    try:
        conn = sqlite3.connect(str(tmp_path))
        conn.executescript(
            """
            PRAGMA journal_mode = DELETE;
            PRAGMA synchronous = NORMAL;

            CREATE TABLE meta (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );

            CREATE TABLE foods (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                external_id TEXT UNIQUE NOT NULL,
                barcode TEXT,
                source TEXT NOT NULL,
                name_es TEXT NOT NULL,
                brand TEXT,
                category TEXT,
                synonyms_es TEXT,
                state TEXT NOT NULL DEFAULT 'unknown',
                raw_to_cooked_factor REAL,
                serving_name TEXT,
                serving_grams REAL,
                kcal_100g REAL NOT NULL,
                protein_100g REAL NOT NULL,
                carbs_100g REAL NOT NULL,
                fat_100g REAL NOT NULL,
                fiber_100g REAL,
                sat_fat_100g REAL,
                sodium_mg REAL,
                potassium_mg REAL,
                calcium_mg REAL,
                iron_mg REAL,
                zinc_mg REAL,
                phosphorus_mg REAL,
                magnesium_mg REAL,
                vit_c_mg REAL,
                vit_d_ug REAL,
                vit_b12_ug REAL,
                folate_ug REAL,
                omega3_g REAL,
                cholesterol_mg REAL,
                sugars_100g REAL,
                sugar_class TEXT,
                mono_fat_100g REAL,
                poly_fat_100g REAL,
                quality_score REAL NOT NULL
            );

            CREATE INDEX idx_foods_barcode ON foods(barcode) WHERE barcode IS NOT NULL;
            CREATE INDEX idx_foods_source ON foods(source);

            CREATE VIRTUAL TABLE foods_fts USING fts5(
                name_es,
                brand,
                synonyms_es,
                category,
                content='foods',
                content_rowid='id',
                tokenize='unicode61 remove_diacritics 2'
            );
            """
        )

        insert_sql = """
            INSERT INTO foods (
                external_id, barcode, source, name_es, brand, category, synonyms_es,
                state, raw_to_cooked_factor, serving_name, serving_grams,
                kcal_100g, protein_100g, carbs_100g, fat_100g,
                fiber_100g, sat_fat_100g, sodium_mg, potassium_mg, calcium_mg,
                iron_mg, zinc_mg, phosphorus_mg, magnesium_mg,
                vit_c_mg, vit_d_ug, vit_b12_ug, folate_ug, omega3_g, cholesterol_mg,
                sugars_100g, sugar_class, mono_fat_100g, poly_fat_100g,
                quality_score
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """

        def infer_sugar_class(row: dict[str, Any]) -> str:
            if row.get("sugar_class"):
                return str(row["sugar_class"])
            cat = normalize_text(row.get("category") or "")
            name = normalize_text(row.get("name_es") or "")
            if "fruta" in cat or any(w in name for w in ["banana", "manzana", "naranja", "pera", "durazno", "frutilla", "mandarina", "kiwi", "uva"]):
                return "natural"
            if "azuc" in cat or any(w in name for w in ["gaseosa", "alfajor", "galletita", "caramelo", "dulce", "azucar", "chocolate", "postre", "helado", "jugo"]):
                return "added"
            return "unknown"

        valid_params: list[tuple[Any, ...]] = []
        for row in rows:
            # Final defense-in-depth macro validation even on cached rows
            if not validate_food_macros(
                row.get("kcal_100g"),
                row.get("protein_100g"),
                row.get("carbs_100g"),
                row.get("fat_100g"),
                row.get("fiber_100g"),
            ):
                continue
            src = row["source"]
            counts[src] = counts.get(src, 0) + 1
            valid_params.append((
                row["external_id"],
                row.get("barcode"),
                src,
                row["name_es"],
                row.get("brand"),
                row.get("category"),
                row.get("synonyms_es"),
                row.get("state", "unknown"),
                row.get("raw_to_cooked_factor"),
                row.get("serving_name"),
                row.get("serving_grams"),
                row["kcal_100g"],
                row["protein_100g"],
                row["carbs_100g"],
                row["fat_100g"],
                row.get("fiber_100g"),
                row.get("sat_fat_100g"),
                row.get("sodium_mg"),
                row.get("potassium_mg"),
                row.get("calcium_mg"),
                row.get("iron_mg"),
                row.get("zinc_mg"),
                row.get("phosphorus_mg"),
                row.get("magnesium_mg"),
                row.get("vit_c_mg"),
                row.get("vit_d_ug"),
                row.get("vit_b12_ug"),
                row.get("folate_ug"),
                row.get("omega3_g"),
                row.get("cholesterol_mg"),
                row.get("sugars_100g"),
                infer_sugar_class(row),
                row.get("mono_fat_100g"),
                row.get("poly_fat_100g"),
                row.get("quality_score", 1.0),
            ))

        conn.executemany(insert_sql, valid_params)

        if built_at_utc is not None:
            built_at = built_at_utc
        elif "SOURCE_DATE_EPOCH" in os.environ:
            built_at = dt.datetime.fromtimestamp(
                int(os.environ["SOURCE_DATE_EPOCH"]), tz=dt.timezone.utc
            ).strftime("%Y-%m-%dT%H:%M:%SZ")
        else:
            built_at = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        meta_rows = [
            ("schema_version", SCHEMA_VERSION),
            ("built_at_utc", built_at),
            ("argenfoods_count", str(counts["argenfoods"])),
            ("usda_count", str(counts["usda_curated"])),
            ("off_ar_count", str(counts["off_ar"])),
            ("total_count", str(sum(counts.values()))),
        ]
        conn.executemany("INSERT INTO meta(key, value) VALUES (?, ?)", meta_rows)

        conn.execute("INSERT INTO foods_fts(foods_fts) VALUES('rebuild');")
        conn.execute("ANALYZE;")
        conn.commit()
        conn.execute("PRAGMA journal_mode=DELETE;")
        conn.execute("VACUUM;")
        conn.close()

        shutil.move(str(tmp_path), str(output_path))
    finally:
        if tmp_path.exists():
            tmp_path.unlink(missing_ok=True)

    return counts


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build precompiled axis_foods.db")
    parser.add_argument("--from-cache", action="store_true", help="Build deterministically from etl/cache/*.jsonl.gz")
    parser.add_argument(
        "--refresh-argenfoods-from-raw",
        action="store_true",
        help="Regenerate etl/cache/argenfoods_sanitized.jsonl.gz from etl/raw_cache/*.xls and rebuild DB",
    )
    parser.add_argument("--live", action="store_true", help="Fetch live ARGENFOODS & USDA (and OFF if cache missing)")
    parser.add_argument("--refresh-off", action="store_true", help="Refresh Open Food Facts AR snapshot live")
    parser.add_argument("--refresh-all", action="store_true", help="Refresh ARGENFOODS, USDA, and OFF AR live")
    parser.add_argument("--off-pages", type=int, default=55, help="Number of OFF API pages (page_size=100)")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT, help="Output SQLite DB path")
    args = parser.parse_args(argv)

    caches_ready = ARGENFOODS_CACHE.is_file() and USDA_CACHE.is_file() and OFF_CACHE.is_file()
    built_at_utc: str | None = None

    if args.from_cache:
        if not caches_ready:
            print("ERROR: --from-cache requested but etl/cache/*.jsonl.gz is incomplete.", file=sys.stderr)
            return 1
        argen_rows = read_jsonl_gz(ARGENFOODS_CACHE)
        usda_rows = read_jsonl_gz(USDA_CACHE)
        off_rows = read_jsonl_gz(OFF_CACHE)
        if "SOURCE_DATE_EPOCH" in os.environ:
            built_at_utc = dt.datetime.fromtimestamp(
                int(os.environ["SOURCE_DATE_EPOCH"]), tz=dt.timezone.utc
            ).strftime("%Y-%m-%dT%H:%M:%SZ")
        else:
            built_at_utc = DEFAULT_CACHE_BUILT_AT
    elif args.refresh_argenfoods_from_raw:
        if not (USDA_CACHE.is_file() and OFF_CACHE.is_file()):
            print("ERROR: --refresh-argenfoods-from-raw requires USDA & OFF caches.", file=sys.stderr)
            return 1
        print("[ETL] Re-parsing ARGENFOODS from etl/raw_cache/*.xls...")
        argen_rows = parse_argenfoods_from_raw_cache(RAW_CACHE_DIR)
        write_jsonl_gz(ARGENFOODS_CACHE, argen_rows)
        usda_rows = read_jsonl_gz(USDA_CACHE)
        off_rows = read_jsonl_gz(OFF_CACHE)
        built_at_utc = DEFAULT_CACHE_BUILT_AT
    else:
        do_argen_usda = args.refresh_all or args.live or not (ARGENFOODS_CACHE.is_file() and USDA_CACHE.is_file())
        do_off = args.refresh_all or args.refresh_off or not OFF_CACHE.is_file()

        if do_argen_usda:
            print("[ETL] Fetching & parsing ARGENFOODS 2026-03-17...")
            argen_rows = fetch_and_parse_argenfoods()
            write_jsonl_gz(ARGENFOODS_CACHE, argen_rows)

            print("[ETL] Parsing curated USDA Foundation Foods 2026-10-29...")
            usda_rows = fetch_and_parse_usda()
            write_jsonl_gz(USDA_CACHE, usda_rows)
        else:
            argen_rows = read_jsonl_gz(ARGENFOODS_CACHE)
            usda_rows = read_jsonl_gz(USDA_CACHE)

        if do_off:
            print(f"[ETL] Fetching {args.off_pages} pages from Open Food Facts Argentina...")
            off_rows = fetch_and_parse_off_ar(pages=args.off_pages, page_size=100)
            write_jsonl_gz(OFF_CACHE, off_rows)
        else:
            off_rows = read_jsonl_gz(OFF_CACHE)

    syn_cfg = load_synonyms_config()
    combined = enrich_synonyms_and_yield(argen_rows + usda_rows + off_rows, syn_cfg)
    counts = build_sqlite_database(combined, args.output.resolve(), built_at_utc=built_at_utc)

    size_mb = args.output.stat().st_size / (1024 * 1024)
    print(
        f"[ETL] Built {args.output} ({size_mb:.2f} MB) -> "
        f"argenfoods={counts['argenfoods']}, usda_curated={counts['usda_curated']}, "
        f"off_ar={counts['off_ar']}, total={sum(counts.values())}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
