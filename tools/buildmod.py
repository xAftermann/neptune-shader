# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.
"""Builds NeptuneMods/NeptuneAudio and puts the jar into dist. Finds a JDK 21 or newer by itself."""
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOD = ROOT / "NeptuneMods" / "NeptuneAudio"
DIST = ROOT / "dist"


def version(home):
    exe = home / "bin" / ("javac.exe" if os.name == "nt" else "javac")
    if not exe.is_file():
        return 0
    run = subprocess.run([str(exe), "-version"], capture_output=True, text=True)
    found = re.search(r"javac (\d+)", run.stdout + run.stderr)
    return int(found[1]) if found else 0


def homes():
    if os.environ.get("JAVA_HOME"):
        yield Path(os.environ["JAVA_HOME"])
    javac = shutil.which("javac")
    if javac:
        yield Path(javac).resolve().parent.parent
    for base in (os.environ.get("ProgramFiles"), "/usr/lib/jvm"):
        for pattern in ("Eclipse Adoptium/*", "Java/*", "Microsoft/jdk*", "Zulu/*", "*"):
            if base and (pattern != "*" or base == "/usr/lib/jvm"):
                yield from sorted(Path(base).glob(pattern))
    for base in (os.environ.get("APPDATA"), Path.home()):
        if base:
            yield from Path(base).glob(".minecraft/runtime/java-runtime-delta/*/java-runtime-delta")


def main():
    home = next((h for h in homes() if version(h) >= 21), None)
    if home is None:
        sys.exit("JDK 21 veya yenisi bulunamadı")
    print("JDK:", home)
    wrapper = [str(MOD / "gradlew.bat")] if os.name == "nt" else ["sh", str(MOD / "gradlew")]
    done = subprocess.run([*wrapper, "--no-daemon", "clean", "build"], cwd=MOD, env={**os.environ, "JAVA_HOME": str(home)})
    if done.returncode:
        sys.exit("Derleme başarısız")
    jars = list((MOD / "build" / "libs").glob("NeptuneAudio-*.jar"))
    if len(jars) != 1:
        sys.exit(f"Tek jar bekleniyordu, {len(jars)} bulundu")
    DIST.mkdir(exist_ok=True)
    for old in DIST.glob("NeptuneAudio-*.jar"):
        old.unlink()
    shutil.copy2(jars[0], DIST)
    print("Hazır:", DIST / jars[0].name)


if __name__ == "__main__":
    main()
