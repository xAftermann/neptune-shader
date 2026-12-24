# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.

# python tools/audit.py [-v]
# Links every program for every loader and asks the driver what it really uses: uniforms, samplers, outputs and
# attributes. Compares that with what the loaders offer and with the order of the passes.

import ctypes
import re
import sys
from collections import defaultdict
from ctypes import c_int, c_uint, c_void_p
from pathlib import Path

from compile import COMMON, FRAGMENT, LOADERS, SHADERS, VERTEX, Driver, expand, stages
from entries import PROGRAMS

WORLDS = ["", "world0", "world-1", "world1"]
TYPES = {0x1404: "int", 0x1406: "float", 0x8B50: "vec2", 0x8B51: "vec3", 0x8B52: "vec4", 0x8B53: "ivec2", 0x8B56: "bool",
         0x8B5C: "mat4", 0x8B5E: "sampler2D", 0x8B62: "sampler2DShadow",
         0x8B5F: "sampler3D", 0x8DD3: "usampler3D", 0x904E: "image3D", 0x9064: "uimage3D"}


def table(text):
    return {name: kind for kind, names in (line.split(":") for line in text.strip().splitlines()) for name in names.split()}


# Every loader since 1.16.5. The ones after that are missing on old versions and stay 0 there.
ALWAYS = table("""
int: frameCounter isEyeInWater worldTime worldDay moonPhase heldItemId heldItemId2 heldBlockLightValue heldBlockLightValue2
int: entityId blockEntityId
float: frameTime frameTimeCounter viewWidth viewHeight aspectRatio near far eyeAltitude screenBrightness nightVision blindness
float: sunAngle rainStrength wetness
vec3: cameraPosition previousCameraPosition sunPosition moonPosition shadowLightPosition skyColor fogColor
vec4: entityColor
ivec2: eyeBrightnessSmooth
mat4: gbufferModelView gbufferModelViewInverse gbufferProjection gbufferProjectionInverse gbufferPreviousModelView
mat4: gbufferPreviousProjection shadowModelView shadowModelViewInverse shadowProjection shadowProjectionInverse
""")
LATER = table("""
int: renderStage currentRenderedItemId bossBattle
float: darknessFactor darknessLightFactor alphaTestRef
""")
IRIS = table("""
bool: firstPersonCamera
float: thunderStrength endFlashIntensity
vec3: relativeEyePosition endFlashPosition
vec4: lightningBoltPosition
uimage3D: cellImage wallImage
usampler3D: walls
""")
# Set by the client mod NeptuneWater, 0 without it
BRIDGE = table("""
float: neptuneWaterModActive neptuneWaterTopTurbidity neptuneWaterBottomTurbidity neptuneHaloclineY neptuneHaloclineStrength
float: neptuneWaterDensityDiff neptuneBioluminescence neptuneSurfaceSheen
vec3: neptuneWaterTopColor neptuneWaterBottomColor neptuneWaterCurrentDir
""")
DISTANT = table("""
int: dhRenderDistance dhMaterialId
float: dhNearPlane dhFarPlane
mat4: dhProjection dhProjectionInverse dhPreviousProjection
sampler2D: dhDepthTex0 dhDepthTex1
""")
ATTRIBUTES = {"mc_Entity", "mc_midTexCoord", "at_tangent", "at_midBlock"}
MESH = {"gtexture", "normals", "specular"}
SHADOW = {"shadowtex0", "shadowtex1", "shadowcolor0"}

# Buffers that hold something useful when the program runs, in the order of the passes
OPAQUE = {"colortex5", "colortex7", "noisetex"}
READS = {
    "gbuffers": OPAQUE, "translucent": OPAQUE | {"depthtex1"}, "dh": OPAQUE | {"depthtex0", "depthtex1"}, "shadow": {"noisetex"},
    "deferred": {f"colortex{i}" for i in (0, 1, 2, 3, 4, 5, 6, 7)}, "composite": {f"colortex{i}" for i in range(8)},
}
# Custom images of Iris, lampfield.glsl
FIELD = {"fieldA", "fieldB", "walls"}
DEPTH = {"depthtex0", "depthtex1", "noisetex", "dhDepthTex0", "dhDepthTex1"}

errors = defaultdict(list)


def fail(where, text):
    if where not in errors[text]:
        errors[text].append(where)


def active(driver, program, kind, count):
    """Names and types of the uniforms or attributes that survived the linker."""
    number, size, what, length = c_int(), c_int(), c_uint(), c_int()
    driver.call("glGetProgramiv", None, c_uint, c_uint, c_void_p)(program, count, ctypes.byref(number))
    ask = driver.call(f"glGetActive{kind}", None, c_uint, c_uint, c_int, c_void_p, c_void_p, c_void_p, c_void_p)
    found = {}
    for i in range(number.value):
        name = ctypes.create_string_buffer(256)
        ask(program, i, 256, ctypes.byref(length), ctypes.byref(size), ctypes.byref(what), name)
        name = name.value.decode().split("[")[0]
        if not name.startswith("gl_"):
            found[name] = TYPES.get(what.value, hex(what.value))
    return found


