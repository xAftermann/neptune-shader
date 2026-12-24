# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.

# python tools/check.py [.minecraft folder]
# Compares options, menu, profiles, language files and id lists with each other.
# With a .minecraft folder the block, item and entity names are compared with the installed versions.

import json
import re
import sys
import zipfile
from itertools import combinations
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHADERS = ROOT / "shaders"
WORLDS = ["", "world0/", "world-1/", "world1/"]
BUTTONS = {"ABOUT", "TONEMAP", "AURORA", "GLOWING_ORES", "CLOUD_STYLE", "OUTLINE_STYLE", "DEBUG_VIEW",
           "UNDERWATER_DISTORTION", "ENTITY_SHADOWS", "INTERACTIVE_WATER_PHYSICS", "NETHER_PORTAL_STYLE",
           "LIGHT_FLICKER", "BLOOD_MOON", "COLOR_PROFILE", "DOF_MODE", "MOTION_BLUR", "ANAMORPHIC_FLARE", "INTERACTIVE_FOLIAGE",
           "SOLAR_ECLIPSE", "ELYTRA_SPEED_LINES", "GLINT_STYLE",
           "UNDERWATER_CLARITY", "UNDERWATER_CAUSTICS", "UNDERWATER_MARINE_SNOW", "WATER_TURBIDITY_BLUR", "CREATURE_DETAIL", "LUSH_FOLIAGE", "SEASONS"}

PROGRAMS = {"shadow", "shadow_entities", "shadow_block", "final", "dh_terrain", "dh_water", "dh_generic", "dh_shadow", "deferred", "composite"}
PROGRAMS |= {f"deferred{i}" for i in range(1, 3)} | {f"composite{i}" for i in range(1, 15)}
PROGRAMS |= {"gbuffers_" + n for n in """basic line skybasic skytextured clouds terrain damagedblock textured textured_lit
    entities entities_glowing entities_translucent block block_translucent hand hand_water water weather beaconbeam armor_glint
    spidereyes lightning""".split()}

# Names that Iris adds on its own
IRIS_ENTITIES = {"name_tag", "entity_shadow", "entity_flame", "current_player", "end_crystal_beam"}

errors = []


def fail(where, text):
    errors.append(f"{where}: {text}")


def preprocess(text, macros):
    out, stack = [], []
    for line in text.splitlines():
        word = line.split() or [""]
        if word[0] in ("#ifdef", "#ifndef"):
            stack.append((word[1] in macros) == (word[0] == "#ifdef"))
        elif word[:2] == ["#if", "defined"]:
            assert set(word[3::3]) <= {"&&"} and set(word[1::3]) == {"defined"}, line
            stack.append(all(name in macros for name in word[2::3]))
        elif word[0] == "#if":
            name, op, number = word[1:4]
            assert op in (">", ">="), line
            stack.append(int(macros.get(name, 0)) >= int(number) + (op == ">"))
        elif word[0] == "#else":
            stack[-1] = not stack[-1]
        elif word[0] == "#endif":
            stack.pop()
        elif all(stack):
            out.append(line)
    assert not stack, "open #if"
    return "\n".join(out)


def properties(text, where):
    text = re.sub(r"\\\n[ \t]*", "", text)
    found = []
    for line in text.splitlines():
        if line.strip() and not line.lstrip().startswith("#"):
            key, sep, value = line.partition("=")
            if not sep:
                fail(where, f"satırda = yok: {line[:60]}")
            found.append((key.strip(), value.strip()))
    return found


def read_options():
    source = SHADERS / "lib" / "settings.glsl"
    if not source.exists():
        source = ROOT / "docs" / "mimari.md"
    options = {}
    for line in source.read_text("utf-8").splitlines():
        valued = re.match(r"(?:#define (\w+) (\S+)|const (?:int|float) (\w+) = (\S+);) // \[([^\]]+)\]", line)
        switch = re.match(r"(//)?#define (\w+)$", line)
        if valued:
            name, default = valued[1] or valued[3], valued[2] or valued[4]
            values = valued[5].split()
            if default not in values:
                fail(source.name, f"{name} varsayılanı listede yok")
            if len(set(values)) != len(values) or [float(v) for v in values] != sorted(float(v) for v in values):
                fail(source.name, f"{name} değerleri sıralı değil")
        elif switch:
            name, default, values = switch[2], not switch[1], None
        else:
            continue
        if name in options:
            fail(source.name, f"{name} iki kez tanımlı")
        options[name] = (default, values)
    return options


