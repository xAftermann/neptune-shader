# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.

# python tools/compile.py [--all] [.minecraft folder]
# Compiles the pack with the installed graphics driver, warnings count as errors. Windows only.
# --all also switches every option once. Sources that end up as the same code for the compiler are only compiled once
# (codekey.py), and several processes share the work. --all --full is the old slow way that compiles every one of them.
# --only=text takes the programs with that text in their name, --loader=0 to 2 one loader, --jobs=6 the processes,
# --set=NAME=value,NAME=off starts from other options.
# With a .minecraft folder the reference compiler
# that newer game versions ship (shaderc) checks the same sources a second time.

import ctypes
import hashlib
import os
import re
import sys
from ctypes import c_char_p, c_int, c_size_t, c_uint, c_void_p
from functools import lru_cache
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check import SHADERS, read_options
from codekey import Unsure, reduce

VERTEX, GEOMETRY, FRAGMENT, COMPUTE = 0x8B31, 0x8DD9, 0x8B30, 0x91B9
ENDINGS = {VERTEX: ".vsh", GEOMETRY: ".gsh", FRAGMENT: ".fsh"}
WORLDS = {"world0": "OVERWORLD", "world-1": "NETHER", "world1": "END"}
LIBRARIES = "common noise packing color pbr shadows lighting volumetricclouds overworldsky endsky netheratmosphere water volumetrics materials forward wake waterline gbuffer ambientocclusion bouncedlight reflections bloom tonemapping lens cinema crystal debugview".split()

# Libraries that only make sense inside of a program
OWN = {"materials", "waving", "parallax", "forward", "portal", "gbuffer", "ambientocclusion", "reflections", "bloom", "tonemapping",
       "bouncedlight", "waterline", "debugview", "lens", "wake", "cinema", "crystal", "foliage", "creatures", "fur", "eyes", "lush", "seasons", "storm", "lampfield"}

DH_BLOCKS = "UNKNOWN LEAVES STONE WOOD METAL DIRT LAVA DEEPSLATE SNOW SAND TERRACOTTA NETHER_STONE WATER GRASS AIR ILLUMINATED".split()
LOADERS = {
    "OptiFine 1.16.5": ["MC_VERSION 11605"],
    "OptiFine 1.21.4": ["MC_VERSION 12104", "MC_RENDER_STAGE_SKY 1", "MC_RENDER_STAGE_OUTLINE 14"],
    "Iris 1.21.11": ["MC_VERSION 12111", "IS_IRIS", "IRIS_VERSION 11005", "DISTANT_HORIZONS", "MC_RENDER_STAGE_SKY 1",
                     "MC_RENDER_STAGE_OUTLINE 14", "IRIS_FEATURE_BLOCK_EMISSION_ATTRIBUTE",
                     "IRIS_FEATURE_CUSTOM_IMAGES", "IRIS_FEATURE_COMPUTE_SHADERS"]
    + [f"DH_BLOCK_{name} {i}" for i, name in enumerate(DH_BLOCKS)],
}
COMMON = ["MC_GL_VERSION 460", "MC_GLSL_VERSION 460", "MC_OS_WINDOWS", "MC_GL_VENDOR_AMD", "MC_GL_RENDERER_RADEON",
          "MC_RENDER_QUALITY 1.0", "MC_SHADOW_QUALITY 1.0", "MC_HAND_DEPTH 0.125", "MC_NORMAL_MAP", "MC_SPECULAR_MAP"]


class PixelFormat(ctypes.Structure):
    _fields_ = [("size", ctypes.c_ushort), ("version", ctypes.c_ushort), ("flags", c_uint), ("type", ctypes.c_ubyte),
                ("color", ctypes.c_ubyte), ("rest", ctypes.c_ubyte * 30)]


