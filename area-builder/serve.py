"""Serve output/ for local testing: areas.json, zips and the map preview.

    python serve.py              # http://localhost:8000
    python serve.py --port 8001

Unlike `python -m http.server` this supports HTTP Range requests (PMTiles needs
them) and sends CORS headers so the Flutter web app on another port can fetch.
"""
from __future__ import annotations

import argparse
import functools
import os
import re
from http import HTTPStatus
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from skibuild.config import OUTPUT_DIR, ROOT

TESTDATA_DIR = ROOT.parent / "testdata"
RANGE_RE = re.compile(r"bytes=(\d*)-(\d*)$")


class RangeHandler(SimpleHTTPRequestHandler):
    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        ".pmtiles": "application/octet-stream",
        ".geojson": "application/geo+json",
        ".pbf": "application/x-protobuf",
        ".json": "application/json",
    }

    def translate_path(self, path: str) -> str:
        # /testdata/... comes from the repo's testdata/ folder (GPX files for the preview).
        clean = path.split("?", 1)[0].split("#", 1)[0]
        if clean.startswith("/testdata/"):
            name = Path(clean[len("/testdata/"):]).name  # no sub-folders, no ".."
            return str(TESTDATA_DIR / name)
        return super().translate_path(path)

    def end_headers(self) -> None:
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Range")
        self.send_header("Access-Control-Expose-Headers", "Content-Length, Content-Range, Accept-Ranges")
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def do_OPTIONS(self) -> None:  # noqa: N802
        self.send_response(HTTPStatus.NO_CONTENT)
        self.end_headers()

    def send_head(self):
        header = self.headers.get("Range")
        path = Path(self.translate_path(self.path))
        if not header or not path.is_file():
            return super().send_head()
        m = RANGE_RE.match(header.strip())
        size = path.stat().st_size
        if not m or (m.group(1) == "" and m.group(2) == ""):
            self.send_error(HTTPStatus.REQUESTED_RANGE_NOT_SATISFIABLE)
            return None
        if m.group(1) == "":
            start, end = max(0, size - int(m.group(2))), size - 1
        else:
            start = int(m.group(1))
            end = min(int(m.group(2)) if m.group(2) else size - 1, size - 1)
        if start >= size or start > end:
            self.send_response(HTTPStatus.REQUESTED_RANGE_NOT_SATISFIABLE)
            self.send_header("Content-Range", f"bytes */{size}")
            self.end_headers()
            return None
        f = path.open("rb")
        f.seek(start)
        self._range_remaining = end - start + 1
        self.send_response(HTTPStatus.PARTIAL_CONTENT)
        self.send_header("Content-Type", self.guess_type(str(path)))
        self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
        self.send_header("Content-Length", str(self._range_remaining))
        self.end_headers()
        return f

    def copyfile(self, source, outputfile) -> None:
        remaining = getattr(self, "_range_remaining", None)
        if remaining is None:
            return super().copyfile(source, outputfile)
        while remaining > 0:
            chunk = source.read(min(65536, remaining))
            if not chunk:
                break
            outputfile.write(chunk)
            remaining -= len(chunk)
        self._range_remaining = None


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=int(os.environ.get("PORT", 8000)))
    ap.add_argument("--dir", default=str(OUTPUT_DIR))
    args = ap.parse_args()
    handler = functools.partial(RangeHandler, directory=args.dir)
    server = ThreadingHTTPServer(("0.0.0.0", args.port), handler)
    print(f"Serveert {args.dir} op http://localhost:{args.port}")
    print(f"  kaart bekijken: http://localhost:{args.port}/preview.html")
    print(f"  gebiedenlijst:  http://localhost:{args.port}/areas.json")
    print(f"  testdag:        http://localhost:{args.port}/preview.html?gpx=flachau-testdag.gpx")
    server.serve_forever()


if __name__ == "__main__":
    main()
