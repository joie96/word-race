"""Pack the existing artwork without resampling or re-encoding any image."""
import base64
import html
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "Artwork"
OUT = ROOT / "Build"
TYPES = {".png": "image/png", ".jpg": "image/jpeg", ".ico": "image/x-icon",
         ".pdf": "application/pdf", ".md": "text/markdown"}
MARKER = b"<!-- ASSET_BANK -->"


def build():
    OUT.mkdir(exist_ok=True)
    view = ART / "Gallery.html"
    start, end = view.read_bytes().split(MARKER)
    files = sorted(f for f in ART.rglob("*")
                   if f.is_file() and f.suffix in TYPES and not f.is_symlink())
    if (ART / "Logos/WorldRace.ico").read_bytes() != (ROOT / "Launcher/WorldRace.ico").read_bytes():
        raise ValueError("Gallery and game have different Windows icons")
    window_icon = ROOT / "Game/assets/WorldRace.png"
    if window_icon.is_file() and (ART / "Logos/WR-256.png").read_bytes() != window_icon.read_bytes():
        raise ValueError("Gallery and game have different window icons")
    packed = OUT / "World-Race-Artwork.html"
    archive = OUT / "World-Race-Artwork.zip"
    with packed.with_suffix(".html.tmp").open("wb") as page, \
            ZipFile(archive.with_suffix(".zip.tmp"), "w", ZIP_DEFLATED, compresslevel=6) as z:
        page.write(start)
        z.write(view, "World Race/Gallery.html")
        for file in files:
            name = file.relative_to(ART).as_posix()
            if name.encode() not in start and name.encode() not in end:
                raise ValueError(f"{name} is missing from the gallery")
            mime = TYPES[file.suffix]
            tag = (f'<script type="application/octet-stream" id="file-{html.escape(name)}" '
                   f'data-mime="{mime}">')
            page.write(tag.encode())
            page.write(base64.b64encode(file.read_bytes()))
            page.write(b"</script>\n")
            z.write(file, "World Race/" + name)
        page.write(end)
    with ZipFile(archive.with_suffix(".zip.tmp")) as z:
        for path in [view, *files]:
            if z.read("World Race/" + path.relative_to(ART).as_posix()) != path.read_bytes():
                raise ValueError(f"Damaged ZIP entry for {path.name}")
    packed.with_suffix(".html.tmp").replace(packed)
    archive.with_suffix(".zip.tmp").replace(archive)
    print(f"{len(files)} embedded files. Archive verified. {packed.name}, {archive.name}")


if __name__ == "__main__":
    build()
