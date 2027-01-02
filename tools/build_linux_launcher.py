"""Assemble the small Linux launcher from the checked-in Python code and artwork."""
from pathlib import Path
import argparse
import zipfile


def bundle(folder):
    source = Path(__file__).resolve().parents[1] / "Launcher"
    target = folder / "WorldRaceLauncher-Linux.pyz"
    files = ("linux.py", "linux_store.py", "linux_update.py", "linux_desktop.py",
             "linux_remove.py", "UpdateKey.pem", "Repository.txt", "AbyssRun.png")
    inputs = {("__main__.py" if name == "linux.py" else name): source/name for name in files}
    inputs["WorldRace.png"] = source.parent/"Artwork/Logos/WR-256.png"
    with zipfile.ZipFile(target, "x", compression=zipfile.ZIP_DEFLATED) as archive:
        for name, path in inputs.items():
            info = zipfile.ZipInfo(name)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.create_system = 3
            info.external_attr = 0o644 << 16
            archive.writestr(info, path.read_bytes())
    print(target)
    return target


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    args = parser.parse_args()
    args.folder.mkdir(parents=True, exist_ok=True)
    bundle(args.folder)
