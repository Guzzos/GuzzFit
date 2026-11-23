#!/usr/bin/env python3
"""Unified 4-Tier Opaque-Box E2E Test Runner for AXIS Fitness.

Usage:
    python3 tests/e2e/run_e2e.py --mode structure --tier all
    python3 tests/e2e/run_e2e.py --mode full --tier all
    python3 tests/e2e/run_e2e.py --mode full --tier 1 --json
"""

from __future__ import annotations

import argparse
import importlib
import json
import py_compile
import re
import sys
import traceback
from collections import defaultdict
from pathlib import Path
from typing import Any

E2E_DIR = Path(__file__).resolve().parent
if str(E2E_DIR) not in sys.path:
    sys.path.insert(0, str(E2E_DIR))

from common import (  # noqa: E402
    REPO_ROOT,
    SWIFT_E2E_DIR,
    TEST_INFRA_PATH,
    audit_e2e_zero_pii,
    audit_python_test_functions,
    find_swift_binary,
    load_manifest,
    run_cmd,
    swift_env,
    swiftc_parse_files,
)

TIER_SWIFT_CLASSES = {
    1: "Tier1CoreTests",
    2: "Tier2BoundaryTests",
    3: "Tier3CrossEngineTests",
    4: "Tier4WorkloadTests",
}

PYTHON_MODULE_BY_FILE = {
    "test_t1_infra_etl.py": "test_t1_infra_etl",
    "test_t2_infra_etl.py": "test_t2_infra_etl",
    "test_t3_integration.py": "test_t3_integration",
    "test_t4_workloads.py": "test_t4_workloads",
}


def _extract_swift_method_bodies(swift_path: Path) -> dict[str, dict[str, Any]]:
    text = swift_path.read_text(encoding="utf-8")
    methods: dict[str, dict[str, Any]] = {}
    pattern = re.compile(r"func\s+(test_E2E_[A-Za-z0-9_]+)\s*\([^)]*\)(?:\s+(?:async\s+)?throws)?\s*\{")
    for m in pattern.finditer(text):
        sym = m.group(1)
        start = m.end()
        depth = 1
        idx = start
        while idx < len(text) and depth > 0:
            ch = text[idx]
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
            idx += 1
        body = text[start : idx - 1]
        has_assert = any(tok in body for tok in ("XCTAssert", "XCTFail", "#expect", "XCTAssertNoThrow", "XCTAssertThrowsError"))
        is_stub = ("XCTSkip" in body) or ("TODO" in body) or (len(body.strip()) == 0)
        methods[sym] = {"has_assert": has_assert, "is_stub": is_stub}
    return methods


