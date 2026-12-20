# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.

# python tools/pack.py
# Writes dist/Neptune_Shader.zip and reads it back. The same sources always give the same file.

import hashlib
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TARGET = ROOT / "dist" / "Neptune_Shader.zip"
KINDS = {".vsh", ".fsh", ".glsl", ".properties", ".lang", ".png", ".mcmeta"}
DATE = (2026, 1, 1, 0, 0, 0)


def entry(name, folder=False):
    info = zipfile.ZipInfo(name + "/" * folder, DATE)
    info.create_system = 0
    info.external_attr = 0x10 if folder else 0x20
    info.compress_type = zipfile.ZIP_STORED if folder else zipfile.ZIP_DEFLATED
    return info


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    paths = sorted((ROOT / "shaders").rglob("*"), key=lambda p: p.relative_to(ROOT).as_posix())
    strange = [p for p in paths if p.is_file() and p.suffix not in KINDS]
    if strange:
        print("pakete girmemesi gereken dosya:", *strange, sep="\n    ")
        return 1
    TARGET.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(TARGET, "w", compresslevel=9) as pack:
        pack.writestr(entry("LICENSE"), (ROOT / "LICENSE").read_bytes())
        # OptiFine looks for the folders themselves (world0, world-1, world1), so they need entries of their own
        pack.writestr(entry("shaders", True), b"")
        for path in paths:
            name = path.relative_to(ROOT).as_posix()
            pack.writestr(entry(name, path.is_dir()), b"" if path.is_dir() else path.read_bytes())

    with zipfile.ZipFile(TARGET) as pack:
        names = pack.namelist()
        good = pack.testzip() is None and len(names) == len(set(names)) == len(paths) + 2
        good = good and all(pack.read(p.relative_to(ROOT).as_posix()) == p.read_bytes() for p in paths if p.is_file())
        good = good and not any("\\" in name for name in names) and "shaders/shaders.properties" in names
    digest = hashlib.sha256(TARGET.read_bytes()).hexdigest()
    print(f"{TARGET.relative_to(ROOT).as_posix()}, {TARGET.stat().st_size / 1024:.0f} KiB, {sum(p.is_file() for p in paths)} dosya")
    print(f"sha256 {digest}\n" + ("Sorun yok" if good else "Paket bozuk"))
    return not good


if __name__ == "__main__":
    sys.exit(main())
