# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.

# Optional 3D audio mods from Modrinth for use next to the shader pack.
# Usage: python tools/install_neptune_audio.py [--minecraft 1.21.1] [--loader fabric] [--mods FOLDER] [--yes] [--dry-run]

import argparse
import hashlib
import json
import os
import pathlib
import sys
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.modrinth.com/v2/"
FILE_HOST = "cdn.modrinth.com"
AGENT = {"User-Agent": "neptune-local/1.0"}
LOADERS = ("fabric", "neoforge")
# slug: (title, start of its jar names, what it does)
MODS = {
    "sound-physics-remastered": ("Sound Physics Remastered", "sound-physics-remastered", "yankı ve duvar arkası boğukluk"),
    "presence-footsteps": ("Presence Footsteps", "presencefootsteps", "zemine göre ayak sesi"),
    "ambientsounds": ("AmbientSounds 6", "ambientsounds", "bölge, rüzgar ve mağara sesi"),
}
LIBRARIES = {
    "creativecore": ("CreativeCore", "creativecore", "AmbientSounds için gerekli"),
    "fabric-api": ("Fabric API", "fabric-api", "Fabric modları için gerekli"),
}
# Needed even where a release forgot to list it on Modrinth.
NEEDS = {"ambientsounds": ("creativecore",)}
NAMES = {**MODS, **LIBRARIES}
OPTIONAL = ("Bu modlar tamamen isteğe bağlıdır.\n"
            "Neptune_Shader.zip hiçbiri kurulu olmadan da eksiksiz çalışır.")


class Problem(Exception):
    """An error that is shown to the player as one plain sentence."""


def request(url):
    try:
        return urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=30)
    except urllib.error.HTTPError as error:
        raise Problem(f"Modrinth {error.code} hatası verdi") from error
    except OSError as error:
        raise Problem("Modrinth'e bağlanılamadı, internet bağlantını denetle") from error


def ask_api(path, **query):
    text = urllib.parse.urlencode({key: json.dumps(value) for key, value in query.items()})
    try:
        with request(f"{API}{path}?{text}") as answer:
            return json.load(answer)
    except (ValueError, OSError) as error:
        raise Problem("Modrinth'ten okunamayan bir yanıt geldi") from error


def newest(slug, minecraft, loader):
    """Returns the newest version with its jar, or None if the mod has none for this game."""
    found = ask_api(f"project/{slug}/version", game_versions=[minecraft], loaders=[loader])
    for version in sorted(found, key=lambda item: item["date_published"], reverse=True):
        files = [item for item in version["files"] if item["filename"].lower().endswith(".jar")]
        if files:
            return version, next((item for item in files if item.get("primary")), files[0])
    return None


def needed(slug, version, ids):
    """Slugs of the libraries that a version cannot start without."""
    listed = [ids.get(item["project_id"]) for item in version["dependencies"] if item["dependency_type"] == "required"]
    if None in listed:
        raise Problem("tanınmayan bir ek mod istiyor")
    return list(dict.fromkeys([*listed, *NEEDS.get(slug, ())]))


def installed(folder, slug):
    """Jars of the same mod that already lie in the folder."""
    if not folder.is_dir():
        return []
    return [path for path in sorted(folder.iterdir())
            if path.suffix.lower() == ".jar" and path.name.lower().startswith(NAMES[slug][1])]


def digest(path):
    total = hashlib.sha512()
    with path.open("rb") as source:
        while block := source.read(1 << 20):
            total.update(block)
    return total.hexdigest()


def megabytes(size):
    return f"{size / 1e6:.1f} MB".replace(".", ",")


def download(item, folder, label):
    """Loads one jar next to its final place and returns that path once size and checksum agree."""
    name = item["filename"]
    address = urllib.parse.urlsplit(item["url"])
    if pathlib.PureWindowsPath(name).name != name or address.scheme != "https" or address.hostname != FILE_HOST:
        raise Problem("beklenmeyen dosya adı ya da adresi, indirilmedi")
    part = folder / (name + ".part")
    total, size = hashlib.sha512(), 0
    try:
        with request(item["url"]) as source, part.open("wb") as target:
            while block := source.read(1 << 18):
                size += len(block)
                if size > item["size"]:
                    break
                total.update(block)
                target.write(block)
                if sys.stdout.isatty():
                    print(f"\r  {label}: %{100 * size // item['size']}", end="", flush=True)
        if size != item["size"] or total.hexdigest() != item["hashes"]["sha512"]:
            raise Problem("dosya eksik ya da bozuk indi")
    except BaseException as error:
        part.unlink(missing_ok=True)
        if isinstance(error, OSError):
            raise Problem("dosya indirilemedi ya da klasöre yazılamadı") from error
        raise
    finally:
        if sys.stdout.isatty():
            print("\r" + " " * 60 + "\r", end="")
    return part


def install(slug, item, folder):
    """Puts the jar in place. An older jar of the same mod is renamed, never deleted."""
    title = NAMES[slug][0]
    target = folder / item["filename"]
    before = installed(folder, slug)
    if target in before and len(before) == 1 and digest(target) == item["hashes"]["sha512"]:
        return "zaten güncel"
    part = download(item, folder, title)
    moved = []
    try:
        for path in before:
            spare = path.with_name(path.name + ".old")
            os.replace(path, spare)
            moved.append((path, spare))
        os.replace(part, target)
    except OSError as error:
        for path, spare in moved:
            os.replace(spare, path)
        part.unlink(missing_ok=True)
        raise Problem("eski dosya değiştirilemedi, Minecraft açıksa kapat") from error
    return "güncellendi, eski dosya .old olarak duruyor" if moved else "kuruldu"