def check_switches(options):
    """The loaders only see a switch that a line of its own asks for, `#if defined` is not enough."""
    code = "\n".join(p.read_text("utf-8") for p in SHADERS.rglob("*.glsl"))
    for name, (_, values) in options.items():
        if values is None and not re.search(rf"^\s*#ifn?def {name}$", code, re.M):
            fail("settings.glsl", f"{name} hiçbir #ifdef satırında yok, menüde görünmez")


def check_text(path):
    raw = path.read_bytes()
    if b"\r" in raw or b"\t" in raw:
        fail(path.name, "CR veya sekme karakteri var")
    if path.suffix == ".properties" and any(b > 126 for b in raw):
        fail(path.name, "ASCII dışı karakter var")
    continued = False
    directive = r"#\s+(if|ifdef|ifndef|else|elif|endif|define|undef|include|error|line|pragma|version|extension|warning)\b"
    for number, line in enumerate(raw.decode("utf-8").split("\n"), 1):
        where = f"{path.name}:{number}"
        if line != line.rstrip():
            fail(where, "satır sonunda boşluk")
        if re.match(directive, line):
            fail(where, "yorum bir yönerge gibi başlıyor")
        if continued and (not line.strip() or line.lstrip().startswith("#")):
            fail(where, "devam eden satırın içinde yorum veya boş satır")
        continued = path.suffix == ".properties" and line.endswith("\\")
        if continued and not line.endswith(" \\"):
            fail(where, "ters bölüden önce boşluk yok")


def check_menu(options, entries):
    where = "shaders.properties"
    screens = {k: v.split() for k, v in entries if k == "screen" or re.fullmatch(r"screen\.\w+", k) and k != "screen.columns"}
    seen, used, queue = set(), set(), ["screen"]
    while queue:
        name = queue.pop()
        if name in seen:
            continue
        seen.add(name)
        items = screens.get(name)
        if items is None:
            fail(where, f"{name} tanımlı değil")
            continue
        if len(items) > 18 or len(items) != len(set(items)):
            fail(where, f"{name} 18 öğeyi aşıyor veya tekrar içeriyor")
        for item in items:
            if item.startswith("["):
                queue.append("screen." + item[1:-1])
            elif item != "<profile>":
                used.add(item)
                if item not in options:
                    fail(where, f"{name} bilinmeyen ayar {item}")
    for name in set(screens) - seen:
        fail(where, f"{name} menüden açılmıyor")
    for name in set(options) - used:
        fail(where, f"{name} menüde yok")

    sliders = dict(entries)["sliders"].split()
    wanted = {n for n, (_, values) in options.items() if values} - BUTTONS
    if len(sliders) != len(set(sliders)) or set(sliders) != wanted:
        fail(where, f"kaydırıcı listesi farklı: {sorted(set(sliders) ^ wanted)}")

    profiles = {}
    for key, value in entries:
        if not key.startswith("profile."):
            continue
        chosen = profiles[key[8:]] = {}
        for item in value.split():
            name, _, number = item.lstrip("!").partition("=")
            default, values = options.get(name, (None, None))
            if name not in options or bool(values) != bool(number) or values and number not in values or name in chosen:
                fail(where, f"{key} geçersiz öğe {item}")
            chosen[name] = number or not item.startswith("!")
    # A setting that stands at its default does not need a line in the others
    moved = [{n for n, v in p.items() if n in profiles["HIGH"] or v != options[n][0]} for p in profiles.values()]
    if any(names != set(profiles["HIGH"]) for names in moved):
        fail(where, "profiller aynı ayar kümesini içermiyor")
    for name, value in profiles["HIGH"].items():
        if options[name][0] != value:
            fail(where, f"HIGH profili {name} varsayılanından farklı")
    return set(screens) - {"screen"}, set(profiles)


