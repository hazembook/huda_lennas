#!/usr/bin/env python3
"""Prepare the Flutter app's bundled text and timing assets.

The app ships with the canonical text and word timings, but never with audio.
This script copies the timing JSON into the app asset tree and writes a small
catalog the app reads at startup.

Usage:
    python3 scripts/build_app_assets.py
"""

from __future__ import annotations

import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SYNC_ROOT = ROOT / "sync"
APP_ROOT = ROOT / "app"
ASSETS = APP_ROOT / "assets"


def surah_title(title: str, fallback: str) -> str:
    match = re.search(r"سورة\s+([^\s(]+)", title)
    return f"سورة {match.group(1)}" if match else fallback


def split_title(title: str) -> tuple[str, str]:
    if ":" in title:
        council, topic = title.split(":", 1)
        return council.strip(), topic.strip()
    return title.strip(), ""


def build_catalog() -> dict:
    sources_path = SYNC_ROOT / "audio_sources.json"
    audio_sources: dict[str, list[str]] = (
        json.loads(sources_path.read_text(encoding="utf-8"))
        if sources_path.exists()
        else {}
    )

    catalog: dict = {"version": 1, "surahs": []}

    for surah_dir in sorted(path for path in SYNC_ROOT.iterdir() if path.is_dir()):
        surah_id = surah_dir.name
        episodes: list[dict] = []

        for sync_path in sorted(surah_dir.glob("*.json")):
            payload = json.loads(sync_path.read_text(encoding="utf-8"))
            episode_id = payload["episode"]
            number = sync_path.stem
            council, topic = split_title(payload["title"])
            words = payload["words"]

            asset_path = ASSETS / "sync" / surah_id / f"{number}.json"
            asset_path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(sync_path, asset_path)

            episodes.append(
                {
                    "id": episode_id,
                    "number": number,
                    "title": payload["title"],
                    "council": council,
                    "topic": topic,
                    "json": f"assets/sync/{surah_id}/{number}.json",
                    "content_start": float(payload["content_start"]),
                    "content_end": float(payload["content_end"]),
                    "words": len(words),
                    "alignable": sum(1 for word in words if word["alignable"]),
                    "audio_hint": f"{surah_id}/{number}.m4a",
                    "audio_urls": audio_sources.get(episode_id, []),
                }
            )

        if not episodes:
            continue

        catalog["surahs"].append(
            {
                "id": surah_id,
                "title": surah_title(episodes[0]["title"], surah_id),
                "episodes": episodes,
            }
        )

    return catalog


def main() -> int:
    if not SYNC_ROOT.exists():
        raise SystemExit("sync/ not found. Run scripts/align_youtube.py first.")

    catalog = build_catalog()
    if not catalog["surahs"]:
        raise SystemExit("No timing JSON found under sync/.")

    (ASSETS / "catalog.json").write_text(
        json.dumps(catalog, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    episode_count = sum(len(surah["episodes"]) for surah in catalog["surahs"])
    print(f"Wrote app/assets/catalog.json ({len(catalog['surahs'])} surah(s))")
    print(f"Copied {episode_count} timing file(s) into app/assets/sync/")
    return 0


if __name__ == "__main__":
    sys.exit(main())
