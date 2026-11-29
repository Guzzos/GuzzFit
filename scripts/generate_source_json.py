#!/usr/bin/env python3
"""
Generate or update docs/source.json (AltStore / SideStore 2.0 feed) from AXISApp/Info.plist
and an optional compiled .ipa artifact.
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import plistlib
from pathlib import Path
from typing import Sequence

PRIVACY_KEYS: tuple[str, ...] = (
    "NSLocationWhenInUseUsageDescription",
    "NSLocationAlwaysAndWhenInUseUsageDescription",
    "NSMotionUsageDescription",
    "NSCameraUsageDescription",
    "NSMicrophoneUsageDescription",
    "NSSpeechRecognitionUsageDescription",
    "NSPhotoLibraryUsageDescription",
    "NSFaceIDUsageDescription",
)


def compute_sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest().lower()


def extract_privacy(info_plist_path: Path) -> dict[str, str]:
    with info_plist_path.open("rb") as f:
        plist = plistlib.load(f)
    privacy: dict[str, str] = {}
    for key in PRIVACY_KEYS:
        val = plist.get(key)
        if not isinstance(val, str) or not val.strip():
            raise ValueError(f"Info.plist missing required privacy key '{key}'")
        privacy[key] = val
    return privacy


def build_source_payload(
    info_plist_path: Path,
    version: str,
    build_version: str,
    repo: str,
    ipa_path: Path | None = None,
    release_date: str | None = None,
    localized_description: str = "Initial release",
) -> dict:
    privacy = extract_privacy(info_plist_path)
    date_str = release_date or dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    if ipa_path is not None:
        if not ipa_path.is_file():
            raise FileNotFoundError(f"IPA file not found: {ipa_path}")
        ipa_size = ipa_path.stat().st_size
        ipa_sha256 = compute_sha256(ipa_path)
        ipa_filename = ipa_path.name
    else:
        ipa_size = 0
        ipa_sha256 = ""
        ipa_filename = f"AXIS-{version}.ipa"

    return {
        "name": "Guzzfit Source",
        "identifier": "com.axisfi.source",
        "sourceURL": f"https://raw.githubusercontent.com/{repo}/main/docs/source.json",
        "apps": [
            {
                "name": "Guzzfit",
                "bundleIdentifier": "com.axisfi.axis",
                "developerName": "Guzzfit Open Source",
                "subtitle": "Offline-first biomechanics, spine-safe strength & nutrition",
                "localizedDescription": (
                    "100% offline-first training, ARGENFOODS/EAN-779 nutrition, "
                    "240fps jump/sprint analysis, and 4-vector lumbar safety."
                ),
                "iconURL": f"https://raw.githubusercontent.com/{repo}/main/docs/icon.png",
                "tintColor": "#0A84FF",
                "category": "health",
                "versions": [
                    {
                        "version": version,
                        "buildVersion": build_version,
                        "date": date_str,
                        "localizedDescription": localized_description,
                        "downloadURL": f"https://github.com/{repo}/releases/download/v{version}/{ipa_filename}",
                        "size": ipa_size,
                        "sha256": ipa_sha256,
                        "minOSVersion": "17.0",
                    }
                ],
                "appPermissions": {
                    "entitlements": [],
                    "privacy": privacy,
                },
            }
        ],
    }


def main(argv: Sequence[str] | None = None) -> int:
    root_default = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(description="Generate docs/source.json for SideStore / AltStore")
    parser.add_argument("--info-plist", type=Path, default=root_default / "AXISApp" / "Info.plist")
    parser.add_argument("--output", type=Path, default=root_default / "docs" / "source.json")
    parser.add_argument("--ipa", type=Path, default=None, help="Optional .ipa path to compute size and sha256")
    parser.add_argument("--version", default="1.0.0", help="Marketing version (e.g. 1.0.0)")
    parser.add_argument("--build-version", default="1", help="Build version number")
    parser.add_argument("--repo", default="axis-fitness/axis-fitness", help="GitHub owner/repo slug")
    parser.add_argument("--date", default=None, help="ISO-8601 UTC release timestamp")
    parser.add_argument("--notes", default="Initial release", help="Version release notes")
    args = parser.parse_args(argv)

    payload = build_source_payload(
        info_plist_path=args.info_plist.resolve(),
        version=args.version,
        build_version=args.build_version,
        repo=args.repo,
        ipa_path=args.ipa.resolve() if args.ipa else None,
        release_date=args.date,
        localized_description=args.notes,
    )

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {args.output} (version={args.version}, size={payload['apps'][0]['versions'][0]['size']})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
