#!/usr/bin/env python3
"""Build a standalone RTL HTML reader from a timing JSON file.

The reader displays the canonical raw transcript, highlights the word being
spoken, seeks when a word is clicked, and follows the audio automatically.
The timing JSON is produced by ``scripts/align_youtube.py``.

Usage:
    python3 scripts/build_reader.py --episode 57-alhadid/01
    python3 scripts/build_reader.py --episode 57-alhadid/01 \
        --out dist/reader/01.html --audio-url ../../audio/57-alhadid/01.m4a
"""

from __future__ import annotations

import argparse
import html
import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SYNC_ROOT = ROOT / "sync"


def render_paragraphs(payload: dict) -> str:
    words = payload["words"]
    parts: list[str] = []
    list_open = False

    for paragraph in payload["paragraphs"]:
        start = int(paragraph["start"])
        end = int(paragraph["end"])
        pieces: list[str] = []

        for index in range(start, end):
            word = words[index]
            text = word["text"]
            if text == "*":
                pieces.append('<span class="sep" aria-hidden="true">۝</span>')
                continue
            escaped = html.escape(text)
            if word["alignable"]:
                pieces.append(f'<span class="w" data-i="{index}">{escaped}</span>')
            else:
                pieces.append(f'<span class="mark">{escaped}</span>')

        content = " ".join(pieces)
        if paragraph["type"] == "li":
            if not list_open:
                parts.append('<ul class="items">')
                list_open = True
            parts.append(f"<li>{content}</li>")
        else:
            if list_open:
                parts.append("</ul>")
                list_open = False
            parts.append(f"<p>{content}</p>")

    if list_open:
        parts.append("</ul>")

    return "\n".join(parts)


def surah_and_council(title: str, episode: str) -> tuple[str, str]:
    surah_match = re.search(r"سورة\s+([^\s(]+)", title)
    surah = f"سورة {surah_match.group(1)}" if surah_match else episode
    council = title.split(":", 1)[0].strip() if ":" in title else ""
    return surah, council


def format_duration(seconds: float) -> str:
    seconds = max(0, int(round(seconds)))
    hours, remainder = divmod(seconds, 3600)
    minutes, seconds = divmod(remainder, 60)
    if hours:
        return f"{hours}:{minutes:02d}:{seconds:02d}"
    return f"{minutes}:{seconds:02d}"


