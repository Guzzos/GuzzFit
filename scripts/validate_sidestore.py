#!/usr/bin/env python3
"""
SideStore & Free Apple ID Compliance Validator for GuzzFit.

Checks:
1. GuzzFit/Info.plist: all 8 NS*UsageDescription keys, UIBackgroundModes (location, audio),
   CFBundleURLSchemes (guzzfit).
2. GuzzFit/GuzzFit.entitlements: strictly empty <dict/>, zero forbidden keys.
3. GuzzFit/project.yml: valid iOS target settings, zero extension targets.
4. docs/source.json: appPermissions.entitlements == [] and appPermissions.privacy matches
   Info.plist verbatim.
5. Optional --app-bundle <path>: zero PlugIns/ directory and zero embedded.mobileprovision.
"""

from __future__ import annotations

import argparse
import json
import plistlib
import sys
from pathlib import Path
from typing import Sequence

REQUIRED_PRIVACY_KEYS: tuple[str, ...] = (
    "NSLocationWhenInUseUsageDescription",
    "NSLocationAlwaysAndWhenInUseUsageDescription",
    "NSMotionUsageDescription",
    "NSCameraUsageDescription",
    "NSMicrophoneUsageDescription",
    "NSSpeechRecognitionUsageDescription",
    "NSPhotoLibraryUsageDescription",
    "NSFaceIDUsageDescription",
)

FORBIDDEN_ENTITLEMENTS: tuple[str, ...] = (
    "aps-environment",
    "com.apple.security.application-groups",
    "com.apple.developer.healthkit",
    "com.apple.developer.healthkit.access",
    "com.apple.developer.icloud-services",
    "com.apple.developer.icloud-container-identifiers",
    "com.apple.developer.associated-domains",
)


def load_plist(path: Path) -> dict:
    with path.open("rb") as f:
        data = plistlib.load(f)
    if not isinstance(data, dict):
        raise ValueError(f"Expected dict plist in {path}")
    return data


def validate_info_plist(plist_path: Path) -> tuple[dict, list[str]]:
    errors: list[str] = []
    if not plist_path.is_file():
        return {}, [f"Missing Info.plist: {plist_path}"]

    info = load_plist(plist_path)

    for key in REQUIRED_PRIVACY_KEYS:
        val = info.get(key)
        if not isinstance(val, str) or not val.strip():
            errors.append(f"{plist_path}: Missing or empty required privacy key '{key}'")

    bg_modes = info.get("UIBackgroundModes")
    if not isinstance(bg_modes, list):
        errors.append(f"{plist_path}: Missing UIBackgroundModes array")
    else:
        for req_mode in ("location", "audio"):
            if req_mode not in bg_modes:
                errors.append(f"{plist_path}: UIBackgroundModes missing '{req_mode}'")

    url_types = info.get("CFBundleURLTypes")
    schemes: list[str] = []
    if isinstance(url_types, list):
        for entry in url_types:
            if isinstance(entry, dict) and isinstance(entry.get("CFBundleURLSchemes"), list):
                schemes.extend(str(s) for s in entry["CFBundleURLSchemes"])
    if "guzzfit" not in schemes:
        errors.append(f"{plist_path}: CFBundleURLSchemes missing 'guzzfit'")

    return info, errors


def validate_entitlements(ent_path: Path) -> list[str]:
    errors: list[str] = []
    if not ent_path.is_file():
        return [f"Missing entitlements file: {ent_path}"]

    ent = load_plist(ent_path)
    for key in FORBIDDEN_ENTITLEMENTS:
        if key in ent:
            errors.append(f"{ent_path}: Forbidden SideStore entitlement '{key}' present")
    if len(ent) != 0:
        errors.append(
            f"{ent_path}: Entitlements must be empty <dict/> for SideStore Free Apple ID, found keys: {sorted(ent.keys())}"
        )
    return errors


def validate_project_yml(project_yml_path: Path) -> list[str]:
    errors: list[str] = []
    if not project_yml_path.is_file():
        return [f"Missing project.yml: {project_yml_path}"]

    raw = project_yml_path.read_text(encoding="utf-8")
    required_snippets = (
        "com.guzzfit.app",
        "Info.plist",
        "GuzzFit.entitlements",
        "AxisCore",
    )
    for snippet in required_snippets:
        if snippet not in raw:
            errors.append(f"{project_yml_path}: Expected '{snippet}' in project.yml")

    forbidden_snippets = (
        "app-extension",
        "application-extension",
        "com.apple.widgetkit-extension",
        ".appex",
    )
    for snippet in forbidden_snippets:
        if snippet in raw:
            errors.append(f"{project_yml_path}: Forbidden app extension reference '{snippet}'")

    return errors