def run_structure_validation(selected_tiers: set[int]) -> tuple[bool, dict[str, Any]]:
    errors: list[str] = []

    if not TEST_INFRA_PATH.is_file():
        errors.append("Missing TEST_INFRA.md at repository root")

    pii_violations = audit_e2e_zero_pii()
    errors.extend(pii_violations)

    manifest = load_manifest()
    cases: list[dict[str, Any]] = manifest.get("cases", [])
    thresholds = manifest.get("thresholds", {})

    # Global threshold checks across all 4 tiers
    t_counts = defaultdict(int)
    f_t1 = defaultdict(int)
    f_t2 = defaultdict(int)
    seen_ids: set[str] = set()
    for c in cases:
        cid = c["id"]
        if cid in seen_ids:
            errors.append(f"Duplicate manifest case ID: {cid}")
        seen_ids.add(cid)
        t = int(c["tier"])
        t_counts[t] += 1
        if t == 1:
            f_t1[c["feature"]] += 1
        elif t == 2:
            f_t2[c["feature"]] += 1

    if t_counts[1] < thresholds.get("tier1_min", 140):
        errors.append(f"Tier 1 count {t_counts[1]} < minimum {thresholds.get('tier1_min', 140)}")
    if t_counts[2] < thresholds.get("tier2_min", 140):
        errors.append(f"Tier 2 count {t_counts[2]} < minimum {thresholds.get('tier2_min', 140)}")
    if t_counts[3] < thresholds.get("tier3_min", 28):
        errors.append(f"Tier 3 count {t_counts[3]} < minimum {thresholds.get('tier3_min', 28)}")
    if t_counts[4] < thresholds.get("tier4_min", 14):
        errors.append(f"Tier 4 count {t_counts[4]} < minimum {thresholds.get('tier4_min', 14)}")
    if len(cases) < thresholds.get("total_min", 322):
        errors.append(f"Total cases {len(cases)} < minimum {thresholds.get('total_min', 322)}")

    for i in range(1, 29):
        fid = f"F{i:02d}"
        if f_t1[fid] < thresholds.get("per_feature_min", 5):
            errors.append(f"Tier 1 feature {fid} has {f_t1[fid]} < 5 cases")
        if f_t2[fid] < thresholds.get("per_feature_min", 5):
            errors.append(f"Tier 2 feature {fid} has {f_t2[fid]} < 5 cases")

    # Python AST + py_compile audit
    py_audited: dict[str, dict[str, Any]] = {}
    for fname in PYTHON_MODULE_BY_FILE:
        py_path = E2E_DIR / fname
        if not py_path.is_file():
            errors.append(f"Missing Python E2E file: {fname}")
            continue
        try:
            py_compile.compile(str(py_path), doraise=True)
        except py_compile.PyCompileError as exc:
            errors.append(f"Python syntax error in {fname}: {exc}")
            continue
        py_audited.update(audit_python_test_functions(py_path))

    for fname in ["common.py", "run_e2e.py"]:
        try:
            py_compile.compile(str(E2E_DIR / fname), doraise=True)
        except py_compile.PyCompileError as exc:
            errors.append(f"Python syntax error in {fname}: {exc}")

    # Node syntax + structure audit
    mjs_path = E2E_DIR / "preview_dom_e2e.mjs"
    rc_chk, _, err_chk = run_cmd(["node", "--check", str(mjs_path)])
    if rc_chk != 0:
        errors.append(f"Node syntax error in preview_dom_e2e.mjs: {err_chk}")
    rc_node, out_node, err_node = run_cmd(["node", str(mjs_path), "--mode", "structure", "--json"])
    node_implemented: set[str] = set()
    if rc_node != 0:
        errors.append(f"preview_dom_e2e.mjs --mode structure failed: {err_node}")
    else:
        ndata = json.loads(out_node)
        for nc in ndata.get("cases", []):
            if nc.get("implemented"):
                node_implemented.add(nc["id"])

    # Swift package + method body audit (+ swiftc -parse when Swift is present)
    swift_pkg = SWIFT_E2E_DIR / "Package.swift"
    if not swift_pkg.is_file():
        errors.append("Missing tests/e2e/swift_e2e/Package.swift")
    swift_tests_dir = SWIFT_E2E_DIR / "Tests" / "AxisE2ETests"
    swift_files = sorted(swift_tests_dir.glob("*.swift")) if swift_tests_dir.is_dir() else []
    swift_audited: dict[str, dict[str, Any]] = {}
    for sf in swift_files:
        swift_audited.update(_extract_swift_method_bodies(sf))
    if swift_files and find_swift_binary("swiftc"):
        ok_parse, parse_msg = swiftc_parse_files(swift_files)
        if not ok_parse:
            errors.append(f"swiftc -parse failed on swift_e2e tests:\n{parse_msg}")

    # Verify every manifest case maps to a genuine non-stub test implementation
    tier_results: dict[int, dict[str, int]] = {t: {"total": 0, "passed": 0, "failed": 0} for t in sorted(selected_tiers)}
    for c in cases:
        t = int(c["tier"])
        if t not in selected_tiers:
            continue
        tier_results[t]["total"] += 1
        backend = c["backend"]
        sym = c["symbol"]
        cid = c["id"]
        ok = False
        if backend == "python":
            info = py_audited.get(sym)
            if info and not info["is_stub"] and info["has_assert"]:
                ok = True
            else:
                errors.append(f"Python test {cid} ({sym}) missing or stubbed")
        elif backend == "node":
            if sym in node_implemented:
                ok = True
            else:
                errors.append(f"Node test {cid} ({sym}) missing or stubbed")
        elif backend == "swift":
            info = swift_audited.get(sym)
            if info and not info["is_stub"] and info["has_assert"]:
                ok = True
            else:
                errors.append(f"Swift test {cid} ({sym}) missing or stubbed")
        else:
            errors.append(f"Unknown backend {backend} for {cid}")

        if ok:
            tier_results[t]["passed"] += 1
        else:
            tier_results[t]["failed"] += 1

    return len(errors) == 0, {
        "mode": "structure",
        "tiers": tier_results,
        "total_manifest_cases": len(cases),
        "errors": errors,
    }


