#!/usr/bin/env python3
"""Align a raw transcript with YouTube's Arabic auto-captions.

The raw transcript in ``RAWs/`` is canonical for display. YouTube's
``ar-orig`` captions supply word-level timestamps. This script flattens the
rolling caption cues, aligns caption words to raw words (exact match first,
then a small fuzzy DP inside each gap), interpolates any words the captions
missed, and writes a platform-neutral JSON timing file.

Usage:
    python3 scripts/align_youtube.py --episode 57-alhadid/01 --video-id QTLjAo0ZRMU
    python3 scripts/align_youtube.py --episode 57-alhadid/01 --video-id QTLjAo0ZRMU \
        --captions sync/captions/QTLjAo0ZRMU.ar-orig.json3
    python3 scripts/align_youtube.py --episode 57-alhadid/01 --video-id QTLjAo0ZRMU \
        --no-fetch --offset 0.15

The caption cache lives in ``sync/captions/`` and is gitignored. The timing
JSON in ``sync/<surah>/<episode>.json`` is committed.
"""

from __future__ import annotations

import argparse
import difflib
import json
import re
import shutil
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW_ROOT = ROOT / "RAWs" / "surahs"
TYP_ROOT = ROOT / "surahs"
SYNC_ROOT = ROOT / "sync"
CAPTION_ROOT = SYNC_ROOT / "captions"

sys.path.insert(0, str(Path(__file__).resolve().parent))
from verify_fidelity import normalize_line  # noqa: E402

LIST_MARKER = re.compile(r"^\s*(?:[-+•]|\d+[.)])\s+")

# Fuzzy alignment costs, scaled to integers so comparisons stay exact.
COST_SIMILAR = 55
COST_DIFFERENT = 210
COST_GAP = 100
SIMILARITY_THRESHOLD = 0.55


@dataclass
class CaptionWord:
    text: str
    norm: str
    start: float
    end: float


@dataclass
class DisplayWord:
    text: str
    norm: str
    alignable: bool
    paragraph: int


def parse_raw(text: str) -> tuple[list[DisplayWord], list[dict[str, int | str]]]:
    """Split raw text into display words and paragraph/list ranges.

    Words keep their exact raw spelling, including diacritics and attached
    punctuation. A word that normalizes to nothing (e.g. a standalone Quranic
    pause mark) is kept for display but excluded from alignment.
    """
    words: list[DisplayWord] = []
    paragraphs: list[dict[str, int | str]] = []

    for block in re.split(r"\n\s*\n", text.strip()):
        for line in block.splitlines():
            line = line.strip()
            if not line:
                continue
            kind = "li" if LIST_MARKER.match(line) else "p"
            line = LIST_MARKER.sub("", line)
            first = len(words)
            for token in line.split():
                norm = normalize_line(token).replace(" ", "")
                words.append(
                    DisplayWord(
                        text=token,
                        norm=norm,
                        alignable=bool(norm),
                        paragraph=len(paragraphs),
                    )
                )
            if len(words) > first:
                paragraphs.append(
                    {"type": kind, "start": first, "end": len(words)}
                )

    return words, paragraphs


def episode_title(episode: str) -> str:
    typ_path = TYP_ROOT / f"{episode}.typ"
    if not typ_path.exists():
        return episode
    for line in typ_path.read_text(encoding="utf-8").splitlines():
        if line.startswith("== "):
            return line[3:].strip()
    return episode


def caption_cache_path(video_id: str) -> Path:
    return CAPTION_ROOT / f"{video_id}.ar-orig.json3"


