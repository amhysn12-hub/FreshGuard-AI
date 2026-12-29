"""Verified public assets for Fresh Guard. Python 3.12, standard library only."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import tempfile
from urllib.request import urlopen
import zipfile

ROOT = Path(__file__).resolve().parent
BASE = "https://github.com/amhysn12-hub/FreshGuard-AI/releases/download/"
TRAINING = "freshguard-5g-report"
SIMULATION = "freshguard-11-simulation"


def digest(stream):
    return hashlib.file_digest(stream, "sha256").hexdigest()


def verify(path, info):
    with path.open("rb") as stream:
        if path.stat().st_size != info["size"] or digest(stream) != info["sha256"]:
            raise ValueError(f"Size or SHA-256 mismatch: {path}")


def target(dest, name):
    out = (dest / name).resolve()
    if not out.is_relative_to(dest) or out == dest:
        raise ValueError(f"Unsafe path: {name}")
    return out


def install(archive, info, dest):
    verify(archive, info)
    if "path" in info:
        out = target(dest, info["path"])
        if out.exists():
            verify(out, info)
            return
        out.parent.mkdir(parents=True, exist_ok=True)
        with archive.open("rb") as src, out.open("xb") as dst:
            shutil.copyfileobj(src, dst)
        verify(out, info)
        return
    with zipfile.ZipFile(archive) as bundle:
        for member in bundle.infolist():
            out = target(dest, member.filename)
            if member.is_dir():
                continue
            out.parent.mkdir(parents=True, exist_ok=True)
            if out.exists():
                with out.open("rb") as existing, bundle.open(member) as expected:
                    if digest(existing) != digest(expected):
                        raise FileExistsError(f"Refusing to replace {out}")
                continue
            with bundle.open(member) as src, out.open("xb") as dst:
                shutil.copyfileobj(src, dst)


def select(group):
    training = json.loads((ROOT / "assets.json").read_text())
    simulation = json.loads((ROOT / "simulation_assets.json").read_text())
    for name, info in {**training, **simulation}.items():
        if group == "runtime":
            match = name in simulation or name.endswith("-weights-core.zip")
        elif group == "simulation":
            match = name in simulation
        elif group == "training":
            match = name in training
        else:
            match = group == "all" or name.startswith(group)
        if match:
            yield name, info, SIMULATION if name in simulation else TRAINING


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--group", default="all", help="all, runtime, simulation, training or filename prefix")
    parser.add_argument("--cache", type=Path, help="Optional persistent download directory")
    parser.add_argument("--dest", type=Path, default=ROOT)
    parser.add_argument("--list", action="store_true", help="Show sizes and filenames without downloading")
    args = parser.parse_args()
    selected = list(select(args.group))
    if not selected:
        parser.error("Unknown group")
    dest = args.dest.resolve()
    for name, info, tag in selected:
        print(name, info["size"], flush=True)
        if args.list:
            continue
        if "path" in info and target(dest, info["path"]).exists():
            verify(target(dest, info["path"]), info)
            continue
        with tempfile.TemporaryDirectory() as temp:
            cache = (args.cache or Path(temp)).resolve()
            cache.mkdir(parents=True, exist_ok=True)
            path = target(cache, name)
            if not path.exists():
                with tempfile.TemporaryDirectory(dir=cache) as stage:
                    partial = Path(stage) / "download"
                    with urlopen(BASE + tag + "/" + name, timeout=180) as response, partial.open("xb") as out:
                        shutil.copyfileobj(response, out)
                    verify(partial, info)
                    partial.rename(path)
            install(path, info, dest)
    print("Listed" if args.list else "Verified and installed", len(selected), "assets")


if __name__ == "__main__":
    main()
