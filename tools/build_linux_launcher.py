"""Assemble the small Linux launcher from the checked-in Python code and artwork."""
from pathlib import Path
import argparse
import zipfile


def bundle(folder):
    source = Path(__file__).resolve().parents[1] / "Launcher"
    target = folder / "WorldRaceLauncher-Linux.pyz"
    with zipfile.ZipFile(target, "x", compression=zipfile.ZIP_DEFLATED) as archive:
        for name in ("linux.py", "linux_store.py", "linux_update.py", "UpdateKey.pem", "Repository.txt", "AbyssRun.png"):
            info = zipfile.ZipInfo("__main__.py" if name == "linux.py" else name)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.create_system = 3
            info.external_attr = 0o644 << 16
            archive.writestr(info, (source / name).read_bytes())
    print(target)
    return target


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    args = parser.parse_args()
    args.folder.mkdir(parents=True, exist_ok=True)
    bundle(args.folder)