class Driver:
    """Hidden window with an OpenGL context of the installed driver."""

    def __init__(self):
        user, gdi, self.dll = ctypes.WinDLL("user32"), ctypes.WinDLL("gdi32"), ctypes.WinDLL("opengl32")
        user.CreateWindowExW.restype = user.GetDC.restype = c_void_p
        user.GetDC.argtypes = [c_void_p]
        gdi.ChoosePixelFormat.argtypes = [c_void_p, c_void_p]
        gdi.SetPixelFormat.argtypes = [c_void_p, c_int, c_void_p]
        self.dll.wglCreateContext.argtypes = [c_void_p]
        self.dll.wglCreateContext.restype = self.dll.wglGetProcAddress.restype = c_void_p
        self.dll.wglMakeCurrent.argtypes = [c_void_p, c_void_p]
        self.dll.wglGetProcAddress.argtypes = [c_char_p]
        window = user.CreateWindowExW(0, "STATIC", "neptune", 0, 0, 0, 16, 16, None, None, None, None)
        device = user.GetDC(window)
        # Window drawing + OpenGL + double buffer
        wanted = PixelFormat(40, 1, 0x4 | 0x20 | 0x1, 0, 32)
        gdi.SetPixelFormat(device, gdi.ChoosePixelFormat(device, ctypes.byref(wanted)), ctypes.byref(wanted))
        context = self.dll.wglCreateContext(device)
        if not context or not self.dll.wglMakeCurrent(device, context):
            sys.exit("OpenGL bağlamı açılamadı")
        self.cache = {}
        get = self.call("glGetString", c_char_p, c_uint)
        self.name = " / ".join(get(n).decode() for n in (0x1F01, 0x1F02))

    def call(self, name, result=None, *types):
        if name not in self.cache:
            address = self.dll.wglGetProcAddress(name.encode())
            if address in (None, 0, 1, 2, 3, -1):
                address = ctypes.cast(getattr(self.dll, name), c_void_p).value
            self.cache[name] = ctypes.WINFUNCTYPE(result, *types)(address)
        return self.cache[name]

    def log(self, kind, number):
        length = c_int()
        self.call(f"glGet{kind}iv", None, c_uint, c_uint, c_void_p)(number, 0x8B84, ctypes.byref(length))
        text = ctypes.create_string_buffer(length.value + 1)
        self.call(f"glGet{kind}InfoLog", None, c_uint, c_int, c_void_p, c_char_p)(number, length.value + 1, None, text)
        return text.value.decode("utf-8", "replace").strip()

    def status(self, kind, number, what):
        value = c_int()
        self.call(f"glGet{kind}iv", None, c_uint, c_uint, c_void_p)(number, what, ctypes.byref(value))
        return bool(value.value)

    def shader(self, kind, source):
        number = self.call("glCreateShader", c_uint, c_uint)(kind)
        text = c_char_p(source.encode("utf-8"))
        self.call("glShaderSource", None, c_uint, c_int, c_void_p, c_void_p)(number, 1, ctypes.byref(text), None)
        self.call("glCompileShader", None, c_uint)(number)
        return number, self.status("Shader", number, 0x8B81), self.log("Shader", number)

    def program(self, *shaders):
        number = self.call("glCreateProgram", c_uint)()
        for shader in shaders:
            self.call("glAttachShader", None, c_uint, c_uint)(number, shader)
        self.call("glLinkProgram", None, c_uint)(number)
        return number, self.status("Program", number, 0x8B82), self.log("Program", number)

    def delete(self, program, *shaders):
        for shader in shaders:
            self.call("glDeleteShader", None, c_uint)(shader)
        if program:
            self.call("glDeleteProgram", None, c_uint)(program)


class Reference:
    """shaderc from the natives of a game version, only for sources without old built-ins."""

    def __init__(self, folder):
        found = sorted(Path(folder, "versions").glob("*/natives/**/shaderc.dll"))
        self.dll = ctypes.CDLL(str(found[-1])) if found else None
        if self.dll:
            for name in ("compiler_initialize", "compile_options_initialize", "compile_into_spv", "result_get_error_message"):
                getattr(self.dll, "shaderc_" + name).restype = c_void_p
            self.dll.shaderc_result_get_num_warnings.restype = c_size_t
            self.compiler = c_void_p(self.dll.shaderc_compiler_initialize())
            self.options = c_void_p(self.dll.shaderc_compile_options_initialize())
            self.dll.shaderc_compile_options_set_target_env(self.options, 1, 450)
            self.dll.shaderc_compile_options_set_auto_map_locations(self.options, True)
            self.dll.shaderc_compile_options_set_auto_bind_uniforms(self.options, True)

    def check(self, kind, source):
        text = source.replace("330 compatibility", "330 core").encode("utf-8")
        result = c_void_p(self.dll.shaderc_compile_into_spv(self.compiler, text, c_size_t(len(text)), int(kind == FRAGMENT),
                                                            b"0", b"main", self.options))
        message = ctypes.cast(self.dll.shaderc_result_get_error_message(result), c_char_p).value.decode("utf-8", "replace")
        self.dll.shaderc_result_release(result)
        return message.strip()


@lru_cache(None)
def read(path):
    return path.read_text("utf-8")


def expand(text, name, defines=(), options=None):
    """Resolves includes like the loaders do. Returns the source and the origin of every line."""
    lines, origin = [], []

    def add(text, name, depth):
        if depth > 10:
            raise RecursionError(name)
        for number, line in enumerate(text.splitlines(), 1):
            include = re.match(r'\s*#include\s+"([^"]+)"', line)
            if include:
                path = SHADERS / include[1].lstrip("/") if include[1][0] == "/" else (SHADERS / name).parent / include[1]
                add(read(path), path.relative_to(SHADERS).as_posix(), depth + 1)
                continue
            if options:
                line = change(line, options)
            lines.append(line)
            origin.append(f"{name}:{number}")
            if line.startswith("#version"):
                for define in defines:
                    lines.append(f"#define {define}")
                    origin.append("loader")

    add(text, name, 0)
    return "\n".join(lines) + "\n", origin