def html_page(payload: dict, body: str, audio_url: str) -> str:
    title = payload["title"]
    surah, council = surah_and_council(title, payload["episode"])
    crumb = " · ".join(part for part in (surah, council) if part)
    video_url = f"https://www.youtube.com/watch?v={payload['video_id']}"
    data_json = json.dumps(
        payload, ensure_ascii=False, separators=(",", ":")
    ).replace("</", "<\\/")
    data_json = data_json.replace("\u2028", "\\u2028").replace("\u2029", "\\u2029")

    template = """<!doctype html>
<html lang="ar" dir="rtl" translate="no">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="google" content="notranslate">
<title>__TITLE__</title>
<style>
:root {
  --paper: #f6f1e7;
  --paper-soft: #fbf8f1;
  --ink: #211b14;
  --muted: #7d6a52;
  --line: #e1d4c0;
  --accent: #8a5a2b;
  --accent-dark: #6b4220;
  --highlight: #f1d28f;
  --highlight-soft: #eadfc9;
}
* { box-sizing: border-box; }
html { scroll-behavior: auto; }
body {
  margin: 0;
  background: var(--paper);
  color: var(--ink);
  font-family: "Amiri", "Amiri Quran", "Scheherazade New", "Noto Naskh Arabic", "Traditional Arabic", serif;
  font-size: 1.45rem;
  line-height: 2.05;
}
.masthead {
  display: flex;
  justify-content: space-between;
  align-items: baseline;
  gap: 1rem;
  padding: 1rem clamp(1rem, 4vw, 3rem) .8rem;
  border-bottom: 1px solid var(--line);
  background: rgba(246, 241, 231, .94);
}
.brand {
  color: var(--accent-dark);
  font-size: 1.35rem;
  font-weight: 700;
  letter-spacing: .02em;
}
.crumb {
  color: var(--muted);
  font-family: "Segoe UI", Tahoma, sans-serif;
  font-size: .95rem;
}
.page {
  max-width: 52rem;
  margin: 0 auto;
  padding: 2.2rem clamp(1rem, 4vw, 2rem) 11rem;
}
h1 {
  margin: 0 0 .9rem;
  color: #3a2a18;
  font-size: clamp(1.7rem, 3.5vw, 2.5rem);
  line-height: 1.45;
}
.lede {
  margin: 0 0 1.1rem;
  color: #6d5b45;
  font-family: "Segoe UI", Tahoma, sans-serif;
  font-size: 1.02rem;
  line-height: 1.9;
}
.note {
  margin: 0 0 2rem;
  padding: .8rem 1rem;
  border-inline-start: 3px solid #d8b477;
  background: #f1e7d5;
  color: #6b563d;
  font-family: "Segoe UI", Tahoma, sans-serif;
  font-size: .88rem;
  line-height: 1.8;
  border-radius: .35rem;
}
article p, article li {
  margin: 0 0 1.35rem;
  text-align: justify;
  text-justify: inter-word;
}
article ul.items {
  margin: 0 0 1.35rem;
  padding-inline-start: 1.7rem;
}
article li { margin-bottom: .5rem; }
.w {
  cursor: pointer;
  border-radius: .2em;
  padding: 0 .05em;
  transition: background-color .12s ease, color .12s ease;
}
.w:hover { background: var(--highlight-soft); }
.w.active {
  background: var(--highlight);
  color: #2a1c0c;
  box-shadow: 0 0 0 2px var(--highlight);
}
.mark { color: #8a6a3f; }
.sep {
  color: #b08a55;
  font-size: .9em;
  padding: 0 .3em;
}
.source {
  margin-top: 2.5rem;
  padding-top: 1rem;
  border-top: 1px solid var(--line);
  color: var(--muted);
  font-family: "Segoe UI", Tahoma, sans-serif;
  font-size: .88rem;
}
.source a { color: var(--accent-dark); }
.player {
  position: fixed;
  inset-inline: 0;
  bottom: 0;
  z-index: 20;
  border-top: 1px solid #ddcfba;
  background: rgba(255, 252, 246, .97);
  box-shadow: 0 -8px 30px rgba(60, 40, 20, .08);
  backdrop-filter: blur(10px);
}
.player-inner {
  display: grid;
  grid-template-columns: auto 1fr auto;
  grid-template-areas: "play track tools";
  gap: .55rem 1rem;
  align-items: center;
  max-width: 52rem;
  margin: 0 auto;
  padding: .65rem clamp(1rem, 4vw, 2rem) max(.8rem, env(safe-area-inset-bottom));
  font-family: "Segoe UI", Tahoma, sans-serif;
}
.play {
  grid-area: play;
  width: 3rem;
  height: 3rem;
  border: 0;
  border-radius: 50%;
  background: var(--accent);
  color: #fff;
  font-size: 1.05rem;
  line-height: 1;
  cursor: pointer;
  display: grid;
  place-items: center;
  transition: background-color .15s ease;
}
.play:hover { background: var(--accent-dark); }
.play:focus-visible, .ghost:focus-visible, select:focus-visible, input:focus-visible, .timeline:focus-visible {
  outline: 3px solid #c99a5b;
  outline-offset: 2px;
}
.track { grid-area: track; min-width: 0; }
.timeline {
  position: relative;
  height: 9px;
  border-radius: 999px;
  background: #e6dac8;
  cursor: pointer;
  touch-action: none;
}
.timeline .fill {
  position: absolute;
  inset-block: 0;
  right: 0;
  width: 0;
  border-radius: 999px;
  background: var(--accent);
}
.times {
  display: flex;
  justify-content: space-between;
  gap: 1rem;
  margin-top: .25rem;
  color: #8a7458;
  font-size: .76rem;
  font-variant-numeric: tabular-nums;
}
.tools {
  grid-area: tools;
  display: flex;
  align-items: center;
  gap: .7rem;
  color: #6b563d;
  font-size: .82rem;
  white-space: nowrap;
}
.tool { display: inline-flex; align-items: center; gap: .35rem; }
select {
  border: 1px solid #d8c8b0;
  border-radius: .35rem;
  background: #fffdf8;
  color: #4b3924;
  padding: .2rem .3rem;
  font: inherit;
}
.ghost {
  border: 1px solid #d8c8b0;
  border-radius: .4rem;
  background: transparent;
  color: #6b4a26;
  padding: .3rem .55rem;
  font: inherit;
  cursor: pointer;
}
.ghost:hover { background: #f1e7d5; }
.restore {
  grid-column: 1 / -1;
  display: none;
  color: #7a5a32;
  font-size: .78rem;
}
.restore.show { display: block; }
@media (max-width: 760px) {
  body { font-size: 1.3rem; line-height: 1.95; }
  .masthead { align-items: flex-start; flex-direction: column; gap: .2rem; }
  .player-inner {
    grid-template-columns: auto 1fr;
    grid-template-areas: "play track" "tools tools";
    gap: .45rem .8rem;
  }
  .tools { justify-content: space-between; flex-wrap: wrap; }
  .page { padding-bottom: 12rem; }
}
@media print {
  .player, .note { display: none; }
  body { background: #fff; font-size: 12pt; }
  .w { background: none !important; box-shadow: none !important; }
}
</style>
</head>
<body>
<header class="masthead">
  <div class="brand">هُدًى لِّلنَّاسِ</div>
  <div class="crumb">__CRUMB__</div>
</header>

<main class="page">
  <h1>__TITLE__</h1>
  <p class="lede">النص الكامل للمجلس، مع تتبع صوتي كلمة بكلمة. اضغط على أي كلمة للانتقال إلى موضعها في التسجيل.</p>
  <p class="note">التوقيتات مستخرجة تلقائياً من الترجمة العربية التلقائية على يوتيوب، وقد تنحرف بعشرات الأجزاء من الثانية. النص المعروض هو نص التفريغ الأصلي، وليس نص الترجمة.</p>
  <article id="text">
__BODY__
  </article>
  <footer class="source">
    المصدر: <a href="__VIDEO_URL__" target="_blank" rel="noopener">الحلقة على يوتيوب</a>.
    مدة المادة الصوتية: <span id="meta-duration">—</span>.
  </footer>
</main>

<div class="player" role="region" aria-label="مشغل الصوت">
  <div class="player-inner">
    <button id="play" class="play" aria-label="تشغيل">▶</button>
    <div class="track">
      <div id="timeline" class="timeline" role="slider" tabindex="0"
           aria-label="موضع التشغيل" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0">
        <div id="fill" class="fill"></div>
      </div>
      <div class="times"><span id="clock">0:00</span><span id="total">—</span></div>
    </div>
    <div class="tools">
      <label class="tool">السرعة
        <select id="speed">
          <option value="0.75">0.75×</option>
          <option value="1" selected>1×</option>
          <option value="1.25">1.25×</option>
          <option value="1.5">1.5×</option>
          <option value="1.75">1.75×</option>
          <option value="2">2×</option>
        </select>
      </label>
      <label class="tool"><input type="checkbox" id="follow" checked> تتبع القراءة</label>
      <button id="restart" class="ghost">من البداية</button>
    </div>
    <div id="restore" class="restore" role="status"></div>
  </div>
</div>

<audio id="audio" preload="metadata" src="__AUDIO_URL__"></audio>

<script>
const DATA = __DATA__;
const words = DATA.words;
const audio = document.getElementById('audio');
const playBtn = document.getElementById('play');
const timeline = document.getElementById('timeline');
const fill = document.getElementById('fill');
const clock = document.getElementById('clock');
const total = document.getElementById('total');
const speed = document.getElementById('speed');
const follow = document.getElementById('follow');
const restart = document.getElementById('restart');
const restore = document.getElementById('restore');

const seekable = [];
const spans = new Array(words.length);
words.forEach((word, index) => {
  if (word.alignable) seekable.push({ index, start: word.start, end: word.end });
});
document.querySelectorAll('.w').forEach((element) => {
  spans[Number(element.dataset.i)] = element;
});

let active = -1;
let lastScroll = -1e9;
let saveTimer = null;
const storageKey = 'huda-sync:' + DATA.episode;

function formatTime(value) {
  if (!isFinite(value) || value < 0) value = 0;
  const seconds = Math.floor(value);
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  const rest = seconds % 60;
  if (hours > 0) {
    return hours + ':' + String(minutes).padStart(2, '0') + ':' + String(rest).padStart(2, '0');
  }
  return minutes + ':' + String(rest).padStart(2, '0');
}

function findActive(time) {
  let low = 0;
  let high = seekable.length - 1;
  let answer = -1;
  while (low <= high) {
    const middle = (low + high) >> 1;
    if (seekable[middle].start <= time) {
      answer = middle;
      low = middle + 1;
    } else {
      high = middle - 1;
    }
  }
  if (answer < 0) return -1;
  const item = seekable[answer];
  if (time > item.end + 0.8) return -1;
  return item.index;
}

function ensureVisible(element) {
  if (!follow.checked) return;
  const rect = element.getBoundingClientRect();
  const top = 90;
  const bottom = window.innerHeight - 140;
  if (rect.top >= top && rect.bottom <= bottom) return;
  const now = performance.now();
  if (now - lastScroll < 700) return;
  lastScroll = now;
  const block = element.closest('p, li');
  if (block && block.getBoundingClientRect().height < window.innerHeight * 0.55) {
    block.scrollIntoView({ block: 'center', behavior: 'auto' });
  } else {
    element.scrollIntoView({ block: 'center', behavior: 'auto' });
  }
}

function setActive(index) {
  if (index === active) return;
  if (active >= 0 && spans[active]) spans[active].classList.remove('active');
  active = index;
  if (active >= 0 && spans[active]) {
    spans[active].classList.add('active');
    ensureVisible(spans[active]);
  }
}

function update() {
  const time = audio.currentTime || 0;
  const duration = isFinite(audio.duration) && audio.duration > 0
    ? audio.duration
    : (DATA.content_end + 30);
  setActive(findActive(time));
  fill.style.width = Math.min(100, Math.max(0, time / duration * 100)) + '%';
  clock.textContent = formatTime(time);
  timeline.setAttribute('aria-valuenow', String(Math.round(time)));
  timeline.setAttribute('aria-valuemax', String(Math.round(duration)));
}

function loop() {
  update();
  if (!audio.paused) requestAnimationFrame(loop);
}

function savePosition() {
  try {
    localStorage.setItem(storageKey, String(audio.currentTime || 0));
  } catch (error) {
    /* Storage can be unavailable in private mode. */
  }
}

function scheduleSave() {
  if (saveTimer !== null) return;
  saveTimer = setTimeout(() => {
    saveTimer = null;
    savePosition();
  }, 2500);
}

playBtn.addEventListener('click', () => {
  if (audio.paused) {
    audio.play().catch(() => {});
  } else {
    audio.pause();
  }
});

audio.addEventListener('play', () => {
  playBtn.textContent = '❚❚';
  playBtn.setAttribute('aria-label', 'إيقاف مؤقت');
  loop();
});

audio.addEventListener('pause', () => {
  playBtn.textContent = '▶';
  playBtn.setAttribute('aria-label', 'تشغيل');
  update();
  savePosition();
});

audio.addEventListener('timeupdate', () => {
  if (audio.paused) update();
  scheduleSave();
});

audio.addEventListener('seeked', update);

audio.addEventListener('loadedmetadata', () => {
  total.textContent = formatTime(audio.duration);
  document.getElementById('meta-duration').textContent = formatTime(audio.duration);

  const hashMatch = location.hash.match(/t=([\\d.]+)/);
  let startAt = hashMatch ? Number(hashMatch[1]) : 0;
  if (!startAt) {
    try {
      const saved = Number(localStorage.getItem(storageKey) || 0);
      if (saved > 5 && saved < audio.duration - 10) {
        startAt = saved;
        restore.textContent = 'تم الاستئناف من ' + formatTime(saved) + ' — استخدم زر «من البداية» للعودة.';
        restore.classList.add('show');
      }
    } catch (error) {
      /* Ignore storage errors. */
    }
  }
  if (startAt > 0 && startAt < audio.duration) {
    audio.currentTime = startAt;
  }
  update();
  if (document.fonts && document.fonts.ready) {
    document.fonts.ready.then(() => {
      lastScroll = -1e9;
      update();
    });
  }
});

document.getElementById('text').addEventListener('click', (event) => {
  const element = event.target.closest('.w');
  if (!element) return;
  const word = words[Number(element.dataset.i)];
  audio.currentTime = Math.max(0, word.start + 0.01);
  update();
  audio.play().catch(() => {});
});

function seekFromPointer(event) {
  const rect = timeline.getBoundingClientRect();
  const ratio = Math.min(1, Math.max(0, (rect.right - event.clientX) / rect.width));
  const duration = isFinite(audio.duration) ? audio.duration : 0;
  if (duration > 0) {
    audio.currentTime = ratio * duration;
    update();
  }
}

timeline.addEventListener('pointerdown', (event) => {
  timeline.setPointerCapture(event.pointerId);
  seekFromPointer(event);
});
timeline.addEventListener('pointermove', (event) => {
  if (timeline.hasPointerCapture(event.pointerId)) seekFromPointer(event);
});
timeline.addEventListener('pointerup', (event) => {
  timeline.releasePointerCapture(event.pointerId);
});
timeline.addEventListener('keydown', (event) => {
  if (event.key === 'ArrowRight') {
    audio.currentTime = Math.min(audio.duration || 0, audio.currentTime + 5);
    event.preventDefault();
  } else if (event.key === 'ArrowLeft') {
    audio.currentTime = Math.max(0, audio.currentTime - 5);
    event.preventDefault();
  }
});

restart.addEventListener('click', () => {
  audio.currentTime = 0;
  restore.classList.remove('show');
  try { localStorage.removeItem(storageKey); } catch (error) {}
  update();
  audio.play().catch(() => {});
});

speed.addEventListener('change', () => {
  audio.playbackRate = Number(speed.value);
  try { localStorage.setItem(storageKey + ':speed', speed.value); } catch (error) {}
});

follow.addEventListener('change', () => {
  try { localStorage.setItem(storageKey + ':follow', follow.checked ? '1' : '0'); } catch (error) {}
});

try {
  const savedSpeed = localStorage.getItem(storageKey + ':speed');
  if (savedSpeed) {
    speed.value = savedSpeed;
    audio.playbackRate = Number(savedSpeed);
  }
  if (localStorage.getItem(storageKey + ':follow') === '0') follow.checked = false;
} catch (error) {
  /* Ignore storage errors. */
}

document.addEventListener('keydown', (event) => {
  const tag = (event.target.tagName || '').toLowerCase();
  if (tag === 'select' || tag === 'input' || tag === 'button' || tag === 'textarea') return;
  if (event.code === 'Space') {
    event.preventDefault();
    playBtn.click();
  } else if (event.key === 'ArrowRight') {
    audio.currentTime = Math.min(audio.duration || 0, audio.currentTime + 5);
  } else if (event.key === 'ArrowLeft') {
    audio.currentTime = Math.max(0, audio.currentTime - 5);
  }
});

window.addEventListener('pagehide', savePosition);
</script>
</body>
</html>
"""

    return (
        template.replace("__TITLE__", html.escape(title))
        .replace("__CRUMB__", html.escape(crumb))
        .replace("__BODY__", body)
        .replace("__VIDEO_URL__", video_url)
        .replace("__DATA__", data_json)
        .replace("__AUDIO_URL__", html.escape(audio_url, quote=True))
    )