def _run_python_cases(cases: list[dict[str, Any]]) -> list[dict[str, Any]]:
    modules: dict[str, Any] = {}
    results: list[dict[str, Any]] = []
    for c in cases:
        mod_name = PYTHON_MODULE_BY_FILE[c["file"]]
        if mod_name not in modules:
            modules[mod_name] = importlib.import_module(mod_name)
        fn = getattr(modules[mod_name], c["symbol"])
        try:
            fn()
            results.append({"id": c["id"], "tier": c["tier"], "backend": "python", "status": "pass", "error": None})
        except Exception as exc:
            tb = traceback.format_exc(limit=3)
            results.append({"id": c["id"], "tier": c["tier"], "backend": "python", "status": "fail", "error": f"{exc}\n{tb}"})
    return results


def _run_node_cases(selected_tiers: set[int], cases: list[dict[str, Any]]) -> list[dict[str, Any]]:
    tier_arg = "all" if len(selected_tiers) == 4 else str(next(iter(selected_tiers)))
    rc, out, err = run_cmd(["node", str(E2E_DIR / "preview_dom_e2e.mjs"), "--mode", "full", "--tier", tier_arg, "--json"])
    parsed_by_id: dict[str, dict[str, Any]] = {}
    if out.strip():
        try:
            data = json.loads(out)
            for r in data.get("results", []):
                parsed_by_id[r["id"]] = r
        except json.JSONDecodeError:
            pass
    results: list[dict[str, Any]] = []
    for c in cases:
        r = parsed_by_id.get(c["id"])
        if r:
            results.append({
                "id": c["id"],
                "tier": c["tier"],
                "backend": "node",
                "status": r["status"],
                "error": r.get("error"),
            })
        else:
            results.append({
                "id": c["id"],
                "tier": c["tier"],
                "backend": "node",
                "status": "fail",
                "error": f"Node runner did not report case (rc={rc}): {err}",
            })
    return results


def _run_swift_cases(selected_tiers: set[int], cases: list[dict[str, Any]]) -> list[dict[str, Any]]:
    swift_bin = find_swift_binary("swift")
    if not swift_bin:
        return [
            {"id": c["id"], "tier": c["tier"], "backend": "swift", "status": "fail", "error": "swift binary not found"}
            for c in cases
        ]

    cmd = [swift_bin, "test", "--package-path", str(SWIFT_E2E_DIR)]
    if len(selected_tiers) == 1:
        t = next(iter(selected_tiers))
        cmd.extend(["--filter", TIER_SWIFT_CLASSES[t]])

    rc, out, err = run_cmd(cmd, env=swift_env(), timeout=420)
    combined = out + "\n" + err

    # Parse XCTest output (handles both Linux `Class.test_...` and macOS `-[Target.Class test_...]`)
    # Also supports swift-testing format `Test test_...() passed`
    statuses: dict[str, str] = {}
    rx_xctest = re.compile(r"Test Case '.*?(test_E2E_[A-Za-z0-9_]+)(?:\(\))?' (passed|failed)")
    for m in rx_xctest.finditer(combined):
        sym, st = m.group(1), m.group(2)
        statuses[sym] = "pass" if st == "passed" else "fail"

    rx_swift_testing = re.compile(r"Test (test_E2E_[A-Za-z0-9_]+)\(\) (passed|failed)")
    for m in rx_swift_testing.finditer(combined):
        sym, st = m.group(1), m.group(2)
        statuses[sym] = "pass" if st == "passed" else "fail"

    results: list[dict[str, Any]] = []
    for c in cases:
        sym = c["symbol"]
        st = statuses.get(sym)
        if st == "pass" and rc == 0:
            results.append({"id": c["id"], "tier": c["tier"], "backend": "swift", "status": "pass", "error": None})
        elif st == "pass":
            results.append({"id": c["id"], "tier": c["tier"], "backend": "swift", "status": "pass", "error": None})
        elif st == "fail":
            results.append({"id": c["id"], "tier": c["tier"], "backend": "swift", "status": "fail", "error": f"Swift XCTest failed for {sym}"})
        else:
            snippet = "\n".join(combined.splitlines()[-25:])
            results.append({
                "id": c["id"],
                "tier": c["tier"],
                "backend": "swift",
                "status": "fail",
                "error": f"Swift case {sym} did not execute (rc={rc}). Tail:\n{snippet}",
            })
    return results