def change(line, options):
    found = re.match(r"(?://)?#define (\w+)(?= |$)|const (?:int|float) (\w+)(?= =)", line)
    name = found and (found[1] or found[2])
    if name not in options:
        return line
    value = options[name]
    if isinstance(value, bool):
        return ("" if value else "//") + f"#define {name}"
    return re.sub(r"(#define \w+ |= )[^ ;]+", lambda m: m[1] + value, line, count=1)


def concerned(name, text, option):
    """Does this source use the option outside of the libraries that have their own test programs?"""
    seen, queue = set(), [text]
    while queue:
        source = queue.pop()
        if re.search(rf"\b{option}\b", source):
            return True
        for path in re.findall(r'#include "/((?:program|lib)/\w+\.glsl)"', source):
            if path not in seen and (path.startswith("program/") or Path(path).stem in OWN):
                seen.add(path)
                queue.append(read(SHADERS / path))
    return False


def locate(log, origin):
    def name(match):
        number = int(match[1])
        return origin[number - 1] + " " if 0 < number <= len(origin) else match[0]
    return re.sub(r"\b0:(\d+)\b:?\s?", name, log)


def library_sources():
    """One test program per dimension and stage that pulls in every library."""
    body = "".join(f'#include "/lib/{name}.glsl"\n' for name in LIBRARIES if (SHADERS / "lib" / f"{name}.glsl").exists())
    for world in ["OVERWORLD", "OVERWORLD\n#define MODDED", "NETHER", "END"]:
        head = f"#version 330 compatibility\n#define {world}\n"
        yield (f"lib {world.split()[-1]}",
               {VERTEX: head + "#define VERTEX\n" + body + "void main() {\n    gl_Position = vec4(0.0, 0.0, 0.0, 1.0);\n}\n",
                FRAGMENT: head + "#define FRAGMENT\n" + body
                + "layout(location = 0) out vec4 result;\nvoid main() {\n    result = vec4(1.0);\n}\n"})


def pack_sources():
    for world in ["", *WORLDS]:
        for path in sorted((SHADERS / world).glob("*.vsh")):
            yield f"{world}/{path.stem}".lstrip("/"), stages(path)
        for path in sorted((SHADERS / world).glob("*.csh")):
            yield f"{world}/{path.stem}".lstrip("/"), {COMPUTE: path.read_text("utf-8")}


def stages(path):
    """Sources of all stages that a program has, path is the one of its vertex shader."""
    found = {kind: path.with_suffix(ending) for kind, ending in ENDINGS.items()}
    return {kind: file.read_text("utf-8") for kind, file in found.items() if kind != GEOMETRY or file.exists()}


def prepare(name, kind, text, macros, options):
    """Source of one stage as the loader hands it to the driver."""
    source, origin = expand(text, name, macros + COMMON, options)
    if Path(name).name.startswith("dh_") and kind == VERTEX:
        # The loader adds this line by itself
        source = re.sub(r"^#version.*$", r"\g<0> \n#define dhMaterialId int(gl_Vertex.w)", source, count=1, flags=re.M)
        origin.insert(1, "loader")
    return source, origin


def variants_of(default, values):
    return [not default] if values is None else sorted({values[0], values[-1]} - {default})


def survey(task):
    """All different programs that one entry file can become. Gives (key, options) pairs."""
    loader, name, texts, fixed = task
    options = read_options()

    def look(changes):
        keys, touched = [], set()
        for kind, text in texts.items():
            source, _ = prepare(name, kind, text, LOADERS[loader], {**fixed, **changes})
            try:
                key, names = reduce(source.split("\n"), options)
            except Unsure:
                key, names = source, set(options)
            keys.append(hashlib.sha256(f"{kind}\n{key}".encode()).hexdigest())
            touched |= names
        return tuple(keys), touched

    key, touched = look({})
    found = [(key, {})]
    whole = "".join(texts.values())
    for option in sorted(touched):
        # The other libraries are tested with this option in the programs of library_sources
        if option not in fixed and (name.startswith("lib ") or concerned(name, whole, option)):
            found += [(look({option: value})[0], {option: value}) for value in variants_of(*options[option])]
    return loader, name, texts, found


