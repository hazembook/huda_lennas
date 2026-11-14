#!/usr/bin/env python3
"""Serve the repository for local reader previews, with HTTP Range support.

Python's built-in ``http.server`` does not implement Range requests, so an
``<audio>`` element cannot seek when served by it. This server supports single
byte ranges, which is enough for media playback.

Usage:
    python3 scripts/serve_reader.py
    python3 scripts/serve_reader.py --port 8080 --bind 0.0.0.0
    python3 scripts/serve_reader.py --episode 57-alhadid/01

Then open the printed reader URL. To preview from a phone over SSH without
exposing the server on the LAN, keep the default loopback bind and forward the
port from the phone:

    ssh -L 8080:127.0.0.1:8080 hazem@192.168.1.138
"""

from __future__ import annotations

import argparse
import os
import shutil
import sys
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


class RangeReader:
    """File wrapper that stops after the requested byte range."""

    def __init__(self, file_object, length: int):
        self.file = file_object
        self.remaining = length

    def read(self, amount: int = -1) -> bytes:
        if amount < 0 or amount > self.remaining:
            amount = self.remaining
        if amount <= 0:
            return b""
        data = self.file.read(amount)
        self.remaining -= len(data)
        return data

    def close(self) -> None:
        self.file.close()


class RangeHandler(SimpleHTTPRequestHandler):
    server_version = "HudaReader/1.0"

    def end_headers(self) -> None:
        self.send_header("Accept-Ranges", "bytes")
        super().end_headers()

    def parse_range(self, header: str, size: int) -> tuple[int, int]:
        if not header.startswith("bytes="):
            raise ValueError("unsupported range unit")
        specification = header[6:].strip()
        if "," in specification:
            raise ValueError("multiple ranges are not supported")

        first, separator, last = specification.partition("-")
        if not separator:
            raise ValueError("malformed range")

        if not first:
            suffix = int(last)
            if suffix <= 0:
                raise ValueError("empty suffix range")
            start = max(0, size - suffix)
            end = size - 1
        else:
            start = int(first)
            end = int(last) if last else size - 1

        if size <= 0 or start < 0 or start >= size or end < start:
            raise ValueError("range outside file")
        return start, min(end, size - 1)

    def send_head(self):
        path = self.translate_path(self.path)
        if os.path.isdir(path):
            return super().send_head()
        if not os.path.isfile(path):
            self.send_error(404, "File not found")
            return None

        try:
            file_object = open(path, "rb")
        except OSError:
            self.send_error(404, "File not found")
            return None

        stat = os.fstat(file_object.fileno())
        size = stat.st_size
        content_type = self.guess_type(path)
        range_header = self.headers.get("Range")

        if range_header:
            try:
                start, end = self.parse_range(range_header, size)
            except (ValueError, TypeError):
                file_object.close()
                self.send_response(416)
                self.send_header("Content-Range", f"bytes */{size}")
                self.send_header("Content-Length", "0")
                self.end_headers()
                return None

            self.send_response(206)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
            self.send_header("Content-Length", str(end - start + 1))
            self.send_header("Last-Modified", self.date_time_string(stat.st_mtime))
            self.send_header("Cache-Control", "no-cache")
            self.end_headers()
            file_object.seek(start)
            return RangeReader(file_object, end - start + 1)

        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(size))
        self.send_header("Last-Modified", self.date_time_string(stat.st_mtime))
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        return file_object

    def log_message(self, format: str, *args) -> None:
        # Keep media range requests out of the way; log only non-200/206.
        status = args[1] if len(args) > 1 else ""
        if str(status).startswith(("2", "3")):
            return
        super().log_message(format, *args)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Serve the repository with HTTP Range support."
    )
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument(
        "--bind",
        default="127.0.0.1",
        help="Address to bind (default: 127.0.0.1; use 0.0.0.0 for LAN access).",
    )
    parser.add_argument(
        "--episode",
        default=None,
        help="Reader episode to print, e.g. 57-alhadid/01.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    os.chdir(ROOT)

    if args.episode:
        reader = f"dist/reader/{args.episode.strip('/')}.html"
        if not (ROOT / reader).exists():
            print(
                f"Warning: {reader} does not exist yet. "
                "Run scripts/build_reader.py first.",
                file=sys.stderr,
            )
    else:
        index = ROOT / "dist" / "reader" / "index.html"
        if index.exists():
            reader = str(index.relative_to(ROOT))
        else:
            readers = sorted((ROOT / "dist" / "reader").glob("*/*.html"))
            reader = str(readers[0].relative_to(ROOT)) if readers else None

    server = ThreadingHTTPServer((args.bind, args.port), RangeHandler)
    host = "127.0.0.1" if args.bind in ("0.0.0.0", "::") else args.bind
    print(f"Serving {ROOT}")
    print(f"  http://{host}:{args.port}/")
    if reader:
        print(f"  http://{host}:{args.port}/{reader}")
    print("Press Ctrl+C to stop.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
