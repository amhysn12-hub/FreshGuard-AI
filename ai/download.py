"""Download the public report assets. Python 3.12, standard library only."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import tempfile
from urllib.request import urlopen
import zipfile

ROOT = Path(__file__).resolve().parent
BASE = "https://github.com/amhysn12-hub/FreshGuard-AI/releases/download/freshguard-5g-report/"


def install(archive, info, dest):
    if archive.stat().st_size != info["size"]:
        raise ValueError("Unexpected download size")
    with archive.open("rb") as f:
        if hashlib.file_digest(f, "sha256").hexdigest() != info["sha256"]:
            raise ValueError("Checksum mismatch")
    with zipfile.ZipFile(archive) as bundle:
        for member in bundle.infolist():
            out = (dest / member.filename).resolve()
            if not out.is_relative_to(dest) or member.is_dir():
                raise ValueError(member.filename)
            out.parent.mkdir(parents=True, exist_ok=True)
            if out.exists():
                with out.open("rb") as existing, bundle.open(member) as expected:
                    if hashlib.file_digest(existing, "sha256").digest() != hashlib.file_digest(expected, "sha256").digest():
                        raise FileExistsError(f"Local file differs, refusing to overwrite {out}")
                continue
            with bundle.open(member) as source, out.open("xb") as target:
                shutil.copyfileobj(source, target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--group", default="", help="Filename prefix, e.g. apple-weights or banana-split")
    parser.add_argument("--cache", type=Path, help="Keep ZIP files here for reuse or supply existing downloads")
    parser.add_argument("--dest", type=Path, default=ROOT)
    args = parser.parse_args()
    files = json.loads((ROOT / "assets.json").read_text())
    selected = [n for n in files if n.startswith(args.group)]
    if not selected:
        parser.error("Unknown group")
    with tempfile.TemporaryDirectory() as temp:
        cache = args.cache or Path(temp)
        cache.mkdir(parents=True, exist_ok=True)
        for name in selected:
            print(name, flush=True)
            path = cache / name
            if not path.exists():
                with urlopen(BASE + name, timeout=180) as response, path.open("xb") as out:
                    shutil.copyfileobj(response, out)
            install(path, files[name], args.dest.resolve())
    print("Verified and extracted", len(selected), "archives")


if __name__ == "__main__":
    main()