def fetch_captions(video_id: str, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    url = f"https://www.youtube.com/watch?v={video_id}"
    command = [
        "yt-dlp",
        "--skip-download",
        "--write-auto-subs",
        "--sub-langs",
        "ar-orig",
        "--sub-format",
        "json3",
        "--no-playlist",
        "-o",
        str(destination.parent / "%(id)s.%(ext)s"),
        url,
    ]
    print("Fetching ar-orig captions with yt-dlp…", file=sys.stderr)
    subprocess.run(command, check=True)

    matches = sorted(destination.parent.glob(f"{video_id}*.json3"))
    if not matches:
        raise SystemExit(
            "yt-dlp finished but no Arabic auto-caption file was produced. "
            "The video may not have ar-orig captions."
        )
    if matches[0] != destination:
        shutil.move(str(matches[0]), destination)


def load_caption_words(path: Path) -> list[CaptionWord]:
    """Flatten json3 events into a single word stream ordered by start time.

    YouTube's Arabic captions are word-level but the cue durations overlap
    (each line stays on screen while the next ones appear). We keep the word
    order from the event stream and repair any non-monotonic start, rather
    than sorting, so the sentence order is never scrambled.
    """
    data = json.loads(path.read_text(encoding="utf-8"))
    words: list[CaptionWord] = []

    for event in data.get("events", []):
        segments = event.get("segs")
        if not segments:
            continue

        base = float(event.get("tStartMs", 0)) / 1000.0
        duration = float(event.get("dDurationMs", 0)) / 1000.0
        cue_end = base + duration if duration > 0 else None

        pieces: list[tuple[float, str]] = []
        for segment in segments:
            text = (segment.get("utf8") or "").strip()
            if not text:
                continue
            start = base + float(segment.get("tOffsetMs", 0)) / 1000.0
            pieces.append((start, text))

        for index, (start, text) in enumerate(pieces):
            if index + 1 < len(pieces):
                end = pieces[index + 1][0]
            elif cue_end is not None and cue_end > start:
                end = cue_end
            else:
                end = start + 0.5

            parts = text.split()
            if len(parts) == 1:
                words.append(
                    CaptionWord(
                        text=parts[0],
                        norm=normalize_line(parts[0]),
                        start=start,
                        end=end,
                    )
                )
            else:
                step = max(end - start, 0.001) / len(parts)
                for offset, part in enumerate(parts):
                    words.append(
                        CaptionWord(
                            text=part,
                            norm=normalize_line(part),
                            start=start + offset * step,
                            end=start + (offset + 1) * step,
                        )
                    )

    previous = -1.0
    for word in words:
        if word.start < previous:
            word.start = previous
        if word.end < word.start:
            word.end = word.start
        previous = word.start

    # Rolling captions overlap: the word is active until the next word starts.
    for index in range(len(words) - 1):
        words[index].end = max(words[index].start, words[index + 1].start)

    return words


def similarity(left: str, right: str) -> float:
    return difflib.SequenceMatcher(None, left, right, autojunk=False).ratio()


def substitution_cost(left: str, right: str) -> int:
    if left == right:
        return 0
    if similarity(left, right) >= SIMILARITY_THRESHOLD:
        return COST_SIMILAR
    return COST_DIFFERENT


def fuzzy_pairs(
    caption_norms: list[str], raw_norms: list[str]
) -> list[tuple[int, int]]:
    """Needleman-Wunsch inside a small unmatched gap.

    Exact and near-identical words are paired; unrelated words are cheaper to
    treat as separate insert/delete than as a substitution.
    """
    rows = len(caption_norms)
    columns = len(raw_norms)
    if rows == 0 or columns == 0:
        return []

    costs = [[0] * (columns + 1) for _ in range(rows + 1)]
    for row in range(1, rows + 1):
        costs[row][0] = row * COST_GAP
    for column in range(1, columns + 1):
        costs[0][column] = column * COST_GAP

    for row in range(1, rows + 1):
        for column in range(1, columns + 1):
            diagonal = costs[row - 1][column - 1] + substitution_cost(
                caption_norms[row - 1], raw_norms[column - 1]
            )
            up = costs[row - 1][column] + COST_GAP
            left = costs[row][column - 1] + COST_GAP
            costs[row][column] = min(diagonal, up, left)

    pairs: list[tuple[int, int]] = []
    row, column = rows, columns
    while row > 0 and column > 0:
        diagonal = costs[row - 1][column - 1] + substitution_cost(
            caption_norms[row - 1], raw_norms[column - 1]
        )
        if costs[row][column] == diagonal:
            if caption_norms[row - 1] == raw_norms[column - 1] or (
                similarity(caption_norms[row - 1], raw_norms[column - 1])
                >= SIMILARITY_THRESHOLD
            ):
                pairs.append((row - 1, column - 1))
            row -= 1
            column -= 1
        elif costs[row][column] == costs[row - 1][column] + COST_GAP:
            row -= 1
        else:
            column -= 1

    pairs.reverse()
    return pairs


def align(
    caption_words: list[CaptionWord], raw_words: list[DisplayWord]
) -> tuple[dict[int, int], int, int]:
    """Return ``{raw_index: caption_index}`` plus exact/fuzzy match counts."""
    caption_norms = [word.norm for word in caption_words]
    raw_norms = [word.norm for word in raw_words]

    matcher = difflib.SequenceMatcher(
        None, caption_norms, raw_norms, autojunk=False
    )
    pairs: dict[int, int] = {}
    exact = 0
    fuzzy = 0

    for tag, caption_start, caption_end, raw_start, raw_end in matcher.get_opcodes():
        if tag == "equal":
            for offset in range(caption_end - caption_start):
                pairs[raw_start + offset] = caption_start + offset
                exact += 1
        elif tag == "replace":
            gap_captions = caption_norms[caption_start:caption_end]
            gap_raws = raw_norms[raw_start:raw_end]
            for caption_offset, raw_offset in fuzzy_pairs(gap_captions, gap_raws):
                caption_index = caption_start + caption_offset
                raw_index = raw_start + raw_offset
                pairs[raw_index] = caption_index
                if caption_norms[caption_index] == raw_norms[raw_index]:
                    exact += 1
                else:
                    fuzzy += 1

    return pairs, exact, fuzzy


def interpolate(
    times: list[float | None], fallback: float = 0.0
) -> list[float]:
    """Fill unknown timings linearly between known neighbours."""
    known = [index for index, value in enumerate(times) if value is not None]
    if not known:
        return [fallback] * len(times)

    first, last = known[0], known[-1]
    for index in range(first):
        times[index] = times[first]
    for index in range(last + 1, len(times)):
        times[index] = times[last]

    for left, right in zip(known, known[1:]):
        if right == left + 1:
            continue
        start = float(times[left])
        end = float(times[right])
        for index in range(left + 1, right):
            fraction = (index - left) / (right - left)
            times[index] = start + (end - start) * fraction

    for index in range(1, len(times)):
        if float(times[index]) < float(times[index - 1]):
            times[index] = times[index - 1]

    return [float(value) for value in times]


def build_payload(
    episode: str,
    video_id: str,
    audio: str,
    raw_words: list[DisplayWord],
    paragraphs: list[dict[str, int | str]],
    caption_words: list[CaptionWord],
    offset: float,
) -> dict:
    alignable: list[tuple[int, DisplayWord]] = [
        (index, word) for index, word in enumerate(raw_words) if word.alignable
    ]
    pairs, exact, fuzzy = align(caption_words, [word for _, word in alignable])

    starts: list[float | None] = [None] * len(alignable)
    for raw_index, caption_index in pairs.items():
        starts[raw_index] = caption_words[caption_index].start
    starts = interpolate(starts, fallback=0.0)

    if offset:
        starts = [max(0.0, value + offset) for value in starts]

    last_known = max(pairs) if pairs else len(alignable) - 1
    if pairs:
        content_end = max(
            caption_words[pairs[last_known]].end,
            starts[-1] + 0.3,
        )
    else:
        content_end = starts[-1] + 0.5

    timed_words: list[dict] = []
    alignable_index = -1
    previous_time = 0.0
    for word in raw_words:
        if word.alignable:
            alignable_index += 1
            start = starts[alignable_index]
            if alignable_index + 1 < len(starts):
                end = starts[alignable_index + 1]
            else:
                end = content_end
            end = max(start + 0.05, end)
            previous_time = start
        else:
            start = previous_time
            end = previous_time

        timed_words.append(
            {
                "text": word.text,
                "start": round(start, 3),
                "end": round(end, 3),
                "alignable": word.alignable,
            }
        )

    longest_run = 0
    current_run = 0
    for index in range(len(alignable)):
        if index in pairs:
            current_run = 0
        else:
            current_run += 1
            longest_run = max(longest_run, current_run)

    raw_count = len(alignable)
    interpolated = raw_count - exact - fuzzy
    return {
        "version": 1,
        "episode": episode,
        "title": episode_title(episode),
        "video_id": video_id,
        "audio": audio,
        "caption_source": "youtube:ar-orig",
        "content_start": round(starts[0], 3) if starts else 0.0,
        "content_end": round(content_end, 3),
        "stats": {
            "caption_words": len(caption_words),
            "raw_words": raw_count,
            "exact_matches": exact,
            "fuzzy_matches": fuzzy,
            "interpolated": interpolated,
            "longest_interpolated_run": longest_run,
            "exact_ratio": round(exact / raw_count, 4) if raw_count else 0.0,
        },
        "paragraphs": paragraphs,
        "words": timed_words,
    }


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Align a RAW transcript with YouTube ar-orig captions."
    )
    parser.add_argument(
        "--episode",
        required=True,
        help="Episode path, e.g. 57-alhadid/01.",
    )
    parser.add_argument(
        "--video-id",
        required=True,
        help="YouTube video id, e.g. QTLjAo0ZRMU.",
    )
    parser.add_argument(
        "--captions",
        type=Path,
        default=None,
        help="Existing json3 caption file. Default: sync/captions/<video>.ar-orig.json3.",
    )
    parser.add_argument(
        "--no-fetch",
        action="store_true",
        help="Fail instead of calling yt-dlp when the caption cache is missing.",
    )
    parser.add_argument(
        "--audio",
        default=None,
        help="Audio path stored in the JSON. Default: audio/<episode>.m4a.",
    )
    parser.add_argument(
        "--offset",
        type=float,
        default=0.0,
        help="Shift every word timing by this many seconds (default: 0).",
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=None,
        help="Output JSON. Default: sync/<episode>.json.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    episode = args.episode.strip().strip("/")
    raw_path = RAW_ROOT / f"{episode}.txt"
    if not raw_path.exists():
        raise SystemExit(f"Raw transcript not found: {raw_path}")

    captions_path = args.captions or caption_cache_path(args.video_id)
    if not captions_path.exists():
        if args.no_fetch:
            raise SystemExit(f"Caption cache not found: {captions_path}")
        fetch_captions(args.video_id, captions_path)

    raw_words, paragraphs = parse_raw(
        raw_path.read_text(encoding="utf-8")
    )
    caption_words = load_caption_words(captions_path)
    audio = args.audio or f"audio/{episode}.m4a"

    payload = build_payload(
        episode=episode,
        video_id=args.video_id,
        audio=audio,
        raw_words=raw_words,
        paragraphs=paragraphs,
        caption_words=caption_words,
        offset=args.offset,
    )

    output = args.out or (SYNC_ROOT / f"{episode}.json")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(
        json.dumps(payload, ensure_ascii=False, indent=1) + "\n",
        encoding="utf-8",
    )

    stats = payload["stats"]
    print(f"Episode {episode}")
    print(f"  captions  {stats['caption_words']} words ({captions_path.name})")
    print(f"  raw       {stats['raw_words']} words")
    print(
        f"  exact     {stats['exact_matches']} "
        f"({stats['exact_ratio'] * 100:.1f}%)"
    )
    print(f"  fuzzy     {stats['fuzzy_matches']}")
    print(
        f"  interp.   {stats['interpolated']} "
        f"(longest run {stats['longest_interpolated_run']})"
    )
    print(
        f"  content   {payload['content_start']:.2f}s .. "
        f"{payload['content_end']:.2f}s"
    )
    print(f"  wrote     {output.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
