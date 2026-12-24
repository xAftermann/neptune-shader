# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.
"""Shows or publishes the version in version.properties on Modrinth, CurseForge and GitHub.

    python tools/publish.py                      dry run, shows what would go where and sends nothing
    python tools/publish.py --publish            publishes
    python tools/publish.py --build              tests, builds and checks everything first, also with --publish
    python tools/publish.py --platform modrinth  only this store, several with a comma: github, modrinth, curseforge
    python tools/publish.py --only fabric-1.21   only files whose target has one of these names (mod)
    python tools/publish.py --check [--tag v1.2.0]  only checks version.properties, CHANGELOG.md and the tag

Every repository holds the same copy of this file. Tokens and project ids come from the environment or from .env, see
.env.example. GitHub goes through the gh program and its own login. What is already online is left out, so a run that
broke off can be started again. Only the Python standard library is needed."""
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
# Remembers what CurseForge has, its upload interface cannot tell
LEDGER = ROOT / "build" / "published.json"
MODRINTH = "https://api.modrinth.com/v2"
CURSEFORGE = "https://minecraft.curseforge.com/api"
STORES = ("modrinth", "curseforge", "github")
VERSION = re.compile(r"\d+\.\d+\.\d+(?:-(alpha|beta|rc)(?:\.\d+)?)?")
LABELS = {"fabric": "Fabric", "quilt": "Quilt", "forge": "Forge", "neoforge": "NeoForge", "iris": "Iris", "optifine": "OptiFine"}


def properties(path):
    lines = (line.strip() for line in path.read_text(encoding="utf-8").splitlines())
    return {k.strip(): v.strip() for k, v in (line.split("=", 1) for line in lines if "=" in line and not line.startswith("#"))}


CENTRAL = properties(ROOT / "version.properties")


