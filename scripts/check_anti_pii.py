#!/usr/bin/env python3
"""
Anti-PII / Anti-PHI Repository Gate for AXIS Fitness.

Scans all Git-tracked and non-ignored files for:
1. Forbidden extensions (.pdf, .xlsx, .xls, .xlsm, .doc, .docx) or forbidden paths (local-only/).
2. Structural PHI/PII patterns (DICOM UIDs, study UID params, local home paths, DNI/affiliate headers).
3. SHA-256 hashes of normalized (lowercased, NFKD accent-stripped, punctuation-stripped)
   sensitive tokens — storing zero plaintext PII inside this public script.

Usage:
    python3 scripts/check_anti_pii.py
    python3 scripts/check_anti_pii.py --self-test
"""

from __future__ import annotations

import argparse
import hashlib
import os
import re
import subprocess
import sys
import unicodedata
from pathlib import Path
from typing import Iterable, Sequence

# SHA-256 digests of normalized sensitive tokens (both space-joined and compact forms).
# Zero plaintext PII is stored here.
FORBIDDEN_TOKEN_HASHES: frozenset[str] = frozenset({
    "1942ce051d094c5280f8426fc42085183a4d2a655821d39cfd16224151215bb2",
    "c2124911466d6832ddebe3e3a22d8820de045f0dcd17fab0a93110913e3fa849",
    "fc35810fdcc995b86460a9ab9d666e258e3d70e07423891ef1aaac7ed672abfe",
    "c07c1933b574f2ae85ae60f4db0268321c4710f45bb14b2a0ec89c910be464b0",
    "518f3731ffc3f92b1f27c4a6121fc27281401a7eebfc03effe4fc441333d763c",
    "cd9724dc442ba59d30a4bf6bcf4b5fee2a2239448cc2d846958621e846bdc65c",
    "e288161ed0390ec009cbd0c5a900288f29dd3fa9dd393522ed336dfb9110858f",
    "8837911b16c24a32103e2622794e4ceb10b1e904eb1a92555a0e48e0fd77115d",
    "e95bbc89df65352524dc8635e4bee837587b49d7d77f96fff32eca53e753d3c4",
    "0bd7e68b3cf8411f3060d355397bc19268be873f79fecf18a38b64ab337eb3f7",
    "7fd5d7a1dd0b7c8b7863edb64e4317cf9fbde8e4a838aaf8453b001652455112",
    "b38ec4c8c7f83a1a7d78882ff245289aec0ae0931296c851a3378e6a039775a9",
    "eb80d06414c73d8d706215da74716e5a8935630711494c5503cbb99265d3d922",
    "ac0034bb020f0b0f54e161224a2ddfda77737bc08bd007e47b2477cadd819d8a",
    "43238a94dfd8012bc6e003ef072fd2bedeaad39b614a9b6d5f39b68ef6138426",
    "440f8b3190a38178a283be70fadedb7863a6a7cfcc2b5d2366f4a1fcc9ce65f3",
    "e8a30c9c91fcd4ac3acc054d8965afc4de12e4f20b9e90a691bb9b11c30cd37f",
    "b5b0e2699ae35c1ba182079becdd133cfd06edb0bd6ef1c46dfefaf6e79e71fb",
    "27129cd454f8ba7e2efdb4c2228536851544291dd30be609a0eccf3decbe3cc5",
    "a849ab6b0946f03c69b8ab039f8ac4320df1e799963630110fa940d365a14d4e",
    "dcfae16ab7c6970b08d8b7b20a1c156948caf946f95e1b913ac1c1fe359dcef0",
    "6d429e04b5dfa3f0fea80b826e7e7ed033ada4df16a9240d217f7179ad58930d",
    "dfa4c3f40a0a1a1720b7e553b03d69d0456f20071abca45ca24fb9d22c39301f",
    "d798d252b2a2040c2af95a2e11b9c7ca22592b5627bd4752cb3ffe506c2909a0",
    "b52ad17d34547fa643418f66b8f2eb856f441b826bf8ff574ebb29c35fdc313b",
    "651bb16192888c9f021581d56c4a34f9d348082b1571fc5438836abba4f9a866",
    "f8880c4ef14bed8eef508b646b4eef93ff617010c918c0d14ef5ff9790fbe836",
    "45f6ef45867c1be280b2dfdc187e9a564a09fa2e4249f1130daf06d03b9ce716",
    "b3a6b8bf800473b65ee533088e729fa6002c0c302cac6f29dca09a3b0493de84",
    "29a366c8349f12b2560812888091eaaf165e051deafdd215e55866e6cb56a8ec",
    "0bf30624b6b9f126e8ad06e0d8c1442b72ada4a4a9c7573f888075ddfd6cee7d",
    "73d60c3a9d175e2979d46619710a404654e3e57d4c6fe09734bf12fe5f7b0742",
    "3663dc5fce6966af31f5fc434eba4b83ada3222e27b49ba3601970ffe0515122",
    "bc07b73800f29ec64961a075e8d5b6d30b043129debb1b36e997882468a12f83",
    "695691ba12e5944c511c10b17cce5f56db8610fa801bd108bb5045492762e77e",
    "a2b8cbe162e7b044ffcc2f1b59a8f1f9022ecc128f9add41efb7ffb8f67ec0fc",
    "8039f3785324e263d5632d5a4c79c127b51d75d6c0d5fb4bdf02ad76a6e89681",
    "3f30e812f2e7ee999a477e9f63389f5b05da9132789c7da46efa2afcb9b95e46",
    "f643d793fc368f78702505d475573d3649f903dbaa979dd71ce14083e0c2091b",
    "4de549b5afb70723b3e653500d65f6a9a409dd29a22c2253b6a62aa998222377",
    "ac39ea36cdcf6144f88d349d81553e7dbb6e6e4c60322e86ef07f94d417cbfb8",
    "e7662c10e716e5b81f2701b1c7e1d4b250d7894fa5df1a572d73e28cfa354ea4",
    "753632ca3afa2bdc267736228bc519cafe0950df5ec9639372c1d2cecdc4c487",
    "df32a89b10fa953c8bec6c0d52b70a4859f877ab0de50749e1ef6279148e9c5a",
    "7e596f597ba0a7eed9e44ff6813dd7dbfceea5acf401dcf9ac4971a43a22de1b",
    "26487ca2a9f4c3ab8dbc766c10098f0dcbe7f76ca38ab49196483c5fb2541e87",
    "dd74cfb2ed91a6203758d1191cc700f12b77a7b073bdf0c832f0738c7957b347",
    "b61acda4906f80afdccc358e475986ea594663e3ec7caaf4c1f32987ff0b0329",
    "a728eb4767485fa607d0b50c9cc8749203fe20f722f351685b1bfb773729fcec",
    "53996fa2f0a503e6c5aa6384b0d58d1add390464c36d209da31ec16bfac7b51f",
    "a3be62515566a3ebd2328d9f5ca1acb45e921adda8234f5d2136cdf5084a1283",
    "535a5996450cfa2bf99ba8d42897de83742156e94486cbe1cf032ded9415a3cb",
    "ca8bba93afc83c4b9c77e94de6774924fe97e5aefe559c7c3629f2e2fc487629",
    "68e88b53d012bdfd8d315c6b5c70d0d940df966bf60de6813e6a6699fe9cc6e8",
    "c26b901e094b373761ed09e207bfce18ad15cd546abdf49843831c979fe2bb1a",
    "49b8597234fa6411f19f8503cd4a640c6c3718b4ed73128902b43dfa55abd384",
    "94f6a1cff68bead7cf924e65da4767e0ff6f390d27cd6ca96a59a1d352103dce",
    "d162c38297f56e6c239d82db289686f10cce1c02759fe7096806913d897c38ca",
    "68ad76958c343148cdc14845c796b02587c7d40358918921f0747987e1fa2e26",
    "33dea0a8f8fcd6dd920416e0f9ebc26a00ddcd6680f522ef44c4bd73711f7f99",
    "d765d50a65c6ca38fdc6feaa3173b4ed6d63ea27406d0c9698faee05f71287e4",
    "bf22d9da6f5c144c9df4e5f3a9b74f77c06412ad117e4ad6532dffa00b3f98fb",
    "7fd77ce7633f92c5a8849153164c86dc3f2ed9a9666c0e709d7ffa10fcdd1724",
    "049b437b536f2b56a04e6d48768ddbfea8150fd1b6d3264a1b09c37a0eb56c6d",
    "983fed6e78bb08a11be1a2262e5c10f992fb2e74551953202f25c5f61eec978a",
    "9ff30f1ff990c392e23033e74496bc2091bc700dc325602395ae5e778623ab48",
    "7249f45e5cef3d0698c884303e49d868135a38c4d91c23f0ffde54afe78a022f",
    "8360cf898c2200b94bfaad945c26c9423fdde1c2d8217881da21e64a5b6d0c01",
    "bc1ed4e80b220d5fea7576c85a596d10101df7dbf2a2061a72510e56e9e44c79",
    "0eb4ed99ac01e8039cf7b7b607b8e4f6564fb5777eefcf6b3976fe6d0d78a7d9",
    "67757a8133fa0c0e5890079012497fcea20f8e55265347e0ca95b216c09a4321",
    "fceb98499a6fb5824612cb09b714e655bfb675f5727ca289a03503b4caf4b188",
    "a67b9e78fa4c88f1813579e4cd9bef20c3b527e2f16dfbf61c19edcf281b9439",
    "741ceaf5ad0fab8689fe735834f04de847c761b1ac8a8a5b143cb30efb1e8aca",
    "0be4be30ceb52416340e67343dbdf6a8defc51ab26d06e5c6aeb775627077419",
    "576a5a94824ce7015e53627f5a33cf47571a3f77728e208017d8d798b4ee4a70",
    "766ef453c8d05f4d30947c4170f20ef5d8e124d3005a11477117f56cb9497c2f",
    "710be2876c10ce3f334a78fd5f8e9cc2d6ab443f25207c44c52c3ffdf9544708",
    "6924c437aaf90148bb425ce4cda2ec9810e413c4626290b657f05c9bf5043d86",
    "57f3c82eecf3028153c98034e35e90b26869320351bcbc69b28d38f43dbf709a",
    "4256b51bc38fa872cfb875f5d8657622074f7a885a88c871b83778a40f737ea0",
    "340b15fd597c097eb39220621eeb37b116270e90635797d732febdc59942a25b",
    "10ec82970ccf61df76c44ca20cb5f0a8f42a9c1a81c775c424f176f4296c302f",
    "a2b982e3030fb1e9a98b09fc8a5e2bd3a6a8eaf47ea26b54377d7e624b4ee890",
    "2db265761e8c7f17c16dc508982274fb7b57014edd40d6c50a275e957b44a4e2",
    "cb71ba74a5a26addea0225f20e9ced17eefce18d4837b93ca3d3fda12a66068b",
    "4ab13cd45c64ccafa3a306288fde2591b93214d966d44d441b1d9224618b3547",
})

