#!/usr/bin/env python3
"""Generate dist/latest.json, the manifest consumed by the in-app updater."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ABIS = ("arm64-v8a", "armeabi-v7a", "x86_64")


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dist", default=str(ROOT / "dist"))
    parser.add_argument("--version-name", required=True)
    parser.add_argument("--version-code", required=True, type=int)
    parser.add_argument("--base-url", required=True)
    parser.add_argument("--notes", default="")
    parser.add_argument(
        "--metadata",
        default=str(
            ROOT
            / "app/build/app/outputs/apk/release/output-metadata.json"
        ),
        help="Gradle output-metadata.json with the per-ABI version codes",
    )
    args = parser.parse_args()

    metadata_path = Path(args.metadata)
    if not metadata_path.is_file():
        raise SystemExit(
            f"Missing Gradle metadata {metadata_path}; "
            "per-ABI version codes are required for split APKs."
        )
    with metadata_path.open(encoding="utf-8") as handle:
        metadata = json.load(handle)
    abi_version_codes: dict[str, int] = {}
    for element in metadata.get("elements", []):
        abi = next(
            (
                item.get("value")
                for item in element.get("filters", [])
                if item.get("filterType") == "ABI"
            ),
            None,
        )
        if abi and element.get("versionCode") is not None:
            abi_version_codes[str(abi)] = int(element["versionCode"])
    if not abi_version_codes:
        raise SystemExit(f"No per-ABI version codes found in {metadata_path}")

    dist = Path(args.dist)
    apks = {}
    for abi in ABIS:
        name = f"huda-reader-{abi}.apk"
        path = dist / name
        if not path.is_file():
            continue
        version_code = abi_version_codes.get(abi)
        if version_code is None:
            raise SystemExit(
                f"Missing per-ABI versionCode for {abi} in {metadata_path}"
            )
        apks[abi] = {
            "url": f"{args.base_url.rstrip('/')}/{name}",
            "sha256": sha256_of(path),
            "size": os.path.getsize(path),
            "versionCode": version_code,
        }

    if not apks:
        raise SystemExit(f"No APKs found in {dist}")

    manifest = {
        "schema": 1,
        "versionCode": args.version_code,
        "versionName": args.version_name,
        "publishedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "notes": args.notes.strip(),
        "apks": apks,
    }

    out = dist / "latest.json"
    with out.open("w", encoding="utf-8") as handle:
        json.dump(manifest, handle, ensure_ascii=False, indent=2)
        handle.write("\n")

    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