def build_reader(
    sync_path: Path, output: Path, audio_url_override: str | None = None
) -> dict:
    payload = json.loads(sync_path.read_text(encoding="utf-8"))
    output.parent.mkdir(parents=True, exist_ok=True)

    if audio_url_override:
        audio_url = audio_url_override
    else:
        audio_path = ROOT / payload["audio"]
        audio_url = os.path.relpath(audio_path, output.parent).replace(os.sep, "/")

    body = render_paragraphs(payload)
    page = html_page(payload, body, audio_url)
    output.write_text(page, encoding="utf-8")
    return payload


def collect_entries() -> list[tuple[Path, dict]]:
    entries: list[tuple[Path, dict]] = []
    for sync_path in sorted(SYNC_ROOT.glob("*/*.json")):
        try:
            payload = json.loads(sync_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            continue
        entries.append((sync_path, payload))
    return entries


def build_index(entries: list[tuple[Path, dict]]) -> tuple[Path, int] | None:
    reader_dir = ROOT / "dist" / "reader"
    cards_by_surah: dict[str, list[str]] = {}

    for _, payload in entries:
        episode = payload["episode"]
        if not (reader_dir / f"{episode}.html").exists():
            continue

        surah, council = surah_and_council(payload["title"], episode)
        title = payload["title"]
        short_title = title.split(":", 1)[1].strip() if ":" in title else title
        stats = payload.get("stats", {})
        exact = float(stats.get("exact_ratio", 0.0)) * 100
        words = len(payload["words"])
        duration = format_duration(float(payload.get("content_end", 0.0)))

        card = (
            f'<a class="card" href="{html.escape(episode, quote=True)}.html">'
            f'<div class="kicker">{html.escape(council)}</div>'
            f'<div class="card-title">{html.escape(short_title)}</div>'
            f'<div class="meta"><span>{duration}</span>'
            f"<span>{words:,} كلمة</span>"
            f"<span>تطابق {exact:.1f}%</span></div>"
            "</a>"
        )
        cards_by_surah.setdefault(surah, []).append(card)

    if not cards_by_surah:
        return None

    sections: list[str] = []
    for surah, cards in cards_by_surah.items():
        sections.append(
            f'<section><h2>{html.escape(surah)}</h2>'
            f'<div class="grid">{"".join(cards)}</div></section>'
        )

    count = sum(len(cards) for cards in cards_by_surah.values())
    count_label = "مجلس واحد" if count == 1 else f"{count} مجالس"

    template = """<!doctype html>
<html lang="ar" dir="rtl" translate="no">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="google" content="notranslate">
<title>القراءة الصوتية — هُدًى لِّلنَّاسِ</title>
<style>
:root {
  --paper: #f6f1e7;
  --ink: #211b14;
  --muted: #7d6a52;
  --line: #e1d4c0;
  --accent: #8a5a2b;
  --accent-dark: #6b4220;
}
* { box-sizing: border-box; }
body {
  margin: 0;
  background: var(--paper);
  color: var(--ink);
  font-family: "Amiri", "Amiri Quran", "Scheherazade New", "Noto Naskh Arabic", "Traditional Arabic", serif;
  font-size: 1.2rem;
  line-height: 1.9;
}
.masthead {
  display: flex;
  justify-content: space-between;
  align-items: baseline;
  gap: 1rem;
  padding: 1rem clamp(1rem, 4vw, 3rem) .8rem;
  border-bottom: 1px solid var(--line);
}
.brand { color: var(--accent-dark); font-size: 1.35rem; font-weight: 700; }
.crumb {
  color: var(--muted);
  font-family: "Segoe UI", Tahoma, sans-serif;
  font-size: .9rem;
}
.page {
  max-width: 58rem;
  margin: 0 auto;
  padding: 2.4rem clamp(1rem, 4vw, 2rem) 4rem;
}
h1 {
  margin: 0 0 .7rem;
  color: #3a2a18;
  font-size: clamp(1.9rem, 4vw, 2.8rem);
  line-height: 1.4;
}
.lede {
  margin: 0 0 1rem;
  color: #6d5b45;
  font-family: "Segoe UI", Tahoma, sans-serif;
  font-size: 1rem;
  line-height: 1.9;
}
.note {
  margin: 0 0 2.2rem;
  padding: .75rem 1rem;
  border-inline-start: 3px solid #d8b477;
  background: #f1e7d5;
  color: #6b563d;
  font-family: "Segoe UI", Tahoma, sans-serif;
  font-size: .86rem;
  line-height: 1.8;
  border-radius: .35rem;
}
section { margin-bottom: 2rem; }
h2 {
  margin: 0 0 .8rem;
  color: var(--accent-dark);
  font-size: 1.35rem;
  font-weight: 700;
}
.grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(17rem, 1fr));
  gap: .9rem;
}
.card {
  display: block;
  padding: 1rem 1.1rem;
  border: 1px solid var(--line);
  border-radius: .55rem;
  background: #fbf8f1;
  color: inherit;
  text-decoration: none;
  transition: border-color .15s ease, background-color .15s ease, transform .15s ease;
}
.card:hover, .card:focus-visible {
  border-color: #c99a5b;
  background: #fffdf8;
  transform: translateY(-2px);
  outline: none;
}
.kicker {
  color: var(--muted);
  font-family: "Segoe UI", Tahoma, sans-serif;
  font-size: .78rem;
  margin-bottom: .25rem;
}
.card-title {
  color: #3a2a18;
  font-size: 1.12rem;
  line-height: 1.6;
  margin-bottom: .5rem;
}
.meta {
  display: flex;
  flex-wrap: wrap;
  gap: .25rem .8rem;
  color: #8a7458;
  font-family: "Segoe UI", Tahoma, sans-serif;
  font-size: .76rem;
}
@media (max-width: 600px) {
  .masthead { flex-direction: column; gap: .2rem; }
  .page { padding-top: 1.8rem; }
}
</style>
</head>
<body>
<header class="masthead">
  <div class="brand">هُدًى لِّلنَّاسِ</div>
  <div class="crumb">القراءة الصوتية · __COUNT__</div>
</header>
<main class="page">
  <h1>القراءة الصوتية</h1>
  <p class="lede">استمع إلى المجالس مع تتبع الكلمات. اضغط على أي كلمة في القارئ للانتقال إلى موضعها في التسجيل.</p>
  <p class="note">التوقيتات مولّدة من الترجمة العربية التلقائية على يوتيوب، وقد تنحرف بعشرات الأجزاء من الثانية. النص المعروض هو التفريغ الأصلي.</p>
  __SECTIONS__
</main>
</body>
</html>
"""

    output = reader_dir / "index.html"
    output.write_text(
        template.replace("__COUNT__", count_label).replace(
            "__SECTIONS__", "\n".join(sections)
        ),
        encoding="utf-8",
    )
    return output, count


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Build standalone HTML readers from timing JSON files."
    )
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument(
        "--episode",
        help="Episode path, e.g. 57-alhadid/01.",
    )
    group.add_argument(
        "--all",
        action="store_true",
        help="Build every sync/*/*.json reader and the index.",
    )
    parser.add_argument(
        "--sync",
        type=Path,
        default=None,
        help="Timing JSON for --episode. Default: sync/<episode>.json.",
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=None,
        help="Output HTML for --episode. Default: dist/reader/<episode>.html.",
    )
    parser.add_argument(
        "--audio-url",
        default=None,
        help="Override the audio URL written into the page.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()

    if args.all:
        if args.sync or args.out:
            raise SystemExit("--sync and --out cannot be combined with --all.")
        syncs = sorted(SYNC_ROOT.glob("*/*.json"))
        if not syncs:
            raise SystemExit(
                "No timing JSON found under sync/. "
                "Run scripts/align_youtube.py first."
            )
        for sync_path in syncs:
            episode = sync_path.relative_to(SYNC_ROOT).with_suffix("").as_posix()
            output = ROOT / "dist" / "reader" / f"{episode}.html"
            payload = build_reader(sync_path, output, args.audio_url)
            size_kb = output.stat().st_size / 1024
            print(
                f"Wrote {output.relative_to(ROOT)} ({size_kb:.0f} KB)  "
                f"{len(payload['words'])} words"
            )
    else:
        episode = args.episode.strip().strip("/")
        sync_path = args.sync or (SYNC_ROOT / f"{episode}.json")
        if not sync_path.exists():
            raise SystemExit(
                f"Timing JSON not found: {sync_path}\n"
                "Run scripts/align_youtube.py first."
            )
        output = args.out or (ROOT / "dist" / "reader" / f"{episode}.html")
        payload = build_reader(sync_path, output, args.audio_url)
        size_kb = output.stat().st_size / 1024
        print(f"Wrote {output.relative_to(ROOT)} ({size_kb:.0f} KB)")
        print(f"  words   {len(payload['words'])}")

    index = build_index(collect_entries())
    if index:
        index_path, count = index
        print(f"Wrote {index_path.relative_to(ROOT)} ({count} episode(s))")
    return 0


if __name__ == "__main__":
    sys.exit(main())
