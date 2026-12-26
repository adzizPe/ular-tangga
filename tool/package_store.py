"""Kemas hanya materi listing dan berkas situs yang boleh dibaca publik."""
from pathlib import Path
import re
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
src = root / "play-store"
out = root / "build" / "listing"
out.mkdir(exist_ok=True, parents=True)
version = re.search(r"^version: ([0-9.]+)\+", (root / "pubspec.yaml").read_text(), re.M).group(1)


def package(name, entries):
    path = out / f"{name}-{version}.zip"
    with ZipFile(path, "w", compression=ZIP_DEFLATED, compresslevel=3) as archive:
        for item in entries:
            file = (src / item).resolve(strict=True)
            if not file.is_relative_to(src):
                raise ValueError(item)
            archive.write(file, "index.html" if item == "situs-studio.html" else item)
    with ZipFile(path) as archive:
        if archive.testzip() is not None:
            raise ValueError(path)
        print(path, len(archive.namelist()), path.stat().st_size)


common = ["gambar-fitur.png", "ikon.png", "kebijakan-privasi.html"]
package("Situs-AdMob", common + ["situs-studio.html", "app-ads.txt"])
package("Ular-Tangga-Play-Store", common + [
    "judul.txt", "deskripsi-singkat.txt", "deskripsi-lengkap.txt", "panduan-rilis.md",
    "catatan-produksi.txt", "catatan-internal.txt", "catatan-tertutup.txt", "index.html",
    "ular-tangga.mp4", *sorted(f"ponsel/{p.name}" for p in (src/"ponsel").glob("*.png"))
])