FORBIDDEN_EXTENSIONS: frozenset[str] = frozenset({
    ".pdf", ".xlsx", ".xls", ".xlsm", ".doc", ".docx",
})

FORBIDDEN_PATH_PREFIXES: tuple[str, ...] = (
    "local-only/",
    ".agents/",
)

STRUCTURAL_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("study_iuid parameter", re.compile(r"study_iuid\s*=", re.IGNORECASE)),
    ("DICOM UID", re.compile(r"\b(?:1\.(?:2\.840|2\.156|3\.12|3\.76)|2\.16\.840)\.\d+(?:\.\d+){2,}\b")),
    ("Local Linux home path", re.compile(r"/home/[a-zA-Z0-9._-]+(?:/|$|\s|[\"'`])")),
    ("Local macOS home path", re.compile(r"/Users/[a-zA-Z0-9._-]+(?:/|$|\s|[\"'`])")),
    ("Medical admission header", re.compile(r"(?:N[°º]?\s*Admisi[oó]n|N[°º]?\s*Afiliado)\s*[:\-]\s*\d{4,}", re.IGNORECASE)),
    ("DNI pattern", re.compile(r"\bD\.?\s*N\.?\s*I\.?\s*[:#\-]?\s*\d{1,2}\.?\d{3}\.?\d{3}\b", re.IGNORECASE)),
    ("CUIL/CUIT pattern", re.compile(r"\bC\.?U\.?I\.?[LT]\.?\s*[:#\-]?\s*\d{2}-?\d{7,8}-?\d\b", re.IGNORECASE)),
)