def choose(question, default, valid, hint):
    while True:
        answer = input(f"{question} [{default}]: ").strip().strip('"') or default
        if valid(answer):
            return answer
        print(f"  {hint}")


def is_version(text):
    parts = text.split(".")
    return len(parts) in (2, 3) and all(part.isascii() and part.isdigit() for part in parts)


def collect(minecraft, loader, folder):
    """Finds the jars to install. A mod that cannot run is left out together with a reason."""
    ids = {item["id"]: item["slug"] for item in ask_api("projects", ids=list(NAMES))}
    plan, missing, libraries = {}, [], {}
    for slug, (title, _, _) in MODS.items():
        try:
            found = newest(slug, minecraft, loader)
            if not found:
                raise Problem(f"Minecraft {minecraft} ve {loader} için sürümü yok")
            extra = needed(slug, found[0], ids)
            for name in extra:
                if name not in libraries:
                    libraries[name] = newest(name, minecraft, loader)
                if not libraries[name]:
                    raise Problem(f"gereken {NAMES[name][0]} bu sürüm için yok")
                extra += [more for more in needed(name, libraries[name][0], ids) if more not in extra]
            if loader == "fabric" and "fabric-api" not in extra and not installed(folder, "fabric-api"):
                if "fabric-api" not in libraries:
                    libraries["fabric-api"] = newest("fabric-api", minecraft, loader)
                if libraries["fabric-api"]:
                    extra.append("fabric-api")
            for name in extra:
                # A Fabric API that is already there stays as it is: other mods were set up with it.
                if name != "fabric-api" or not installed(folder, name):
                    plan.setdefault(name, (*libraries[name], []))[2].append(slug)
            plan[slug] = (*found, [])
        except Problem as problem:
            missing.append(f"{title}: {problem}.")
    # Libraries first, so that a failed one can hold back the mods that need it.
    return dict(sorted(plan.items(), key=lambda entry: entry[0] in MODS)), missing


def arguments():
    parser = argparse.ArgumentParser(description="Neptune Shader için isteğe bağlı 3D ses modlarını kurar.")
    parser.add_argument("--minecraft", help="Minecraft sürümü, örnek 1.21.1")
    parser.add_argument("--loader", choices=LOADERS, help="mod yükleyici")
    parser.add_argument("--mods", help="mods klasörü")
    parser.add_argument("--yes", action="store_true", help="onay sormadan kur")
    parser.add_argument("--dry-run", action="store_true", help="yalnızca listele, hiçbir şey indirme")
    return parser.parse_args()


def main():
    options = arguments()
    standard = pathlib.Path(os.environ.get("APPDATA") or pathlib.Path.home()) / ".minecraft" / "mods"
    print(f"Neptune Shader 3D ses modları\n{OPTIONAL}\n")
    hint = "Sürümü 1.21.1 biçiminde yaz."
    if options.minecraft and not is_version(options.minecraft):
        raise Problem(hint)
    minecraft = options.minecraft or choose("Minecraft sürümü", "1.21.1", is_version, hint)
    loader = options.loader or choose("Mod yükleyici (fabric / neoforge)", "fabric", lambda text: text.lower() in LOADERS,
                                      "fabric ya da neoforge yaz.").lower()
    folder = options.mods or choose("mods klasörü", str(standard), bool, "")
    folder = pathlib.Path(os.path.expandvars(folder)).expanduser()
    if folder.exists() and not folder.is_dir():
        raise Problem(f"{folder} bir klasör değil.")

    print("\nModrinth'e soruluyor...\n")
    plan, missing = collect(minecraft, loader, folder)
    for slug, (version, item, _) in plan.items():
        title, _, purpose = NAMES[slug]
        channel = {"beta": ", beta", "alpha": ", alfa"}.get(version["version_type"], "")
        print(f"  {title} {version['version_number']}{channel}, {megabytes(item['size'])}: {purpose}")
    for line in missing:
        print(f"  Uyarı, atlandı: {line}")
    if not plan:
        print(f"\nKurulacak mod yok.\n{OPTIONAL}")
        return 0
    print(f"\nKlasör: {folder}\nToplam: en çok {megabytes(sum(item['size'] for _, item, _ in plan.values()))}")
    if options.dry_run:
        return 0
    if not options.yes and input("Kurulsun mu? (e/h) [e]: ").strip().lower() not in ("", "e", "evet", "y", "yes"):
        print("Hiçbir şey değiştirilmedi.")
        return 0

    try:
        folder.mkdir(parents=True, exist_ok=True)
    except OSError as error:
        raise Problem(f"{folder} oluşturulamadı.") from error
    print()
    held, failed = {}, 0
    for slug, (_, item, users) in plan.items():
        title = NAMES[slug][0]
        try:
            if slug in held:
                raise Problem(f"gereken {held[slug]} kurulamadı")
            print(f"  {title}: {install(slug, item, folder)}.")
        except Problem as problem:
            failed += 1
            held.update({user: title for user in users})
            print(f"  Uyarı, {title} atlandı: {problem}.")
    print(f"\nBitti. Modlar için Minecraft'ı {loader} profiliyle aç.\n{OPTIONAL}")
    return 1 if failed else 0


if __name__ == "__main__":
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(errors="replace")
    try:
        sys.exit(main())
    except Problem as problem:
        sys.exit(f"\nOlmadı: {problem}\n{OPTIONAL}")
    except (KeyboardInterrupt, EOFError):
        sys.exit("\nDurduruldu, yarım dosya bırakılmadı.")
