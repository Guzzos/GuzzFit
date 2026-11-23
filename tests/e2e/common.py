"""Shared utilities and opaque-box test helpers for AXIS Fitness E2E suite."""

from __future__ import annotations

import ast
import json
import os
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any

E2E_DIR = Path(__file__).resolve().parent
REPO_ROOT = E2E_DIR.parent.parent
MANIFEST_PATH = E2E_DIR / "manifest.json"
SWIFT_E2E_DIR = E2E_DIR / "swift_e2e"
PREVIEW_HTML_PATH = REPO_ROOT / "preview" / "index.html"
TEST_INFRA_PATH = REPO_ROOT / "TEST_INFRA.md"


def load_manifest() -> dict[str, Any]:
    with MANIFEST_PATH.open("r", encoding="utf-8") as fh:
        return json.load(fh)


def swift_env() -> dict[str, str]:
    """Return environment configured for user-space Swift toolchain & SQLite sysroot if present."""
    env = os.environ.copy()
    home = Path.home()
    candidate_bins = [
        home / ".local" / "swift" / "usr" / "bin",
        home / ".local" / "share" / "swiftly" / "bin",
        home / ".local" / "bin",
    ]
    path_parts = [str(p) for p in candidate_bins if p.is_dir()]
    if env.get("PATH"):
        path_parts.append(env["PATH"])
    env["PATH"] = ":".join(path_parts)

    sysroot = home / ".local" / "swift-sysroot"
    if not sysroot.is_dir():
        sysroot = home / ".local" / "sysroot"
    if sysroot.is_dir():
        inc = sysroot / "usr" / "include"
        lib = sysroot / "usr" / "lib" / "x86_64-linux-gnu"
        lib_fallback = sysroot / "usr" / "lib"
        pkg = lib / "pkgconfig"
        if inc.is_dir():
            env["C_INCLUDE_PATH"] = f"{inc}:{env.get('C_INCLUDE_PATH', '')}".rstrip(":")
        lib_dirs = [str(p) for p in (lib, lib_fallback) if p.is_dir()]
        if lib_dirs:
            env["LIBRARY_PATH"] = ":".join(lib_dirs + ([env["LIBRARY_PATH"]] if env.get("LIBRARY_PATH") else []))
            env["LD_LIBRARY_PATH"] = ":".join(lib_dirs + ([env["LD_LIBRARY_PATH"]] if env.get("LD_LIBRARY_PATH") else []))
        if pkg.is_dir():
            env["PKG_CONFIG_PATH"] = f"{pkg}:{env.get('PKG_CONFIG_PATH', '')}".rstrip(":")
    return env


def find_swift_binary(name: str = "swift") -> str | None:
    env = swift_env()
    return shutil.which(name, path=env.get("PATH"))


def run_cmd(
    cmd: list[str],
    cwd: Path | None = None,
    env: dict[str, str] | None = None,
    timeout: int = 180,
) -> tuple[int, str, str]:
    proc = subprocess.run(
        cmd,
        cwd=str(cwd or REPO_ROOT),
        env=env or os.environ.copy(),
        capture_output=True,
        text=True,
        timeout=timeout,
    )
    return proc.returncode, proc.stdout, proc.stderr


def swiftc_parse_files(files: list[Path]) -> tuple[bool, str]:
    swiftc = find_swift_binary("swiftc")
    if not swiftc:
        return False, "swiftc binary not found in PATH or ~/.local/swift/usr/bin"
    if not files:
        return False, "No Swift files provided for swiftc -parse"
    rc, out, err = run_cmd([swiftc, "-parse", *[str(f) for f in files]], env=swift_env())
    return rc == 0, (out + "\n" + err).strip()


def read_text(path: Path) -> str:
    if not path.is_file():
        raise AssertionError(f"Expected file does not exist: {path}")
    return path.read_text(encoding="utf-8")


def find_swift_files(directory: Path) -> list[Path]:
    if not directory.is_dir():
        return []
    return sorted(p for p in directory.rglob("*.swift") if p.is_file())