TEXT_EXTENSIONS: frozenset[str] = frozenset({
    ".swift", ".py", ".md", ".yml", ".yaml", ".json", ".plist", ".entitlements",
    ".html", ".js", ".css", ".txt", ".sh", ".csv", ".xml", ".gitignore",
})

SKIP_BINARY_EXTENSIONS: frozenset[str] = frozenset({
    ".png", ".jpg", ".jpeg", ".webp", ".db", ".sqlite", ".gz", ".zip", ".ico",
})

SKIP_WALK_DIRS: frozenset[str] = frozenset({
    ".git", ".agents", "local-only", ".venv", ".build", "build", "DerivedData", "__pycache__",
})

MAX_WINDOW_WORDS = 6


def normalize_text(raw: str) -> str:
    decomposed = unicodedata.normalize("NFKD", raw)
    stripped = "".join(ch for ch in decomposed if not unicodedata.combining(ch))
    lowered = stripped.lower()
    return re.sub(r"[^a-z0-9]+", " ", lowered).strip()


def sha256_hex(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def check_path_rules(
    rel_path: str,
    forbidden_hashes: frozenset[str] = FORBIDDEN_TOKEN_HASHES,
) -> list[str]:
    issues: list[str] = []
    posix_path = rel_path.replace("\\", "/")
    for prefix in FORBIDDEN_PATH_PREFIXES:
        bare_prefix = prefix.rstrip("/")
        if posix_path == bare_prefix or posix_path.startswith(prefix) or f"/{prefix}" in posix_path:
            issues.append(f"Forbidden path prefix ({prefix}): {rel_path}")
    ext = Path(posix_path).suffix.lower()
    if ext in FORBIDDEN_EXTENSIONS:
        issues.append(f"Forbidden file extension ({ext}): {rel_path}")
    issues.extend(scan_text(posix_path, f"path:{rel_path}", forbidden_hashes=forbidden_hashes))
    return issues


def scan_text(
    text: str,
    source_label: str,
    forbidden_hashes: frozenset[str] = FORBIDDEN_TOKEN_HASHES,
) -> list[str]:
    issues: list[str] = []

    for lineno, line in enumerate(text.splitlines(), start=1):
        for label, pattern in STRUCTURAL_PATTERNS:
            if pattern.search(line):
                issues.append(f"{source_label}:{lineno}: Structural PII/PHI match ({label})")

    words = normalize_text(text).split()
    n_words = len(words)
    for i in range(n_words):
        for k in range(1, min(MAX_WINDOW_WORDS, n_words - i) + 1):
            span = words[i : i + k]
            spaced = " ".join(span)
            compact = "".join(span)
            if len(spaced) >= 4 and sha256_hex(spaced) in forbidden_hashes:
                issues.append(
                    f"{source_label}: Hashed PII token match (digest={sha256_hex(spaced)[:12]}...)"
                )
            elif len(compact) >= 4 and compact != spaced and sha256_hex(compact) in forbidden_hashes:
                issues.append(
                    f"{source_label}: Hashed compact PII token match (digest={sha256_hex(compact)[:12]}...)"
                )
    return issues


def is_scannable_text_file(path: Path) -> bool:
    if path.suffix.lower() in SKIP_BINARY_EXTENSIONS:
        return False
    try:
        chunk = path.read_bytes()[:4096]
    except OSError:
        return False
    return b"\x00" not in chunk


def read_text_with_fallback(path: Path) -> str | None:
    if path.suffix.lower() in SKIP_BINARY_EXTENSIONS:
        return None
    try:
        raw = path.read_bytes()
    except OSError:
        return None
    if b"\x00" in raw[:4096]:
        return None
    try:
        return raw.decode("utf-8", errors="strict")
    except UnicodeDecodeError:
        return raw.decode("latin-1", errors="replace")


def _walk_non_ignored(root_dir: Path, base_root: Path) -> list[str]:
    collected: list[str] = []
    for root, dirs, files in os.walk(root_dir):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_WALK_DIRS)
        for fname in sorted(files):
            full = Path(root) / fname
            collected.append(full.relative_to(base_root).as_posix())
    return collected


