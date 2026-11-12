#!/usr/bin/env python3
"""Verify that a Typst episode preserves the raw transcript word-for-word.

The raw transcript in `RAWs/` is canonical. This script strips Typst markup,
ignores Arabic diacritics/punctuation/orthographic spelling differences, and
reports any remaining word-level differences.

Usage:
    python3 scripts/verify_fidelity.py
    python3 scripts/verify_fidelity.py --episode 57-alhadid/01
    python3 scripts/verify_fidelity.py --episode 57-alhadid/01 --context 5

Exit code 0 when every episode matches; 1 when any content difference exists.
"""

from __future__ import annotations

import argparse
import difflib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW_ROOT = ROOT / "RAWs" / "surahs"
TYP_ROOT = ROOT / "surahs"

# Arabic combining marks, Quranic annotation marks, and tatweel.
DIACRITICS = re.compile(
    "[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u08D3-\u08E1\u08E3-\u08FF]"
)

# Punctuation, verse separators, and quotation/bracket marks. Removing these
# means formatting-only changes do not produce false positives.
PUNCT = re.compile(
    r"["
    r"،؛؟.,:!\"'«»“”‘’()\[\]{}<>/\\|@#$%^&*_+=~`\-"
    r"\u060C\u061B\u061F\u066A-\u066D\u06D4\u06DD\u06DE\u06E9"
    r"\u2010-\u2015\u2026\u00AB\u00BB\uFD3E\uFD3F"
    r"]"
)

TRANSLATION = str.maketrans(
    {
        "أ": "ا",
        "إ": "ا",
        "آ": "ا",
        "ٱ": "ا",
        "ى": "ي",
        "ئ": "ي",
        "ؤ": "و",
        "ء": "",
        "ة": "ه",
        "ک": "ك",
        "ی": "ي",
    }
)


def strip_comments(text: str) -> str:
    return re.sub(r"(?m)//.*$", "", text)


def remove_call_command(text: str, command: str) -> str:
    """Remove `#command` or `#command(...)` including balanced parentheses."""
    pattern = re.compile(rf"#{command}\b")
    while True:
        match = pattern.search(text)
        if not match:
            return text

        index = match.end()
        while index < len(text) and text[index] in " \t":
            index += 1
        if index < len(text) and text[index] == "(":
            depth = 1
            index += 1
            while index < len(text) and depth:
                if text[index] == "(":
                    depth += 1
                elif text[index] == ")":
                    depth -= 1
                index += 1
        text = text[: match.start()] + " " + text[index:]


def unwrap_bracket_command(text: str, command: str) -> str:
    """Replace `#command(...)[content]` with `content`, preserving newlines."""
    pattern = re.compile(rf"#{command}(?:\([^)]*\))?\[")
    while True:
        match = pattern.search(text)
        if not match:
            return text

        start = match.end()
        depth = 1
        index = start
        while index < len(text):
            char = text[index]
            if char == "[":
                depth += 1
            elif char == "]":
                depth -= 1
                if depth == 0:
                    break
            index += 1

        if depth != 0:
            # Unbalanced markup: leave the rest alone rather than crashing.
            return text

        content = text[start:index]
        text = text[: match.start()] + " " + content + " " + text[index + 1 :]


def strip_typst(text: str) -> str:
    text = strip_comments(text)
    text = re.sub(r"(?m)^[ \t]*#import\b.*$", "", text)
    text = re.sub(r"(?m)^[ \t]*=+.*$", "", text)
    for command in ("v", "line", "pagebreak", "separator"):
        text = remove_call_command(text, command)

    for command in (
        "quran",
        "hadith",
        "strong",
        "emph",
        "text",
        "underline",
        "strike",
        "smallcaps",
        "align",
    ):
        text = unwrap_bracket_command(text, command)

    # Any remaining Typst command is not transcript content.
    text = re.sub(r"#[A-Za-z][A-Za-z0-9_]*\s*(?:\([^)]*\))?", " ", text)
    text = text.replace("[", " ").replace("]", " ")
    text = text.replace("*", " ").replace("~", " ")
    text = re.sub(r"\\([\\{}\[\]*_#])", r"\1", text)
    text = re.sub(r"(?m)^[ \t]*(?:[-+•]|\d+[.)])[ \t]+", " ", text)
    return text


def normalize_line(text: str) -> str:
    # List markers are layout, not transcript content.
    text = re.sub(r"^[ \t]*(?:[-+•]|\d+[.)])[ \t]+", " ", text)
    text = DIACRITICS.sub("", text)
    text = text.replace("\u0640", "")
    text = PUNCT.sub(" ", text)
    text = text.translate(TRANSLATION)
    return re.sub(r"\s+", " ", text).strip()


def tokenize(text: str, is_typst: bool = False) -> tuple[list[str], list[int]]:
    source = strip_typst(text) if is_typst else text
    tokens: list[str] = []
    lines: list[int] = []
    for line_number, line in enumerate(source.splitlines(), 1):
        for token in normalize_line(line).split():
            tokens.append(token)
            lines.append(line_number)
    return tokens, lines


def merged_blocks(
    raw_tokens: list[str], typ_tokens: list[str], gap: int
) -> list[tuple[str, int, int, int, int]]:
    matcher = difflib.SequenceMatcher(None, raw_tokens, typ_tokens, autojunk=False)
    blocks = [op for op in matcher.get_opcodes() if op[0] != "equal"]
    merged: list[tuple[str, int, int, int, int]] = []
    for tag, raw_start, raw_end, typ_start, typ_end in blocks:
        if merged:
            previous = merged[-1]
            if (
                raw_start - previous[2] <= gap
                and typ_start - previous[4] <= gap
            ):
                previous_tag = previous[0]
                merged[-1] = (
                    previous_tag if previous_tag == tag else "replace",
                    previous[1],
                    raw_end,
                    previous[3],
                    typ_end,
                )
                continue
        merged.append((tag, raw_start, raw_end, typ_start, typ_end))
    return merged