def files():
    """Folders, pairs, include paths and plain text."""
    everything = {p.relative_to(SHADERS).as_posix() for p in SHADERS.rglob("*") if p.is_file()}
    lower = defaultdict(list)
    for name in everything:
        lower[name.lower()].append(name)
    for names in lower.values():
        if len(names) > 1:
            fail(", ".join(names), "aynı ad, farklı büyük küçük harf")
    used = set()
    for name in sorted(everything):
        if not name.endswith((".glsl", ".vsh", ".gsh", ".fsh", ".csh")):
            continue
        raw = (SHADERS / name).read_bytes()
        if not raw.isascii():
            fail(name, "ASCII dışında karakter")
        if b"\r" in raw or not raw.endswith(b"\n"):
            fail(name, "satır sonları")
        text = raw.decode("utf-8")
        for path in re.findall(r"^\s*#include\s+(.*)$", text, re.M):
            target = path.strip('"').lstrip("/")
            # Windows ignores the case of a name, a zip file does not
            if not re.fullmatch(r'"/(lib|program)/\w+\.glsl"', path) or target not in everything:
                fail(name, f"include yolu yok: {path}")
            used.add(target)
        if name.endswith((".vsh", ".fsh")):
            other = name[:-3] + ("fsh" if name.endswith("vsh") else "vsh")
            if other not in everything:
                fail(name, "eşi yok")
        if name.endswith("sh"):
            version = {".gsh": 400, ".csh": 430}.get(name[-4:], 330)
            if not text.startswith(f"#version {version} compatibility\n"):
                fail(name, "ilk satır #version değil")
        elif "#version" in text:
            fail(name, "#version yalnızca giriş dosyasında olur")
        opened = len(re.findall(r"^\s*#\s*if", text, re.M))
        if opened != len(re.findall(r"^\s*#\s*endif", text, re.M)):
            fail(name, "#if ve #endif sayısı")
        if not name.startswith(("lib/", "program/")):
            continue
        if re.search(r"DRAWBUFFERS|RENDERTARGETS", text):
            fail(name, "çıkış bildirimi yalnızca giriş dosyasında olur")
    for name in everything:
        if name.startswith(("lib/", "program/")) and name not in used:
            fail(name, "hiçbir dosya çağırmıyor")


def directives(source, where, found):
    """Constants that the loader reads out of the source. Two programs must never disagree."""
    for kind, name, value in re.findall(r"^const (\w+) (\w+)\s*=\s*([^;]+);", source, re.M):
        if re.match(r"colortex\d|shadow(Map|Distance|Hardware|color|tex|Interval)|sunPath|ambientOcclusion|(wetness|dryness|eyeB|centerD)\w+|noiseTex", name):
            found[name].add(value)
            if len(found[name]) > 1:
                fail(where, f"{name} iki farklı değer taşıyor")