def discover_repo_files(repo_root: Path, sub_rel: str | None = None) -> list[str]:
    if (repo_root / ".git").exists():
        cmd = ["git", "-C", str(repo_root), "ls-files", "-z", "--cached", "--others", "--exclude-standard"]
        if sub_rel is not None and sub_rel not in {"", "."}:
            cmd.extend(["--", sub_rel])
        proc = subprocess.run(cmd, capture_output=True, check=True)
        raw_items = proc.stdout.split(b"\x00")
        return [item.decode("utf-8", errors="replace") for item in raw_items if item]

    start_dir = repo_root if sub_rel is None or sub_rel in {"", "."} else (repo_root / sub_rel)
    return _walk_non_ignored(start_dir, repo_root)


def _normalize_rel_arg(repo_root: Path, raw_arg: str) -> tuple[str, Path]:
    candidate = Path(raw_arg)
    if candidate.is_absolute():
        resolved = candidate.resolve()
        try:
            rel_path = resolved.relative_to(repo_root.resolve()).as_posix()
        except ValueError:
            rel_path = resolved.as_posix()
        return rel_path, resolved
    cleaned = raw_arg.replace("\\", "/")
    while cleaned.startswith("./"):
        cleaned = cleaned[2:]
    cleaned = cleaned.rstrip("/") or "."
    return cleaned, (repo_root / cleaned)