def run_full_execution(selected_tiers: set[int]) -> tuple[bool, dict[str, Any]]:
    struct_ok, struct_report = run_structure_validation(selected_tiers)
    if not struct_ok:
        return False, {"mode": "full", "structure_failed": True, **struct_report}

    manifest = load_manifest()
    selected_cases = [c for c in manifest["cases"] if int(c["tier"]) in selected_tiers]

    py_cases = [c for c in selected_cases if c["backend"] == "python"]
    node_cases = [c for c in selected_cases if c["backend"] == "node"]
    swift_cases = [c for c in selected_cases if c["backend"] == "swift"]

    all_results: list[dict[str, Any]] = []
    if py_cases:
        all_results.extend(_run_python_cases(py_cases))
    if node_cases:
        all_results.extend(_run_node_cases(selected_tiers, node_cases))
    if swift_cases:
        all_results.extend(_run_swift_cases(selected_tiers, swift_cases))

    tier_summary: dict[int, dict[str, int]] = {t: {"total": 0, "passed": 0, "failed": 0} for t in sorted(selected_tiers)}
    failures: list[dict[str, Any]] = []
    for r in all_results:
        t = int(r["tier"])
        tier_summary[t]["total"] += 1
        if r["status"] == "pass":
            tier_summary[t]["passed"] += 1
        else:
            tier_summary[t]["failed"] += 1
            failures.append(r)

    return len(failures) == 0, {
        "mode": "full",
        "tiers": tier_summary,
        "total_executed": len(all_results),
        "total_passed": sum(v["passed"] for v in tier_summary.values()),
        "total_failed": len(failures),
        "failures": failures,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="AXIS Fitness 4-Tier Opaque-Box E2E Test Runner")
    parser.add_argument("--tier", choices=["1", "2", "3", "4", "all"], default="all")
    parser.add_argument("--mode", choices=["structure", "full"], default="full")
    parser.add_argument("--json", action="store_true", help="Emit JSON summary")
    args = parser.parse_args(argv)

    selected_tiers = {1, 2, 3, 4} if args.tier == "all" else {int(args.tier)}

    if args.mode == "structure":
        ok, report = run_structure_validation(selected_tiers)
    else:
        ok, report = run_full_execution(selected_tiers)

    if args.json:
        print(json.dumps(report, indent=2))
    else:
        print(f"=== AXIS E2E Runner (mode={report['mode']}, tier={args.tier}) ===")
        for t, counts in sorted(report["tiers"].items()):
            print(f"  Tier {t}: {counts['passed']}/{counts['total']} passed ({counts['failed']} failed)")
        if report["mode"] == "structure":
            print(f"  Manifest Total: {report['total_manifest_cases']} cases")
            for err in report.get("errors", []):
                print(f"  [ERROR] {err}")
        else:
            print(f"  Total: {report['total_passed']}/{report['total_executed']} passed ({report['total_failed']} failed)")
            for fail in report.get("failures", [])[:20]:
                print(f"  [FAIL] {fail['id']} ({fail['backend']}): {fail['error']}")
        print(f"Result: {'PASS' if ok else 'FAIL'}")

    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
