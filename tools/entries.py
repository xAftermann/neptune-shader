# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.

# python tools/entries.py [--check]
# Writes the small entry files of every program for all four folders. The code itself is in shaders/program.
# --check only compares them.

import sys
from pathlib import Path

SHADERS = Path(__file__).resolve().parent.parent / "shaders"
FOLDERS = {"": ["OVERWORLD", "MODDED"], "world0": ["OVERWORLD"], "world-1": ["NETHER"], "world1": ["END"]}
SIGNATURE = "// Neptune Shader\n// woldan wno91x xafterman xaeonn\n// Copyright 2026. All rights reserved.\n"

# Iris draws translucent mobs after the solid blocks since 1.18
LATE = "#if defined IS_IRIS && MC_VERSION >= 11800\n/* DRAWBUFFERS:42 */\n#else\n/* DRAWBUFFERS:0123 */\n#endif"

# name: body, outputs, extra defines
PROGRAMS = {
    "shadow": ("shadow", "0", []),
    "shadow_entities": ("shadow", "0", ["OBJECTS"]),
    "shadow_block": ("shadow", "0", ["OBJECTS"]),
    "shadowcomp": ("spreadlight", "", []),
    "gbuffers_basic": ("basic", "0123", []),
    "gbuffers_line": ("basic", "0123", ["LINES"]),
    "gbuffers_skybasic": ("sky", "0", []),
    "gbuffers_skytextured": ("sky", "0", ["TEXTURED"]),
    "gbuffers_clouds": ("clouds", "4", []),
    "gbuffers_terrain": ("terrain", "0123", []),
    "gbuffers_damagedblock": ("damagedblock", "01", []),
    "gbuffers_textured": ("textured", "4", []),
    "gbuffers_textured_lit": ("textured", "4", ["LIT"]),
    "gbuffers_entities": ("objects", "0123", ["ENTITIES"]),
    "gbuffers_entities_glowing": ("objects", "0123", ["ENTITIES", "SPECTRAL"]),
    "gbuffers_entities_translucent": ("objects", LATE, ["ENTITIES", "SEETHROUGH"]),
    "gbuffers_block": ("objects", "0123", ["BLOCK"]),
    "gbuffers_block_translucent": ("objects", LATE, ["BLOCK", "SEETHROUGH"]),
    "gbuffers_hand": ("objects", "0123", ["HELD"]),
    "gbuffers_hand_water": ("objects", "42", ["HELD", "SEETHROUGH"]),
    "gbuffers_water": ("water", "42", []),
    "gbuffers_weather": ("weather", "4", []),
    "gbuffers_beaconbeam": ("glow", "0", ["BEAM"]),
    "gbuffers_armor_glint": ("glow", "0", ["GLINT"]),
    "gbuffers_spidereyes": ("glow", "0", ["EYES"]),
    "gbuffers_lightning": ("glow", "0", ["BOLT"]),
    "dh_terrain": ("dhterrain", "0123", []),
    "dh_water": ("dhwater", "42", []),
    "dh_generic": ("dhgeneric", "0", []),
    "dh_shadow": ("dhshadow", "0", []),
    "deferred": ("halfres", "6", []),
    "deferred1": ("shading", "0", []),
    "deferred2": ("blockreflections", "0", []),
    "composite": ("fog", "7", []),
    "composite1": ("translucents", "0", []),
    "composite2": ("taa", "5", []),
    "composite3": ("bloomdown", "4", ["LEVEL 1"]),
    "composite4": ("bloomdown", "0", ["LEVEL 2"]),
    "composite5": ("bloomdown", "4", ["LEVEL 3"]),
    "composite6": ("bloomdown", "0", ["LEVEL 4"]),
    "composite7": ("bloomdown", "4", ["LEVEL 5"]),
    "composite8": ("bloomdown", "0", ["LEVEL 6"]),
    "composite9": ("bloomup", "0", ["LEVEL 5"]),
    "composite10": ("bloomup", "4", ["LEVEL 4"]),
    "composite11": ("bloomup", "0", ["LEVEL 3"]),
    "composite12": ("bloomup", "4", ["LEVEL 2"]),
    "composite13": ("bloomup", "0", ["LEVEL 1"]),
    "composite14": ("tonemap", "2", []),
    "final": ("final", "", []),
}


# Programs that draw more than they get, fur.glsl
GROWING = {"gbuffers_entities", "gbuffers_entities_glowing", "gbuffers_entities_translucent"}
STAGES = {".vsh": "VERTEX", ".gsh": "GEOMETRY", ".fsh": "FRAGMENT", ".csh": "COMPUTE"}
VERSIONS = {"GEOMETRY": 400, "COMPUTE": 430}
# Programs without a picture
COMPUTE = {"shadowcomp"}


def entry(name, stage, dimension):
    body, outputs, extra = PROGRAMS[name]
    # Several runs of one geometry shader need OpenGL 4.0, compute shaders 4.3
    lines = [f"#version {VERSIONS.get(stage, 330)} compatibility", SIGNATURE]
    lines += [f"#define {d}" for d in [*dimension, stage, *extra, *["GROWING"] * (name in GROWING)]]
    if stage == "FRAGMENT" and outputs:
        lines += ["", outputs if outputs.startswith("#") else f"/* DRAWBUFFERS:{outputs} */"]
    lines += ["", f'#include "/program/{body}.glsl"']
    return "\n".join(lines) + "\n"


def files():
    for folder, dimension in FOLDERS.items():
        for name in PROGRAMS:
            # The Nether has no light with a direction, there the pass only fills the box of lampfield.glsl
            if folder == "world-1" and name == "dh_shadow":
                continue
            for ending, stage in STAGES.items():
                if stage == "GEOMETRY" and name not in GROWING or (stage == "COMPUTE") != (name in COMPUTE):
                    continue
                yield SHADERS / folder / (name + ending), entry(name, stage, dimension)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    wanted = dict(files())
    found = {p for folder in FOLDERS for p in (SHADERS / folder).glob("*.[vgfc]sh")}
    if "--check" in sys.argv:
        wrong = [p for p, text in wanted.items() if not p.exists() or p.read_text("utf-8") != text]
        wrong += found - set(wanted)
        for path in sorted(wrong):
            print(path.relative_to(SHADERS).as_posix(), "farklı veya eksik")
        print(f"{len(wanted)} giriş dosyası, " + (f"{len(wrong)} hata" if wrong else "sorun yok"))
        return bool(wrong)
    for path, text in wanted.items():
        path.parent.mkdir(exist_ok=True)
        path.write_text(text, "utf-8", newline="\n")
    print(f"{len(wanted)} giriş dosyası yazıldı")
    return False


if __name__ == "__main__":
    sys.exit(main())