def run_scan(repo_root: Path, files: Sequence[str] | None = None) -> list[str]:
    issues: list[str] = []
    resolved_root = repo_root.resolve()
    target_files: list[str] = []
    seen_targets: set[str] = set()

    if files is None:
        for rel_path in discover_repo_files(resolved_root):
            if rel_path not in seen_targets:
                seen_targets.add(rel_path)
                target_files.append(rel_path)
    else:
        for raw_arg in files:
            rel_arg, full_path = _normalize_rel_arg(resolved_root, raw_arg)
            if full_path.is_dir():
                if rel_arg not in {"", "."}:
                    issues.extend(check_path_rules(rel_arg))
                try:
                    full_path.resolve().relative_to(resolved_root)
                    inside_root = True
                except ValueError:
                    inside_root = False
                if inside_root:
                    expanded = discover_repo_files(resolved_root, rel_arg)
                else:
                    expanded = [
                        str((full_path / sub).resolve())
                        for sub in _walk_non_ignored(full_path, full_path)
                    ]
                for rel_child in expanded:
                    if rel_child not in seen_targets:
                        seen_targets.add(rel_child)
                        target_files.append(rel_child)
            else:
                if rel_arg not in seen_targets:
                    seen_targets.add(rel_arg)
                    target_files.append(rel_arg)

    for rel_path in target_files:
        issues.extend(check_path_rules(rel_path))
        p = Path(rel_path)
        full_path = p if p.is_absolute() else (resolved_root / rel_path)
        if not full_path.is_file():
            continue
        content = read_text_with_fallback(full_path)
        if content is None:
            continue
        issues.extend(scan_text(content, rel_path))
    return issues


