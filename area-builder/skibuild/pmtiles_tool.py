"""Downloads and runs the free `pmtiles` CLI (github.com/protomaps/go-pmtiles)."""
from __future__ import annotations

import io
import platform
import shutil
import subprocess
import urllib.request
import zipfile
import tarfile
from pathlib import Path

from .config import BIN_DIR, USER_AGENT

PMTILES_VERSION = "1.31.2"


def _asset_name() -> str:
    system = platform.system()
    machine = platform.machine().lower()
    arch = "arm64" if machine in ("arm64", "aarch64") else "x86_64"
    if system == "Windows":
        return f"go-pmtiles_{PMTILES_VERSION}_Windows_{arch}.zip"
    if system == "Darwin":
        return f"go-pmtiles-{PMTILES_VERSION}_Darwin_{arch}.zip"
    return f"go-pmtiles_{PMTILES_VERSION}_Linux_{arch}.tar.gz"


def ensure_pmtiles() -> Path:
    """Return a path to the pmtiles binary, downloading it into bin/ if needed."""
    exe = "pmtiles.exe" if platform.system() == "Windows" else "pmtiles"
    local = BIN_DIR / exe
    if local.exists():
        return local
    on_path = shutil.which("pmtiles")
    if on_path:
        return Path(on_path)

    asset = _asset_name()
    url = f"https://github.com/protomaps/go-pmtiles/releases/download/v{PMTILES_VERSION}/{asset}"
    print(f"pmtiles {PMTILES_VERSION} downloaden ...")
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=120) as r:
        data = r.read()
    BIN_DIR.mkdir(parents=True, exist_ok=True)
    if asset.endswith(".zip"):
        with zipfile.ZipFile(io.BytesIO(data)) as z:
            member = next(n for n in z.namelist() if Path(n).name == exe)
            local.write_bytes(z.read(member))
    else:
        with tarfile.open(fileobj=io.BytesIO(data)) as t:
            member = next(m for m in t.getmembers() if Path(m.name).name == exe)
            local.write_bytes(t.extractfile(member).read())
    local.chmod(0o755)
    return local


def extract(source_url: str, dest: Path, bbox: tuple[float, float, float, float],
            maxzoom: int | None = None) -> None:
    """Cut a bbox out of a (remote) PMTiles archive."""
    tool = ensure_pmtiles()
    dest.parent.mkdir(parents=True, exist_ok=True)
    cmd = [str(tool), "extract", source_url, str(dest),
           "--bbox=" + ",".join(str(v) for v in bbox)]
    if maxzoom is not None:
        cmd.append(f"--maxzoom={maxzoom}")
    subprocess.run(cmd, check=True)