def check_directives(entries):
    where = "shaders.properties"
    keys = [k for k, _ in entries]
    for key in {k for k in keys if keys.count(k) > 1}:
        fail(where, f"{key} iki kez yazılmış")
    factors = {"ZERO", "ONE", "SRC_COLOR", "ONE_MINUS_SRC_COLOR", "DST_COLOR", "ONE_MINUS_DST_COLOR", "SRC_ALPHA",
               "ONE_MINUS_SRC_ALPHA", "DST_ALPHA", "ONE_MINUS_DST_ALPHA", "SRC_ALPHA_SATURATE"}
    switched = {world: {} for world in WORLDS}
    for key, value in entries:
        parts = key.split(".")
        if parts[0] in ("blend", "alphaTest") and parts[1] not in PROGRAMS:
            fail(where, f"{key} bilinmeyen program")
        if parts[0] == "blend":
            if value != "off" and (len(value.split(" ")) != 4 or set(value.split(" ")) - factors):
                fail(where, f"{key} değeri hatalı")
            if len(parts) > 2 and not re.fullmatch("colortex[0-7]", parts[2]):
                fail(where, f"{key} bilinmeyen buffer")
        if parts[0] == "size" and not re.fullmatch(r"\d\.\d+ \d\.\d+", value):
            fail(where, f"{key} değeri hatalı")
        if parts[0] == "program":
            world, _, name = parts[1].rpartition("/")
            world = world + "/" if world else ""
            if name not in PROGRAMS or world not in switched:
                fail(where, f"{key} bilinmeyen program")
            switched[world][name] = value
    for world in WORLDS[1:]:
        # Only the Nether can leave out its shadow pass
        if {k: v for k, v in switched[world].items() if world != "world-1/" or "shadow" not in k} != switched[""]:
            fail(where, f"{world} için program satırları eksik")


def check_languages(options, screens, profiles):
    keys = {}
    for path in sorted((SHADERS / "lang").glob("*.lang")):
        found = keys[path.name] = {}
        for number, line in enumerate(path.read_text("utf-8").splitlines(), 1):
            if not line or line.startswith("#"):
                continue
            key, sep, value = line.partition("=")
            where = f"{path.name}:{number}"
            if not sep or not value or key != key.strip() or value != value.strip():
                fail(where, "boş değer veya = çevresinde boşluk")
            if "%" in value or "\\" in value:
                fail(where, "yüzde işareti veya ters bölü")
            if key in found:
                fail(where, f"{key} iki kez yazılmış")
            if key.endswith(".comment") and len(value.split(". ")) > 4:
                fail(where, "açıklama çok uzun")
            if key.startswith("option.") and not key.endswith(".comment") and len(value) > 24:
                fail(where, f"etiket düğmeye sığmaz: {value}")
            found[key] = value

        needed = {"profile.comment"}
        for name in list(screens) + ["option." + n for n in options] + ["profile." + n for n in profiles]:
            needed |= {name, name + ".comment"}
        for key in needed - set(found):
            fail(path.name, f"{key} eksik")
        labeled = set()
        for key in set(found) - needed:
            kind, _, rest = key.partition(".")
            name, _, value = rest.partition(".")
            values = options.get(name, (None, None))[1]
            if not values or kind not in ("value", "suffix") or kind == "value" and value not in values:
                fail(path.name, f"{key} hiçbir şeye ait değil")
            labeled.add((kind, name))
        for kind, name in labeled:
            if kind == "suffix" and ("value", name) in labeled:
                fail(path.name, f"{name} hem suffix hem value kullanıyor")
    first, *others = keys
    for other in others:
        for key in set(keys[first]) ^ set(keys[other]):
            fail("lang", f"{key} yalnızca bir dilde var")


def read_ids(name, macros):
    text = preprocess((SHADERS / f"{name}.properties").read_text("ascii"), macros)
    ids = []
    for key, value in properties(text, f"{name}.properties"):
        number = re.fullmatch(name + r"\.(\d+)", key)
        if not number:
            fail(f"{name}.properties", f"bilinmeyen anahtar {key}")
            continue
        for item in value.split():
            parts = [item] if item.startswith("%") else item.split(":")
            # The name of a mod may stand in front of the block
            size = 2 if len(parts) > 1 and "=" not in parts[1] else 1
            ids.append((int(number[1]), ":".join(parts[:size]), dict(s.split("=") for s in parts[size:])))
    numbers = [k for k, _ in properties(text, name)]
    for key in {k for k in numbers if numbers.count(k) > 1}:
        fail(f"{name}.properties", f"{key} iki kez yazılmış")
    return ids


