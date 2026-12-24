"""Build the native products and stage only the intended release files."""
import os
import plistlib
import shutil
import subprocess
from pathlib import Path

import updates
from signing import check_code, check_microphone, sign

APPS = {"HyprMac": "config", "HyprBrowser": "browser", "HyprTerm": "terminal", "HyprVoice": "voice"}
CLI = updates.BASE + "HyprMac.cli"
IMAGE = updates.BASE + "HyprMac.dmg"
RELEASE = ".build/xcode/Build/Products/Release"
TERMINAL = Path("Experiments/HyprTerm/NativeWindow")
NATIVE = TERMINAL.parent / "GhosttyMetal/.build/native"
LUA = Path("/opt/homebrew/opt/luajit")


def build(source):
    env = dict(os.environ, HYPRMAC_SIGN_IDENTITY="-")
    for app in ("HyprMac", "HyprBrowser", "HyprVoice"):
        subprocess.run(["bash", "scripts/build.sh", app], env=env, cwd=source, check=True)
    bridge = source / TERMINAL.parent / "GhosttyMetal"
    if subprocess.run(["bash", "stamp.sh", "--check"], cwd=bridge).returncode:
        subprocess.run(["bash", "prepare.sh"], cwd=bridge, check=True)
    subprocess.run(["bash", TERMINAL / "build.sh"], cwd=source, check=True)


def code(folder):
    """Yield helpers before their enclosing apps. Use stable IDs across releases."""
    yield folder / "Extras/hyprmacctl", CLI
    for name in APPS:
        app = folder / (name + ".app")
        identifier = updates.identifier(name)
        yield app / "Contents/Helpers/luajit", identifier + ".luajit"
        if name == "HyprVoice":
            yield app / "Contents/Helpers/hyprvoice-asr", identifier + ".asr"
        yield from updates.code(app)
        yield app, identifier


def stage(source, folder, identity):
    extras = folder / "Extras"
    extras.mkdir(parents=True)
    (folder / "Applications").symlink_to("/Applications")
    shutil.copy(source / ".build/release/hyprmacctl", extras)
    shutil.copyfile(source / "scripts/dmg/Readme.txt", extras / "Readme.txt")
    for name, config in APPS.items():
        shutil.copyfile(source / "Examples" / (config + ".lua"), extras / (config + ".lua"))
        product = (source / TERMINAL if name == "HyprTerm" else source) / RELEASE
        app = folder / (name + ".app")
        subprocess.run(["ditto", "--norsrc", "--noextattr", "--noqtn", product / app.name, app],
                       check=True)
        helper = app / "Contents/Helpers/luajit"
        helper.parent.mkdir(exist_ok=True)
        shutil.copy(LUA / "bin/luajit", helper)
        resources = app / "Contents/Resources"
        shutil.copyfile(LUA / "COPYRIGHT", resources / "LuaJIT.txt")
        shutil.copyfile(source / ".build/sparkle/sdk/LICENSE", resources / "Sparkle.txt")
        if identity != "-":
            updates.configure(app)
        if name == "HyprTerm":
            # Only smoke.sh in the source tree needs the synthetic child.
            (app / "Contents/MacOS/HyprTermFixture").unlink()
            shutil.copyfile(source / NATIVE / "ThirdParty.txt", resources / "ThirdParty.txt")
    for path, identifier in code(folder):
        microphone = path.name == "HyprVoice.app"
        entitlements = source / "Voice/HyprVoice.entitlements" if microphone else None
        sign(path, identity, identifier, entitlements)
    info = plistlib.loads((folder / "HyprMac.app/Contents/Info.plist").read_bytes())
    return info["CFBundleShortVersionString"]


def verify(folder, team, gatekeeper=False):
    if os.readlink(folder / "Applications") != "/Applications":
        raise SystemExit("Incorrect Applications link")
    for path, identifier in code(folder):
        check_code(path, identifier, team)
        if path.parent == folder and gatekeeper:
            subprocess.run(["spctl", "--assess", "--type", "execute", "-vv", path], check=True)
    for name, config in APPS.items():
        app = folder / (name + ".app")
        updates.validate(app, team != "-")
        resources = app / "Contents/Resources"
        required = [folder / "Extras" / (config + ".lua"), resources / "LuaJIT.txt",
                    resources / "Sparkle.txt", resources / "HyprTools.json"]
        if name == "HyprTerm":
            required.append(resources / "ThirdParty.txt")
        if name == "HyprVoice":
            required.append(resources / "VoiceLicenses/onnxruntime-notices.txt")
            check_microphone(app)
        for file in required:
            if not file.stat().st_size:
                raise SystemExit(f"Empty resource: {file}")