def build(task):
    """Compiles the variants of one entry file, stages that several of them share only once."""
    loader, name, texts, wanted, fixed, folder = task
    driver, reference = Driver(), Reference(folder) if folder else None
    failed, shaders = [], {}
    for keys, options in wanted:
        where = f"{loader}, {name}, {options or 'varsayılan'}"
        built = []
        for key, (kind, text) in zip(keys, texts.items()):
            if key not in shaders:
                source, origin = prepare(name, kind, text, LOADERS[loader], {**fixed, **options})
                number, good, log = driver.shader(kind, source)
                log = second_opinion(reference, kind, source, log)
                shaders[key] = number
                if log or not good:
                    failed.append((locate(log, origin) or "derlenmedi", where))
            built.append(shaders[key])
        program, good, log = driver.program(*built)
        if log or not good:
            failed.append((log or "bağlanmadı", where))
        driver.delete(program)
    driver.delete(0, *shaders.values())
    return len(wanted), failed


def second_opinion(reference, kind, source, log):
    if reference and reference.dll and kind in (VERTEX, FRAGMENT) and "gl_Vertex" not in source and "ftransform" not in source:
        return "\n".join(filter(None, [log, reference.check(kind, source.replace("gl_MultiTexCoord0", "vec4(gl_VertexID)"))]))
    return log


def quick(loaders, sources, fixed, folder, jobs):
    """Every option once, but no code twice."""
    tasks = [(loader, name, texts, fixed) for loader, macros in loaders for name, texts in sources
             if not Path(name).name.startswith("dh_") or "DISTANT_HORIZONS" in macros]
    seen, work, total = set(), [], 0
    # The driver gives its memory back late, so no process lives long
    with Pool(jobs, maxtasksperchild=12) as pool:
        for loader, name, texts, found in pool.imap(survey, tasks, chunksize=2):
            total += len(found)
            wanted = []
            for keys, options in found:
                if keys not in seen:
                    seen.add(keys)
                    wanted.append((keys, options))
            if wanted:
                work.append((loader, name, texts, wanted, fixed, folder))
        print(f"{total} çeşitten {len(seen)} tanesi farklı kod, {len({key for keys in seen for key in keys})} farklı aşama", flush=True)
        if "--count" in sys.argv:
            return {}, 0
        failed, count = {}, 0
        for number, errors in pool.imap_unordered(build, sorted(work, key=lambda w: -len(w[3]))):
            count += number
            for log, where in errors:
                failed.setdefault(log, where)
    return failed, count


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    folders = [a for a in sys.argv[1:] if not a.startswith("--")]
    driver = Driver()
    reference = Reference(folders[0]) if folders else None
    print(driver.name + (", shaderc" if reference and reference.dll else ""))

    given = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    fixed = dict(pair.split("=", 1) for pair in given.get("set", "").split(",") if pair)
    fixed = {name: {"on": True, "off": False}.get(value, value) for name, value in fixed.items()}
    sources = [s for s in [*library_sources(), *pack_sources()] if given.get("only", "") in s[0]]
    loaders = list(LOADERS.items())
    loaders = loaders if "loader" not in given else [loaders[int(given["loader"])]]
    if "--all" in sys.argv and "--full" not in sys.argv:
        jobs = int(given.get("jobs", max(1, min(6, os.cpu_count() // 2))))
        return report(*quick(loaders, sources, fixed, folders[0] if folders else None, jobs))
    variants = [{}]
    if "--all" in sys.argv:
        for name, (default, values) in read_options().items():
            variants += [{name: value} for value in variants_of(default, values)]

    failed, count = {}, 0
    for loader, macros in loaders:
        for options in variants:
            for name, texts in sources:
                if options and not name.startswith("lib ") and not concerned(name, "".join(texts.values()), *options):
                    continue
                # Distant Horizons only runs on Iris
                far = Path(name).name.startswith("dh_")
                if far and "DISTANT_HORIZONS" not in macros:
                    continue
                built = []
                for kind, text in texts.items():
                    source, origin = prepare(name, kind, text, macros, {**fixed, **options})
                    number, good, log = driver.shader(kind, source)
                    log = second_opinion(reference, kind, source, log)
                    if log or not good:
                        failed.setdefault(locate(log, origin) or "derlenmedi", f"{loader}, {name}, {options or 'varsayılan'}")
                    built.append(number)
                program, good, log = driver.program(*built)
                if log or not good:
                    failed.setdefault(log or "bağlanmadı", f"{loader}, {name}, {options or 'varsayılan'}")
                driver.delete(program, *built)
                count += 1
    return report(failed, count)


def report(failed, count):
    for log, where in failed.items():
        print(f"\n{where}\n{log}")
    print(f"{count} program derlendi, " + (f"{len(failed)} farklı hata" if failed else "sorun yok"))
    return bool(failed)


if __name__ == "__main__":
    sys.exit(main())