def check_ids():
    lists = {}
    for macros in ({"MC_VERSION": 11605}, {"MC_VERSION": 12104, "IRIS_TAG_SUPPORT": 2}, {"MC_VERSION": 12111, "IRIS_TAG_SUPPORT": 2}):
        for name in ("block", "item", "entity"):
            ids = lists[name] = read_ids(name, macros)
            groups = {}
            for number, target, states in ids:
                groups.setdefault(target, []).append((number, states))
            for target, group in groups.items():
                for (a, first), (b, second) in combinations(group, 2):
                    if all(second.get(k, v) == v for k, v in first.items()):
                        fail(f"{name}.properties", f"{target} hem {a} hem {b} altında")
    blocks = {}
    for number, target, _ in lists["block"]:
        blocks.setdefault(target, set()).add(number)
    for number, target, _ in lists["item"]:
        if target in blocks and number not in blocks[target]:
            fail("item.properties", f"{target} numarası block.properties ile aynı değil")
    return lists


def own_names():
    """What our own mods add, by the name of the mod. Empty where their folders are missing."""
    names = {}
    for assets in (ROOT / "NeptuneMods").glob("*/common/src/main/resources/assets/*"):
        lang = assets / "lang" / "en_us.json"
        if (assets / "blockstates").is_dir() and lang.is_file():
            mine = names.setdefault(assets.name, set())
            mine |= {f"{assets.name}:{f.stem}" for f in (assets / "blockstates").glob("*.json")}
            for key in json.loads(lang.read_text(encoding="utf-8")):
                kind, _, rest = key.partition(f".{assets.name}.")
                if kind in ("entity", "item") and "." not in rest:
                    mine.add(f"{assets.name}:{rest}")
    return names


def check_names(lists, folder):
    names = {"block": set(), "item": set(), "entity": set()}
    jars = 0
    for jar in Path(folder, "versions").glob("*/*.jar"):
        if not zipfile.is_zipfile(jar):
            continue
        with zipfile.ZipFile(jar) as pack:
            files = pack.namelist()
            lang = next((f for f in files if f == "assets/minecraft/lang/en_us.json"), None)
            if not lang:
                continue
            jars += 1
            names["block"] |= {Path(f).stem for f in files if f.startswith("assets/minecraft/blockstates/") and f.endswith(".json")}
            for key in json.loads(pack.read(lang)):
                kind, _, rest = key.partition(".minecraft.")
                if kind in names and "." not in rest:
                    names[kind].add(rest)
    if not jars:
        fail("sürümler", f"{folder} içinde okunabilir sürüm yok")
        return
    # Removed or renamed before the oldest installed version
    names["block"] |= {"grass_path", "lava_cauldron", "water_cauldron"}
    names["item"] |= names["block"]
    names["entity"] |= IRIS_ENTITIES
    own = own_names()
    for kind, ids in lists.items():
        for number, target, _ in ids:
            if ":" in target:
                if target.split(":")[0] in own and target not in own[target.split(":")[0]]:
                    fail(f"{kind}.properties", f"{number}: {target} o modda yok")
            elif target[0] != "%" and not target.startswith("trim_") and target not in names[kind]:
                fail(f"{kind}.properties", f"{number}: {target} kurulu sürümlerin hiçbirinde yok")
    print(f"{jars} sürümün adlarıyla karşılaştırıldı")


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    for path in [*SHADERS.glob("*.properties"), *SHADERS.glob("lang/*.lang")]:
        check_text(path)
    options = read_options()
    check_switches(options)
    text = (SHADERS / "shaders.properties").read_text("ascii")
    entries = properties(preprocess(text, {}), "shaders.properties")
    screens, profiles = check_menu(options, entries)
    check_directives(entries)
    check_languages(options, screens, profiles)
    lists = check_ids()
    if len(sys.argv) > 1:
        check_names(lists, sys.argv[1])
    print(f"{len(options)} ayar, {len(screens) + 1} ekran, {len(profiles)} profil, "
          + ", ".join(f"{len(ids)} {kind}" for kind, ids in lists.items()))
    for error in sorted(set(errors)):
        print(error)
    print(f"{len(set(errors))} hata" if errors else "Sorun yok")
    return bool(errors)


if __name__ == "__main__":
    sys.exit(main())