def verify_swift_contract_file(
    path: Path,
    required_patterns: list[str],
    forbidden_patterns: list[str] | None = None,
    parse_with_swiftc: bool = True,
) -> None:
    content = read_text(path)
    for pat in required_patterns:
        if not re.search(pat, content, re.MULTILINE | re.DOTALL):
            raise AssertionError(f"{path.relative_to(REPO_ROOT)} missing required contract pattern: {pat!r}")
    if forbidden_patterns:
        for pat in forbidden_patterns:
            if re.search(pat, content, re.MULTILINE):
                raise AssertionError(f"{path.relative_to(REPO_ROOT)} contains forbidden pattern: {pat!r}")
    if parse_with_swiftc:
        ok, msg = swiftc_parse_files([path])
        if not ok:
            raise AssertionError(f"swiftc -parse failed on {path.relative_to(REPO_ROOT)}: {msg}")


def audit_python_test_functions(py_path: Path) -> dict[str, dict[str, Any]]:
    """Inspect a Python E2E file via AST to verify each test function has real assertions and no stub bodies."""
    tree = ast.parse(py_path.read_text(encoding="utf-8"), filename=str(py_path))
    results: dict[str, dict[str, Any]] = {}
    for node in ast.walk(tree):
        if isinstance(node, ast.FunctionDef) and node.name.startswith("test_E2E_"):
            body = node.body
            # Ignore docstring if present
            stmts = body[1:] if (body and isinstance(body[0], ast.Expr) and isinstance(body[0].value, ast.Constant) and isinstance(body[0].value.value, str)) else body
            is_stub = (
                len(stmts) == 0
                or (len(stmts) == 1 and isinstance(stmts[0], ast.Pass))
                or (len(stmts) == 1 and isinstance(stmts[0], ast.Expr) and isinstance(stmts[0].value, ast.Constant) and stmts[0].value.value is Ellipsis)
            )
            has_assert = any(isinstance(sub, (ast.Assert, ast.Raise)) for sub in ast.walk(node))
            if not has_assert:
                for sub in ast.walk(node):
                    if isinstance(sub, ast.Call):
                        fn_name = ""
                        if isinstance(sub.func, ast.Attribute):
                            fn_name = sub.func.attr
                        elif isinstance(sub.func, ast.Name):
                            fn_name = sub.func.id
                        if fn_name.startswith("assert") or fn_name in {
                            "verify_swift_contract_file",
                            "swiftc_parse_files",
                            "check_pii_scan",
                            "run_sidestore_validator",
                        }:
                            has_assert = True
                            break
            results[node.name] = {
                "is_stub": is_stub,
                "has_assert": has_assert,
                "lineno": node.lineno,
            }
    return results


def audit_e2e_zero_pii() -> list[str]:
    """Ensure TEST_INFRA.md and tests/e2e/ contain zero PII/PHI or forbidden binary paths."""
    violations: list[str] = []
    targets = [TEST_INFRA_PATH] + [
        p for p in E2E_DIR.rglob("*")
        if p.is_file() and ".build" not in p.parts and "__pycache__" not in p.parts
    ]
    forbidden_ext = {".pdf", ".xlsx", ".xls", ".ipa"}
    forbidden_regexes = [
        re.compile("/ho" + "me/[a-zA-Z0-9._-]+/Doc" + "uments", re.IGNORECASE),
        re.compile(r"\bD" + r"NI\s*[:=]\s*\d{7,8}\b", re.IGNORECASE),
        re.compile("study_" + "iuid=[0-9.]+", re.IGNORECASE),
    ]
    for path in targets:
        if not path.exists():
            continue
        if path.suffix.lower() in forbidden_ext:
            violations.append(f"Forbidden file type in E2E workspace: {path}")
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        for rx in forbidden_regexes:
            if rx.search(text):
                violations.append(f"PII/forbidden pattern {rx.pattern!r} found in {path}")
    return violations