def run(*args, check=True):
    done = subprocess.run(args, cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
    if check and done.returncode:
        sys.exit(f"{' '.join(args[:3])}: {done.stderr.strip()}")
    return done.stdout.strip() if done.returncode == 0 else None


def environment():
    """Takes the lines of .env that are not set already."""
    path = ROOT / ".env"
    if not path.is_file():
        return
    if run("git", "ls-files", ".env"):
        sys.exit(".env git içinde duruyor, önce çıkar ve içindeki jetonları yenile")
    for key, value in properties(path).items():
        if value:
            os.environ.setdefault(key, value.strip("\"'"))


def notes(version):
    """The section of a version in CHANGELOG.md, `## 1.2.0` or `## [1.2.0] - 2026-12-22`."""
    log = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")
    found = re.search(rf"^## \[?{re.escape(version)}\]?(?: - [\d-]+)?[ \t]*\n(.*?)(?=^## |\Z)", log, re.M | re.S)
    if not found or not found[1].strip():
        sys.exit(f"CHANGELOG.md içinde {version} bölümü yok")
    invite = CENTRAL.get("discord")
    return found[1].strip() + (f"\n\nQuestions, bugs and ideas: {invite}" if invite else "")


def channel(version):
    found = VERSION.fullmatch(version)
    if not found:
        sys.exit(f"version.properties: {version} geçerli bir sürüm değil, örnek: 1.2.0 veya 1.2.0-beta.1")
    return {"alpha": "alpha", "beta": "beta", "rc": "beta"}.get(found[1], "release")


def files(version, only):
    """Everything that belongs to the version: file, title, version number, loaders and game versions."""
    games = CENTRAL["minecraft"].split(",")
    if CENTRAL["kind"] == "shader":
        return [{"id": "shader", "path": DIST / f"Neptune_Shader-v{version}.zip", "title": f"{CENTRAL['name']} {version}",
                 "number": version, "loaders": CENTRAL["loaders"].split(","), "games": games}]
    sys.path.insert(0, str(ROOT / "tools"))
    import buildmod
    out = []
    for target in buildmod.choose(only):
        name, loader, _, low, high = target
        span = low if low == high else f"{low}–{high}"
        labels = [loader] + ["quilt"] * (loader == "fabric" and CENTRAL.get("quilt") == "true")
        number = buildmod.version(target)
        out.append({"id": name, "path": DIST / f"{CENTRAL['name']}-{number}.jar", "title": f"{CENTRAL['name']} {version} ({LABELS[loader]} {span})",
                    "number": number, "loaders": labels, "games": games[games.index(low):games.index(high) + 1]})
    if not out:
        sys.exit("--only hiçbir hedefe uymuyor")
    return out


def build():
    """Everything a release needs, the same steps as on GitHub."""
    python = [sys.executable, "-B"]
    if CENTRAL["kind"] == "shader":
        steps = [[*python, "tools/entries.py", "--check"], [*python, "tools/check.py"], [*python, "tools/checkbridge.py"], [*python, "tools/pack.py"]]
    else:
        gradle = [str(ROOT / "gradlew.bat")] if os.name == "nt" else ["sh", "gradlew"]
        steps = [[*gradle, "test", "--no-daemon"], [*python, "tools/buildmod.py"], [*python, "tools/checkmod.py"]]
    for step in steps:
        print(">", *step[-2:], flush=True)
        if subprocess.run(step, cwd=ROOT, env={**os.environ, "PYTHONIOENCODING": "utf-8"}).returncode:
            sys.exit("Bu adım başarısız, hiçbir şey yayınlanmadı")


class Straight(urllib.request.HTTPRedirectHandler):
    """Follows no redirect, a token must not travel to another address."""

    def redirect_request(self, *args):
        return None


WEB = urllib.request.build_opener(Straight)


def send(url, headers, body=None):
    headers = {"User-Agent": f"{CENTRAL['repository']}/{CENTRAL['version']}", **headers}
    for attempt in range(6):
        try:
            with WEB.open(urllib.request.Request(url, data=body, headers=headers), timeout=180) as answer:
                return json.loads(answer.read() or b"null")
        except urllib.error.HTTPError as e:
            text = e.read().decode("utf-8", "replace")[:400]
            if e.code == 429 and attempt < 5:
                wait = e.headers.get("Retry-After") or e.headers.get("X-Ratelimit-Reset") or ""
                time.sleep(min(int(wait), 90) if wait.isdigit() else 20)
                continue
            raise RuntimeError(f"{url.split('?')[0]}: HTTP {e.code} {text}") from None
        except urllib.error.URLError as e:
            raise RuntimeError(f"{url.split('?')[0]}: {e.reason}") from None


def form(field, data, path):
    """A multipart body with one JSON field and one file."""
    line = uuid.uuid4().hex
    head = (f"--{line}\r\nContent-Disposition: form-data; name=\"{field}\"\r\nContent-Type: application/json\r\n\r\n"
            f"{json.dumps(data)}\r\n--{line}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"{path.name}\"\r\n"
            "Content-Type: application/octet-stream\r\n\r\n")
    return f"multipart/form-data; boundary={line}", head.encode() + path.read_bytes() + f"\r\n--{line}--\r\n".encode()


class Store:
    """What both stores have in common: a token, a project and a list of files that are missing there."""

    def __init__(self, name):
        self.name = name
        self.token = os.environ.get(f"{name.upper()}_TOKEN", "")
        self.key = f"{name.upper()}_{CENTRAL['kind'].upper()}_ID"
        self.project = os.environ.get(self.key, "")
        self.missing = [k for k, v in ((f"{name.upper()}_TOKEN", self.token), (self.key, self.project)) if not v]


class Modrinth(Store):
    def __init__(self):
        super().__init__("modrinth")
        self.headers = {"Authorization": self.token}

    def prepare(self, items):
        """Turns the project name into its id and returns the numbers of the versions that are there."""
        project = send(f"{MODRINTH}/project/{self.project}", self.headers)
        self.project = project["id"]
        known = {v["version"] for v in send(f"{MODRINTH}/tag/game_version", {})}
        strange = sorted({g for item in items for g in item["games"]} - known)
        if strange:
            raise RuntimeError(f"Modrinth bu Minecraft sürümlerini tanımıyor: {', '.join(strange)}")
        online = send(f"{MODRINTH}/project/{self.project}/version?include_changelog=false", self.headers)
        return {v["version_number"] for v in online}

    def upload(self, item, text, kind):
        data = {"name": item["title"], "version_number": item["number"], "changelog": text, "dependencies": [],
                "game_versions": item["games"], "version_type": kind, "loaders": item["loaders"], "featured": False,
                "project_id": self.project, "file_parts": ["file"], "primary_file": "file"}
        content, body = form("data", data, item["path"])
        send(f"{MODRINTH}/version", {**self.headers, "Content-Type": content}, body)


class CurseForge(Store):
    def __init__(self):
        super().__init__("curseforge")
        self.headers = {"X-Api-Token": self.token}

    def prepare(self, items):
        types = {t["id"]: t["name"] for t in send(f"{CURSEFORGE}/game/version-types", self.headers)}
        self.ids = {}
        for entry in send(f"{CURSEFORGE}/game/versions", self.headers):
            group = types.get(entry["gameVersionTypeID"], "")
            # Newer groups are called only 26.4, older ones Minecraft 1.21. Other groups repeat names for other games
            if re.fullmatch(r"(Minecraft )?\d+\.\d+", group):
                group = "Minecraft"
            self.ids[group, entry["name"].lower()] = entry["id"]
        for item in items:
            item["tags"] = self.tags(item)
        return set(ledger().get(self.name, []))

    def tags(self, item):
        shader = CENTRAL["kind"] == "shader"
        wanted = [("Minecraft", g) for g in item["games"]]
        wanted += [("Shader Loader" if shader else "Modloader", name) for name in item["loaders"]]
        wanted += [] if shader else [("Environment", "client")]
        missing = [f"{group} {name}" for group, name in wanted if (group, name) not in self.ids]
        if missing:
            raise RuntimeError(f"CurseForge bu etiketleri tanımıyor: {', '.join(missing)}")
        return [self.ids[key] for key in wanted]

    def upload(self, item, text, kind):
        data = {"changelog": text, "changelogType": "markdown", "displayName": item["title"], "gameVersions": item["tags"],
                "releaseType": kind}
        content, body = form("metadata", data, item["path"])
        send(f"{CURSEFORGE}/projects/{self.project}/upload-file", {**self.headers, "Content-Type": content}, body)
        book = ledger()
        book.setdefault(self.name, []).append(item["number"])
        LEDGER.parent.mkdir(exist_ok=True)
        LEDGER.write_text(json.dumps(book, indent=1), encoding="utf-8")


def ledger():
    return json.loads(LEDGER.read_text(encoding="utf-8")) if LEDGER.is_file() else {}


def store(shop, items, text, kind, live):
    print(f"\n{shop.name}: {'proje ' + shop.project if shop.project else 'proje belli değil'}")
    if shop.missing:
        print(f"  Eksik: {', '.join(shop.missing)}")
        if live:
            raise RuntimeError(f"{shop.name} için kimlik bilgisi eksik")
        there = set()
    else:
        there = shop.prepare(items)
    left = [item for item in items if item["number"] not in there]
    for item in items:
        state = "zaten var, atlanır" if item not in left else kind
        print(f"  {item['path'].name} | {item['title']} | {', '.join(item['loaders'])} | {', '.join(item['games'])} | {state}")
    if not live:
        return
    for count, item in enumerate(left, 1):
        try:
            shop.upload(item, text, kind)
        except RuntimeError as e:
            rest = ",".join(i["id"] for i in left[count - 1:])
            raise RuntimeError(f"{e}\n{shop.name} yarıda kaldı ({count - 1}/{len(left)}), kalanlar: {rest}") from None
        print(f"  {count}/{len(left)} yüklendi: {item['path'].name}", flush=True)
        time.sleep(1.5)


def github(items, text, version, kind, live):
    tag = f"v{version}"
    paths = [item["path"] for item in items]
    print(f"\ngithub: {CENTRAL['repository']} {tag}, {len(paths)} dosya ve SHA256SUMS.txt, {kind}")
    if not live:
        return
    sums = DIST / "SHA256SUMS.txt"
    sums.write_text("".join(f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name}\n" for p in paths), encoding="utf-8", newline="\n")
    online = run("gh", "release", "view", tag, "-R", CENTRAL["repository"], "--json", "assets", "-q", ".assets[].name", check=False)
    with tempfile.TemporaryDirectory() as folder:
        page = Path(folder) / "notes.md"
        page.write_text(text, encoding="utf-8")
        if online is None:
            run("gh", "release", "create", tag, "-R", CENTRAL["repository"], *map(str, paths), str(sums), "--title",
                f"{CENTRAL['name']} {version}", "--notes-file", str(page), "--target", run("git", "rev-parse", "HEAD"),
                *["--prerelease"] * (kind != "release"))
        else:
            # The sums go up last, release.yml takes them as the sign that the release is complete
            wanted = [str(p) for p in paths if p.name not in online.splitlines()]
            if wanted:
                run("gh", "release", "upload", tag, "-R", CENTRAL["repository"], *wanted)
            run("gh", "release", "edit", tag, "-R", CENTRAL["repository"], "--notes-file", str(page))
            run("gh", "release", "upload", tag, "-R", CENTRAL["repository"], str(sums), "--clobber")
    print(f"  https://github.com/{CENTRAL['repository']}/releases/tag/{tag}")


def clean():
    """A release holds only what is committed and pushed."""
    if run("git", "status", "--porcelain"):
        sys.exit("Kaydedilmemiş değişiklik var")
    if os.environ.get("GITHUB_ACTIONS") == "true":
        return
    run("git", "fetch", "origin")
    if run("git", "rev-parse", "HEAD") != run("git", "rev-parse", "@{u}"):
        sys.exit("Dal GitHub'daki ile aynı değil, önce gönder")


def main():
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--publish", action="store_true")
    parser.add_argument("--dry-run", action="store_true", help="the default")
    parser.add_argument("--build", action="store_true")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--platform", default=",".join(STORES))
    parser.add_argument("--only", default="")
    parser.add_argument("--tag")
    args = parser.parse_args()
    version = CENTRAL["version"]
    kind, text = channel(version), notes(version)
    if args.tag and args.tag != f"v{version}":
        sys.exit(f"Etiket {args.tag}, version.properties {version} diyor")
    if args.check:
        print(f"{CENTRAL['name']} {version}, {kind}, sürüm notu hazır")
        return
    if args.publish and args.dry_run:
        sys.exit("--publish ile --dry-run birlikte olmaz")
    chosen = args.platform.split(",")
    if not set(chosen) <= set(STORES):
        sys.exit(f"Platformlar: {', '.join(STORES)}")
    only = [name for name in args.only.split(",") if name]
    if only and args.publish and "github" in chosen:
        sys.exit("GitHub sürümü bütün dosyaları ister, --only ile --platform modrinth,curseforge kullan")
    if args.publish:
        clean()
    if args.build:
        build()
    environment()
    items = files(version, only)
    if CENTRAL["kind"] == "shader" and (DIST / "Neptune_Shader.zip").is_file():
        shutil.copy2(DIST / "Neptune_Shader.zip", items[0]["path"])
    lost = [item["path"].name for item in items if not item["path"].is_file()]
    print(f"{CENTRAL['name']} {version} ({kind}), {len(items)} dosya\n\n{text}")
    if lost:
        print(f"\ndist içinde olmayan {len(lost)} dosya: {', '.join(lost[:5])}{' ...' if len(lost) > 5 else ''}")
        if args.publish:
            sys.exit("Önce --build ile derle")
    try:
        for name in STORES:
            if name in chosen and name != "github":
                store(Modrinth() if name == "modrinth" else CurseForge(), items, text, kind, args.publish)
        # Last, because a finished GitHub release means that everything else is done
        if "github" in chosen:
            github(items, text, version, kind, args.publish)
    except RuntimeError as e:
        sys.exit(f"\nDurdu: {e}")
    print("\nYayınlandı" if args.publish else "\nDeneme çalışması, hiçbir şey gönderilmedi. Yayınlamak için: --publish")


if __name__ == "__main__":
    main()