def span_text(
    tokens: list[str],
    lines: list[int],
    start: int,
    end: int,
    context: int,
    max_chars: int,
) -> str:
    if not tokens:
        return "(empty)"
    left = max(0, start - context)
    right = min(len(tokens), end + context)
    text = " ".join(tokens[left:right])
    if len(text) > max_chars:
        text = text[: max_chars - 1] + "…"
    return text


def line_range(lines: list[int], start: int, end: int) -> str:
    if not lines:
        return "?"
    if start >= len(lines):
        return f"L{lines[-1]}"
    if end <= start:
        return f"L{lines[start]}"
    first = lines[start]
    last = lines[end - 1] if end - 1 < len(lines) else lines[-1]
    return f"L{first}" if first == last else f"L{first}-L{last}"


def compare(
    raw_path: Path,
    typ_path: Path,
    merge_gap: int,
    context: int,
    max_chars: int,
    max_blocks: int,
) -> bool:
    raw_text = raw_path.read_text(encoding="utf-8")
    typ_text = typ_path.read_text(encoding="utf-8")
    raw_tokens, raw_lines = tokenize(raw_text)
    typ_tokens, typ_lines = tokenize(typ_text, is_typst=True)

    blocks = merged_blocks(raw_tokens, typ_tokens, merge_gap)
    label = f"{raw_path.parent.name}/{raw_path.stem}"
    changed_raw = sum(end - start for _, start, end, _, _ in blocks)
    changed_typ = sum(end - start for _, _, _, start, end in blocks)

    if not blocks:
        print(f"PASS  {label}  ({len(raw_tokens)} words, exact match)")
        return True

    print(
        f"FAIL  {label}  raw={len(raw_tokens)} typ={len(typ_tokens)} "
        f"delta={len(typ_tokens) - len(raw_tokens):+d} "
        f"blocks={len(blocks)} changed_raw={changed_raw} changed_typ={changed_typ}"
    )

    shown = blocks if max_blocks <= 0 else blocks[:max_blocks]
    for index, (tag, raw_start, raw_end, typ_start, typ_end) in enumerate(shown, 1):
        raw_range = line_range(raw_lines, raw_start, raw_end)
        typ_range = line_range(typ_lines, typ_start, typ_end)
        print(
            f"\n  [{index}] {tag.upper()}  raw {raw_range}  typ {typ_range}  "
            f"(-{raw_end - raw_start}/+{typ_end - typ_start})"
        )
        print(
            "      RAW: "
            + span_text(raw_tokens, raw_lines, raw_start, raw_end, context, max_chars)
        )
        print(
            "      TYP: "
            + span_text(typ_tokens, typ_lines, typ_start, typ_end, context, max_chars)
        )

    if max_blocks > 0 and len(blocks) > max_blocks:
        print(f"\n  … {len(blocks) - max_blocks} more block(s) not shown")
    return False


def discover_episodes() -> list[tuple[Path, Path]]:
    episodes: list[tuple[Path, Path]] = []
    for raw_path in sorted(RAW_ROOT.glob("*/*.txt")):
        typ_path = TYP_ROOT / raw_path.parent.name / f"{raw_path.stem}.typ"
        if typ_path.exists():
            episodes.append((raw_path, typ_path))
        else:
            print(f"SKIP  {raw_path.parent.name}/{raw_path.stem}: missing {typ_path}")
    return episodes


def parse_episode(value: str) -> tuple[Path, Path]:
    value = value.strip().strip("/")
    if value.endswith(".txt"):
        raw_path = Path(value)
        if not raw_path.is_absolute():
            raw_path = ROOT / raw_path
    else:
        parts = value.split("/")
        if len(parts) == 2:
            raw_path = RAW_ROOT / parts[0] / f"{parts[1]}.txt"
        elif len(parts) == 3 and parts[0] == "RAWs":
            raw_path = ROOT / value
        else:
            raise SystemExit(
                f"Invalid --episode value: {value!r}. Use e.g. 57-alhadid/01"
            )
    typ_path = TYP_ROOT / raw_path.parent.name / f"{raw_path.stem}.typ"
    return raw_path, typ_path


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Compare raw transcripts with Typst episodes, ignoring markup."
    )
    parser.add_argument(
        "--episode",
        action="append",
        default=None,
        help="Episode to check, e.g. 57-alhadid/01. Repeatable. Default: all.",
    )
    parser.add_argument(
        "--merge-gap",
        type=int,
        default=3,
        help="Merge difference blocks separated by at most this many equal words (default: 3).",
    )
    parser.add_argument(
        "--context",
        type=int,
        default=0,
        help="Equal words of context to show around each difference (default: 0).",
    )
    parser.add_argument(
        "--max-chars",
        type=int,
        default=700,
        help="Maximum characters per RAW/TYP line (default: 700).",
    )
    parser.add_argument(
        "--max-blocks",
        type=int,
        default=0,
        help="Maximum blocks to print per episode (default: all).",
    )
    args = parser.parse_args()

    if args.episode:
        episodes = [parse_episode(value) for value in args.episode]
    else:
        episodes = discover_episodes()

    if not episodes:
        print("No episode pairs found.")
        return 1

    results = [
        compare(
            raw_path,
            typ_path,
            args.merge_gap,
            args.context,
            args.max_chars,
            args.max_blocks,
        )
        for raw_path, typ_path in episodes
    ]

    failed = sum(1 for result in results if not result)
    print(f"\n{len(results) - failed}/{len(results)} episode(s) passed.")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
