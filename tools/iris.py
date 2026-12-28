# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.

"""Compiles what Iris really sends to the driver.

python tools/iris.py <.minecraft> [--all]

Every program goes through the patcher of the installed Iris and Sodium and then to the driver.
--all repeats it with the lowest and the highest value of every option and with all switches turned over.
"""

import ctypes
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from ctypes import c_int, c_void_p
from pathlib import Path

import compile as pack

TOOLS = Path(__file__).resolve().parent
WORLDS = ["world0", "world-1", "world1"]


class CoreDriver(pack.Driver):
    """The same kind of context as the game, OpenGL 3.2 core."""

    def __init__(self):
        super().__init__()
        self.dll.wglGetCurrentDC.restype = c_void_p
        device = self.dll.wglGetCurrentDC()
        create = self.call("wglCreateContextAttribsARB", c_void_p, c_void_p, c_void_p, c_void_p)
        # Version 3.2, core profile
        wanted = (c_int * 7)(0x2091, 3, 0x2092, 2, 0x9126, 1, 0)
        context = create(device, None, ctypes.byref(wanted))
        if not context or not self.dll.wglMakeCurrent(device, context):
            sys.exit("OpenGL 3.2 core bağlamı açılamadı")
        self.cache = {}
        self.name = self.call("glGetString", ctypes.c_char_p, ctypes.c_uint)(0x1F02).decode()


def class_path(game, folder):
    """Iris, Sodium, the jars inside them, the game and its libraries."""
    mods = [next(iter(sorted((game / "mods").glob(f"{name}-fabric-*.jar"))), None) for name in ("iris", "sodium")]
    if None in mods:
        sys.exit("mods klasöründe Iris veya Sodium yok")
    version = re.search(r"mc([\d.]+\d)", mods[0].name)[1]
    for mod in mods:
        with zipfile.ZipFile(mod) as jar:
            for name in jar.namelist():
                if name.startswith("META-INF/jars/") and name.endswith(".jar"):
                    (folder / Path(name).name).write_bytes(jar.read(name))
    clients = sorted((game / ".fabric/remappedJars").glob(f"minecraft-{version}-*/client-intermediary.jar"))
    if not clients:
        sys.exit(f"Minecraft {version} Fabric ile hiç açılmamış")
    libraries = {}
    # The newest of every library wins, 2.26 is newer than 2.8
    newest = lambda path: [int(part) for part in re.findall(r"\d+", path.parent.name)]
    for path in sorted((game / "libraries").rglob("*.jar"), key=newest):
        place = path.relative_to(game / "libraries").parts
        if "natives" not in path.name and "minecraft" not in "/".join(place[:2]):
            libraries[place[:-2]] = path
    return version, [*mods, *folder.glob("*.jar"), clients[-1], *libraries.values()]


def variants():
    yield "varsayılan", {}
    options = pack.read_options()
    for title, pick in (("en düşük", 0), ("en yüksek", -1)):
        yield title, {name: values[pick] if values else (pick == -1) for name, (_, values) in options.items()}
    yield "anahtarlar ters", {name: not default for name, (default, values) in options.items() if values is None}


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    folders = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not folders:
        sys.exit(__doc__)
    game = Path(folders[0]).resolve()
    tools = sorted((game / "runtime").glob("*/*/*/bin/javac.exe"))
    java = next((p.parent for p in reversed(tools) if "delta" in str(p)), None) or (tools[-1].parent if tools else Path())
    driver, problems = CoreDriver(), 0
    print(driver.name)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as place:
        place = Path(place)
        (place / "jars").mkdir()
        version, jars = class_path(game, place / "jars")
        number = "{}{:0>2}{:0>2}".format(*(version + ".0").split(".")[:3])
        macros = [f"MC_VERSION {number}" if m.startswith("MC_VERSION") else m for m in pack.LOADERS["Iris 1.21.11"]] + pack.COMMON
        path = ";".join(str(p).replace("\\", "/") for p in [place / "classes", *jars])
        (place / "path.txt").write_text(f'-cp "{path}"\n', "utf-8")
        subprocess.run([java / "javac", "-nowarn", "-proc:none", f"@{place / 'path.txt'}", "-d", place / "classes",
                        TOOLS / "IrisPatch.java"], check=True)
        for title, options in variants():
            for folder in ("in", "out"):
                shutil.rmtree(place / folder, ignore_errors=True)
            for world in WORLDS:
                (place / "in" / world).mkdir(parents=True)
                for file in (pack.SHADERS / world).glob("*.?sh"):
                    source, _ = pack.expand(file.read_text("utf-8"), f"{world}/{file.name}", macros, options)
                    (place / "in" / world / file.name).write_text(source, "utf-8")
            run = subprocess.run([java / "java", f"@{place / 'path.txt'}", "IrisPatch", place / "in", place / "out", ",".join(WORLDS)],
                                 cwd=place, capture_output=True, text=True, encoding="utf-8", errors="replace")
            found = {line: "" for line in run.stdout.splitlines() if line.startswith("PATCH")}
            # Iris fills a varying that the vertex shader leaves out, arrays break there and fail below
            for name, program in sorted(set(re.findall(r"declaration '(\w+)' in the (\S+) ", run.stdout))):
                print(f"not: {program} içinde {name} boş, Iris dolduruyor")
            if " patched" not in run.stdout:
                found[run.stdout[-1500:] + run.stderr[-1500:]] = "Iris"
            count = 0
            for vertex in sorted((place / "out").rglob("*.vsh")):
                built = []
                for kind, ending in pack.ENDINGS.items():
                    file = vertex.with_suffix(ending)
                    if not file.exists():
                        continue
                    shader, good, log = driver.shader(kind, file.read_text("utf-8"))
                    if log or not good:
                        found.setdefault(log or "derlenmedi", f"{vertex.parent.name}/{file.name}")
                    built.append(shader)
                program, good, log = driver.program(*built)
                if log or not good:
                    found.setdefault(log or "bağlanmadı", f"{vertex.parent.name}/{vertex.stem}")
                driver.delete(program, *built)
                count += 1
            for file in sorted((place / "out").rglob("*.csh")):
                shader, good, log = driver.shader(pack.COMPUTE, file.read_text("utf-8"))
                program, linked, more = driver.program(shader)
                if log or more or not good or not linked:
                    found.setdefault(log or more or "derlenmedi", f"{file.parent.name}/{file.name}")
                driver.delete(program, shader)
                count += 1
            for log, where in list(found.items())[:20]:
                print(f"{where} {log}")
            print(f"{title}: {count} program, " + (f"{len(found)} hata" if found else "sorun yok"), flush=True)
            problems += len(found)
            if "--all" not in sys.argv:
                break
    return bool(problems)


if __name__ == "__main__":
    sys.exit(main())