def validate_source_json(source_path: Path, info_plist: dict) -> list[str]:
    errors: list[str] = []
    if not source_path.is_file():
        return [f"Missing source.json: {source_path}"]

    try:
        data = json.loads(source_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        return [f"{source_path}: Invalid JSON: {exc}"]

    apps = data.get("apps")
    if not isinstance(apps, list) or len(apps) == 0:
        return [f"{source_path}: 'apps' must be a non-empty list"]

    app = apps[0]
    if app.get("bundleIdentifier") != "com.guzzfit.app":
        errors.append(f"{source_path}: apps[0].bundleIdentifier must be 'com.guzzfit.app'")

    perms = app.get("appPermissions")
    if not isinstance(perms, dict):
        return errors + [f"{source_path}: apps[0].appPermissions missing"]

    ent = perms.get("entitlements")
    if ent != []:
        errors.append(f"{source_path}: apps[0].appPermissions.entitlements must be [], got {ent!r}")

    privacy = perms.get("privacy")
    if not isinstance(privacy, dict):
        errors.append(f"{source_path}: apps[0].appPermissions.privacy must be an object")
    else:
        for key in REQUIRED_PRIVACY_KEYS:
            expected = info_plist.get(key)
            actual = privacy.get(key)
            if actual != expected:
                errors.append(
                    f"{source_path}: privacy['{key}'] does not match Info.plist verbatim "
                    f"(source.json={actual!r}, Info.plist={expected!r})"
                )
        extra_keys = set(privacy.keys()) - set(REQUIRED_PRIVACY_KEYS)
        if extra_keys:
            errors.append(f"{source_path}: Unexpected extra keys in appPermissions.privacy: {sorted(extra_keys)}")

    return errors


def validate_app_bundle(bundle_path: Path) -> list[str]:
    errors: list[str] = []
    if not bundle_path.exists():
        return [f"App bundle not found: {bundle_path}"]

    plugins_dir = bundle_path / "PlugIns"
    if plugins_dir.exists():
        errors.append(f"{bundle_path}: PlugIns/ directory exists (SideStore Free Apple ID allows 0 extensions)")

    appex_matches = list(bundle_path.rglob("*.appex"))
    if appex_matches:
        errors.append(f"{bundle_path}: Found .appex extensions: {[str(p) for p in appex_matches]}")

    mobileprovision = bundle_path / "embedded.mobileprovision"
    if mobileprovision.exists():
        errors.append(f"{bundle_path}: embedded.mobileprovision exists in unsigned bundle")

    bundle_plist = bundle_path / "Info.plist"
    if bundle_plist.is_file():
        _, plist_errors = validate_info_plist(bundle_plist)
        errors.extend(plist_errors)
    else:
        errors.append(f"{bundle_path}: Missing compiled Info.plist")

    return errors


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Validate GuzzFit SideStore & Info.plist/Entitlements Compliance")
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent.parent, help="Repository root")
    parser.add_argument("--info-plist", type=Path, default=None, help="Optional Info.plist override path")
    parser.add_argument("--entitlements", type=Path, default=None, help="Optional .entitlements override path")
    parser.add_argument("--project-yml", type=Path, default=None, help="Optional project.yml override path")
    parser.add_argument("--source-json", type=Path, default=None, help="Optional source.json override path")
    parser.add_argument("--app-bundle", type=Path, default=None, help="Optional built .app bundle path to validate")
    args = parser.parse_args(argv)

    root = args.root.resolve()
    info_plist_path = args.info_plist.resolve() if args.info_plist is not None else (root / "GuzzFit" / "Info.plist")
    ent_path = args.entitlements.resolve() if args.entitlements is not None else (root / "GuzzFit" / "GuzzFit.entitlements")
    project_yml_path = args.project_yml.resolve() if args.project_yml is not None else (root / "GuzzFit" / "project.yml")
    source_json_path = args.source_json.resolve() if args.source_json is not None else (root / "docs" / "source.json")

    all_errors: list[str] = []
    info_data, plist_errors = validate_info_plist(info_plist_path)
    all_errors.extend(plist_errors)
    all_errors.extend(validate_entitlements(ent_path))
    all_errors.extend(validate_project_yml(project_yml_path))
    all_errors.extend(validate_source_json(source_json_path, info_data))

    if args.app_bundle is not None:
        all_errors.extend(validate_app_bundle(args.app_bundle.resolve()))

    if all_errors:
        print(f"SIDESTORE VALIDATION FAILED ({len(all_errors)} error(s)):", file=sys.stderr)
        for err in all_errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("SIDESTORE VALIDATION PASSED: Info.plist, empty entitlements, project.yml, and source.json are compliant.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