def run_self_test() -> int:
    """Verify detector catches synthetic PII/PHI and allows clean content."""
    import tempfile

    synthetic_token = "synthetic patient alpha"
    six_word_token = "synthetic six word clinical token alpha"
    synthetic_hashes = frozenset({
        sha256_hex(normalize_text(synthetic_token)),
        sha256_hex(normalize_text(synthetic_token).replace(" ", "")),
        sha256_hex(normalize_text(six_word_token)),
        sha256_hex(normalize_text(six_word_token).replace(" ", "")),
    })

    # 1. Synthetic hashed tokens (including 6-word window) must fail
    hits_1 = scan_text(
        "Record belongs to Synthetic-Patient Alpha (test).",
        "synthetic_1.txt",
        forbidden_hashes=synthetic_hashes,
    )
    if not hits_1:
        print("SELF-TEST FAIL: Hashed synthetic token was NOT detected.", file=sys.stderr)
        return 1

    hits_1b = scan_text(
        "Header: Synthetic Six Word Clinical Token Alpha.",
        "synthetic_1b.txt",
        forbidden_hashes=synthetic_hashes,
    )
    if not hits_1b:
        print("SELF-TEST FAIL: 6-word hashed token was NOT detected.", file=sys.stderr)
        return 1

    # 2. Structural DICOM UIDs (8-seg 1.2.840, 6-seg 1.2.156, Siemens 1.3.12, 2.16.840) & study_iuid
    synthetic_uid = "1.2." + "840.99999.1.2.3.4.5"
    synthetic_param = "study_" + "iuid="
    hits_2 = scan_text(f"https://example.invalid/?{synthetic_param}{synthetic_uid}", "synthetic_2.txt")
    if len(hits_2) < 2:
        print("SELF-TEST FAIL: Structural study_iuid/DICOM UID was NOT detected.", file=sys.stderr)
        return 1

    for label, uid in [
        ("6-segment 1.2.156", "1.2." + "156.99999.100.200"),
        ("Siemens 1.3.12", "1.3." + "12.2.1107.5.2.30.26401.20260605.1"),
        ("HL7/DICOM 2.16.840", "2.16." + "840.1.113883.1.2.3"),
    ]:
        if not scan_text(f"uid = {uid}\n", f"uid_{label}.txt"):
            print(f"SELF-TEST FAIL: {label} DICOM UID was NOT detected.", file=sys.stderr)
            return 1

    # 3. DNI / D.N.I. / CUIL / CUIT structural regexes must fail
    for label, snippet in [
        ("DNI colon", "Paciente " + "DN" + "I: 45.123.456\n"),
        ("D.N.I. plain", "D." + "N.I. 38123456\n"),
        ("CUIL", "CU" + "IL: 20-38123456-7\n"),
        ("CUIT", "CU" + "IT 27381234561\n"),
    ]:
        if not scan_text(snippet, f"id_{label}.txt"):
            print(f"SELF-TEST FAIL: {label} pattern was NOT detected.", file=sys.stderr)
            return 1

    # 4. Local home paths (including dotted usernames & bare paths without trailing slash) must fail
    for label, snippet in [
        ("Linux nested", "path=/ho" + "me/demouser/docs/file.txt\n"),
        ("Linux dotted", 'let p = "/ho' + 'me/demo.user/Docs/a.txt"\n'),
        ("Linux bare", 'let p = "/ho' + 'me/demouser"\n'),
        ("macOS bare", 'let p = "/Us' + 'ers/demo.user"\n'),
    ]:
        if not scan_text(snippet, f"path_{label}.txt"):
            print(f"SELF-TEST FAIL: {label} home path was NOT detected.", file=sys.stderr)
            return 1

    # 5. Forbidden extension, path prefix, and rel_path structural/hashed token checks must fail
    path_hits = (
        check_path_rules("local-only/profile.json")
        + check_path_rules("exports/report.pdf")
        + check_path_rules("raw/sheet.xlsx")
    )
    if len(path_hits) != 3:
        print(f"SELF-TEST FAIL: Expected 3 path rule violations, got {len(path_hits)}.", file=sys.stderr)
        return 1

    rel_token_hits = check_path_rules("docs/synthetic-patient-alpha.md", forbidden_hashes=synthetic_hashes)
    rel_uid_hits = check_path_rules("exports/" + "1.2." + "156.99999.100.200.txt")
    if not rel_token_hits or not rel_uid_hits:
        print("SELF-TEST FAIL: rel_path token/structural check did NOT trigger.", file=sys.stderr)
        return 1

    # 6. Latin-1 encoded file AND CLI directory-argument recursion in /tmp must fail cleanly
    with tempfile.TemporaryDirectory() as tmp:
        tmp_root = Path(tmp)
        dirty_dir = tmp_root / "nested_dirty"
        dirty_dir.mkdir(parents=True, exist_ok=True)
        latin1_payload = ("N\xb0 Admi" + "si\xf3n: 987654 /ho" + "me/demouser/doc.txt\n").encode("latin-1")
        (dirty_dir / "latin1.txt").write_bytes(latin1_payload)

        clean_dir = tmp_root / "nested_clean"
        clean_dir.mkdir(parents=True, exist_ok=True)
        (clean_dir / "ok.txt").write_text("AXIS Fitness clean physiology note.\n", encoding="utf-8")

        dir_issues = run_scan(tmp_root, ["nested_dirty/"])
        if len(dir_issues) < 2:
            print(
                f"SELF-TEST FAIL: Expected >=2 issues from Latin-1 file in directory scan, got {dir_issues}",
                file=sys.stderr,
            )
            return 1

        clean_dir_issues = run_scan(tmp_root, ["nested_clean"])
        if clean_dir_issues:
            print(f"SELF-TEST FAIL: False positive on clean directory scan: {clean_dir_issues}", file=sys.stderr)
            return 1

    # 7. Clean physiological text must pass
    clean_hits = scan_text(
        "AXIS Fitness uses Schofield BMR, L1-S1 biomechanics, and ARGENFOODS FTS5.",
        "clean.swift",
        forbidden_hashes=FORBIDDEN_TOKEN_HASHES | synthetic_hashes,
    )
    if clean_hits:
        print(f"SELF-TEST FAIL: False positive on clean text: {clean_hits}", file=sys.stderr)
        return 1

    print("SELF-TEST PASSED: All synthetic PII/PHI triggers failed as expected and clean text passed.")
    return 0


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="AXIS Anti-PII / Anti-PHI Scanner")
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent.parent, help="Repository root")
    parser.add_argument("--self-test", action="store_true", help="Run synthetic PII detection self-test")
    parser.add_argument("files", nargs="*", help="Optional explicit relative file or directory paths to scan")
    args = parser.parse_args(argv)

    if args.self_test:
        rc = run_self_test()
        if rc != 0:
            return rc

    issues = run_scan(args.root.resolve(), args.files or None)
    if issues:
        print(f"ANTI-PII GATE FAILED ({len(issues)} issue(s)):", file=sys.stderr)
        for issue in issues:
            print(f"  - {issue}", file=sys.stderr)
        return 1

    print("ANTI-PII GATE PASSED: 0 PII/PHI violations found.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
