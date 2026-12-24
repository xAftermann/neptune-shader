# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.

"""Compares the bridge between the mod NeptuneWater and the shader: python tools/checkbridge.py

In: WaterUniforms.java of the mod, common.glsl and water.glsl of the pack. Out: every difference, exit code 1 for any.
Without the folder of the mod only the shader side is checked, so it also runs on GitHub.
INVARIANT: the mod sends exactly the uniforms that the shader declares, and without the mod the shader ignores all of them.
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIB = ROOT / "shaders" / "lib"
MOD = ROOT / "NeptuneMods" / "NeptuneWater" / "src" / "main" / "java" / "woldan" / "neptunewater" / "core" / "WaterUniforms.java"


def names(java, table):
    found = re.search(rf"String\[\] {table} = \{{(.*?)\}};", java, re.S)
    return re.findall(r'"(\w+)"', found[1]) if found else []


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    errors = []
    shader = {name: kind for kind, name in re.findall(r"^uniform (float|vec3) (neptune\w+);", (LIB / "common.glsl").read_text("utf-8"), re.M)}
    if len(shader) != 11:
        errors.append(f"common.glsl içinde 11 yerine {len(shader)} köprü uniformu var")
    if MOD.is_file():
        java = MOD.read_text("utf-8")
        mod = {**{n: "float" for n in names(java, "SINGLE")}, **{n: "vec3" for n in names(java, "TRIPLE")}}
        for name in sorted(set(mod) | set(shader)):
            if mod.get(name) != shader.get(name):
                errors.append(f"{name}: modda {mod.get(name, 'yok')}, shaderda {shader.get(name, 'yok')}")

    # Whoever reads a value of the mod has to ask first whether the mod is there
    for path in sorted((ROOT / "shaders").rglob("*.glsl")):
        text = re.sub(r"//[^\n]*", "", path.read_text("utf-8"))
        used = set(re.findall(r"\bneptune\w+\b", text)) - {"neptuneWaterModActive"}
        if path.name != "common.glsl" and used and not re.search(r"neptuneWaterModActive|haloclinePower\(\)|haloclineShare\(", text):
            errors.append(f"{path.name}: {', '.join(sorted(used))} mod sorulmadan okunuyor")
    power = re.search(r"float haloclinePower\(\) \{(.*?)\n\}", (LIB / "water.glsl").read_text("utf-8"), re.S)
    if not power or "neptuneWaterModActive" not in power[1]:
        errors.append("haloclinePower mod yokken 0 olmuyor")

    print(*errors, sep="\n") if errors else print(f"{len(shader)} köprü uniformu, " + ("mod ile aynı, " if MOD.is_file() else "") + "sorun yok")
    return bool(errors)


if __name__ == "__main__":
    sys.exit(main())
