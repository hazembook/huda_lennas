#!/usr/bin/env python3
"""Match podcast RSS enclosures to sync/ episodes and write sync/audio_sources.json."""

from __future__ import annotations

import json
import re
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SYNC_ROOT = ROOT / "sync"
OUT_PATH = SYNC_ROOT / "audio_sources.json"

FEEDS = [
    ("anchor", "https://anchor.fm/s/1025a38c4/podcast/rss"),
    (
        "archive",
        "https://raw.githubusercontent.com/dev-fos/islampodcast/main/"
        "%D8%A3%D8%AD%D9%85%D8%AF-%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D9%85%D9%86%D8%B9%D9%85/"
        "%D9%87%D8%AF%D9%89-%D9%84%D9%84%D9%86%D8%A7%D8%B3.xml",
    ),
]
NS = {"itunes": "http://www.itunes.com/dtds/podcast-1.0.dtd"}


def parse_duration(raw: str) -> float | None:
    raw = raw.strip()
    if not raw:
        return None
    if raw.isdigit():
        return float(raw)
    parts = [int(p) for p in raw.split(":") if p.isdigit()]
    if len(parts) == 3:
        return float(parts[0] * 3600 + parts[1] * 60 + parts[2])
    if len(parts) == 2:
        return float(parts[0] * 60 + parts[1])
    return None


def normalize_url(url: str) -> str:
    return "https://" + url[7:] if url.startswith("http://") else url


def fetch_items() -> list[dict]:
    items: list[dict] = []
    for source, feed_url in FEEDS:
        xml_bytes = urllib.request.urlopen(feed_url, timeout=30).read()
        root = ET.fromstring(xml_bytes)
        for item in root.findall("./channel/item"):
            title = (item.findtext("title") or "").replace("\u00a0", " ").strip()
            enc = item.find("enclosure")
            if enc is None or not enc.attrib.get("url"):
                continue
            dur = parse_duration(item.findtext("itunes:duration", "", NS))
            items.append(
                {
                    "source": source,
                    "title": title,
                    "duration": dur,
                    "url": normalize_url(enc.attrib["url"]),
                }
            )
    return items


def extract_surah(title: str) -> str | None:
    m = re.search(r"سورة\s+([^\s()]+)", title)
    return m.group(1) if m else None


def extract_part(title: str) -> int | None:
    m = re.search(r"\((\d+)\)", title)
    return int(m.group(1)) if m else None


def main() -> int:
    rss_items = fetch_items()
    mapping: dict[str, list[str]] = {}

    for sync_path in sorted(SYNC_ROOT.glob("*/*.json")):
        if sync_path.parent == SYNC_ROOT:
            continue
        payload = json.loads(sync_path.read_text(encoding="utf-8"))
        ep_id = payload["episode"]
        ep_num = int(sync_path.stem)
        surah = extract_surah(payload["title"])
        content_end = float(payload["content_end"])
        if not surah:
            continue

        urls: list[str] = []
        for entry in rss_items:
            if surah not in entry["title"]:
                continue
            part = extract_part(entry["title"])
            if part is not None and part != ep_num:
                continue
            dur = entry["duration"]
            if dur is not None and not (content_end - 5 <= dur <= content_end + 120):
                continue
            if entry["url"] not in urls:
                urls.append(entry["url"])

        if urls:
            mapping[ep_id] = urls
            print(f"{ep_id}: {len(urls)} URL(s)")
        else:
            print(f"{ep_id}: no RSS match")

    OUT_PATH.write_text(
        json.dumps(mapping, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"Wrote {OUT_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