def category(name):
    if "shadow" in name:
        return "shadow"
    if name == "dh_water":
        return "dh"
    if name.startswith(("gbuffers_water", "gbuffers_hand_water", "gbuffers_textured", "gbuffers_weather", "gbuffers_clouds")) \
            or name.endswith("_translucent"):
        return "translucent"
    if name.startswith(("gbuffers", "dh_")):
        return "gbuffers"
    return "deferred" if name.startswith("deferred") else "composite"


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    files()
    custom = set(re.findall(r"^uniform\.float\.(\w+)", (SHADERS / "shaders.properties").read_text("utf-8"), re.M))
    driver = Driver()
    count, most, seen = 0, 0, defaultdict(set)
    for loader, macros in LOADERS.items():
        iris, distant = "IS_IRIS" in macros, "DISTANT_HORIZONS" in macros
        offered = {**ALWAYS, **LATER, **BRIDGE, **{name: "float" for name in custom}}
        offered |= IRIS if iris else {}
        offered |= DISTANT if distant else {}
        found = {world: defaultdict(set) for world in WORLDS}
        for world in WORLDS:
            for path in sorted((SHADERS / world).glob("*.vsh")):
                name = path.stem
                if name.startswith("dh_") and not distant:
                    continue
                where = f"{loader}, {world + '/' if world else ''}{name}"
                built, texts = [], []
                for kind, text in stages(path).items():
                    source, _ = expand(text, name, macros + COMMON)
                    if name.startswith("dh_") and kind == VERTEX:
                        source = re.sub(r"^#version.*$", r"\g<0> \nuniform int dhMaterialId;", source, count=1, flags=re.M)
                    texts.append(source)
                    built.append(driver.shader(kind, source)[0])
                program, good, log = driver.program(*built)
                if not good:
                    fail(where, "bağlanmadı " + log)
                    continue
                count += 1
                group = category(name)
                plain = living(texts[-1])
                targets = re.findall(r"/\* DRAWBUFFERS:(\d+) \*/", plain)
                if "DRAWBUFFERS" in texts[0] or len(targets) != (name != "final"):
                    fail(where, "DRAWBUFFERS satırı")
                outputs = targets[0] if targets else "s"
                directives(plain, where, found[world])

                # One output variable for each buffer, numbered without gaps
                declared = [int(n) for n in re.findall(r"^layout\(location = (\d+)\) out", plain, re.M)]
                if sorted(declared) != list(range(len(outputs))) or len(set(outputs)) != len(outputs):
                    fail(where, f"{outputs} bufferları, çıkışlar {declared}")

                uniforms = active(driver, program, "Uniform", 0x8B86)
                samplers = {n for n, kind in uniforms.items() if kind.startswith("sampler")}
                most = max(most, len(samplers))
                if len(samplers) > 16:
                    fail(where, f"{len(samplers)} doku")
                for uniform, kind in uniforms.items():
                    if uniform not in samplers | set(offered):
                        fail(where, f"{uniform} bu yükleyicide yok")
                    elif uniform in offered and offered[uniform] != kind:
                        fail(where, f"{uniform} türü {kind}, beklenen {offered[uniform]}")
                allowed = set(READS[group]) | (MESH if group not in ("deferred", "composite") else DEPTH)
                allowed |= SHADOW if world != "world-1" and group != "shadow" else set()
                allowed |= {"dhDepthTex0", "dhDepthTex1"} if distant and group in ("translucent", "dh") else set()
                allowed |= FIELD if "Iris" in loader else set()
                for sampler in samplers:
                    if sampler not in allowed:
                        fail(where, f"{sampler} burada dolu değil")
                    wanted = "usampler3D" if sampler == "walls" else "sampler3D" if sampler in FIELD else "sampler2DShadow" if sampler == "shadowtex1" else "sampler2D"
                    if uniforms[sampler] != wanted:
                        fail(where, f"{sampler} türü {uniforms[sampler]}")
                    # Full screen passes flip their buffers, everything drawn as geometry does not
                    if group not in ("deferred", "composite") and sampler[-1] in outputs and sampler.startswith("colortex"):
                        fail(where, f"{sampler} hem okunuyor hem yazılıyor")
                for attribute in set(active(driver, program, "Attrib", 0x8B89)) - ATTRIBUTES:
                    fail(where, f"{attribute} bilinmeyen öznitelik")
                seen[name] |= {s for s in samplers if s != "noisetex"}
                driver.delete(program, *built)
        for world in WORLDS:
            # Iris and OptiFine only compare depths in hardware when the pack asks for it
            if world != "world-1" and found[world]["shadowHardwareFiltering1"] != {"true"}:
                fail(f"{loader}, {world}", "shadowHardwareFiltering1 açık değil")
            for number in range(8):
                if len(found[world][f"colortex{number}Format"]) != 1:
                    fail(f"{loader}, {world}", f"colortex{number} biçimi")
    for world in WORLDS:
        there = {p.stem for p in (SHADERS / world).glob("*.fsh")}
        there |= {p.stem for p in (SHADERS / world).glob("*.csh")}
        missing = {n for n in PROGRAMS if n not in there} - ({"dh_shadow"} if world == "world-1" else set())
        for name in missing | (there - set(PROGRAMS)):
            fail(world or "kök", f"{name} programı tabloyla uyuşmuyor")
    if "-v" in sys.argv:
        for name, samplers in seen.items():
            print(f"{name:32}{' '.join(sorted(samplers))}")
        print("\n".join(f"{k} = {', '.join(v)}" for k, v in sorted(found["world0"].items())))
    for text, places in errors.items():
        print(f"{text}\n    " + "; ".join(places[:6]) + (f" ve {len(places) - 6} yer daha" if len(places) > 6 else ""))
    print(f"{count} program bağlandı, en çok {most} doku, " + (f"{len(errors)} sorun" if errors else "sorun yok"))
    return bool(errors)


def living(source):
    """The lines that are left after the preprocessor."""
    values, out, stack = {}, [], []

    def solve(text):
        text = re.sub(r"defined\s*\(?\s*(\w+)\s*\)?", lambda m: str(int(m[1] in values)), text)
        for _ in range(8):
            text = re.sub(r"\b[A-Za-z_]\w*\b", lambda m: values.get(m[0], "0") or "0", text)
        return bool(eval(text.replace("&&", " and ").replace("||", " or ").replace("!=", "~").replace("!", " not ").replace("~", "!=")))

    # Comments stay, the loaders read some of them
    for line in re.sub(r"//[^\n]*", "", source).splitlines():
        found = re.match(r"\s*#\s*(\w+)\s*(.*)", line)
        word, rest = found.groups() if found else ("", "")
        live = all(state[0] for state in stack)
        if word in ("ifdef", "ifndef", "if"):
            good = live and ((rest.strip() in values) == (word == "ifdef") if word != "if" else solve(rest))
            stack.append([good, good])
        elif word in ("elif", "else"):
            outer = all(state[0] for state in stack[:-1])
            good = outer and not stack[-1][1] and (word == "else" or solve(rest))
            stack[-1] = [good, good or stack[-1][1]]
        elif word == "endif":
            stack.pop()
        elif live and word == "define":
            name, _, value = rest.partition(" ")
            values[name.split("(")[0]] = value.strip()
        elif live and not word:
            out.append(line)
    return "\n".join(out)


if __name__ == "__main__":
    sys.exit(main())
