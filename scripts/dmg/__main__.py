"""Build the four standalone HyprMac apps into one arm64 disk image."""
import argparse
import hashlib
import os
import re
import subprocess
import tempfile
from pathlib import Path

import appcast
import image
import payload
from notary import notarize


def identity():
    name = os.environ.get("HYPRMAC_SIGN_IDENTITY")
    config = Path.home() / ".config/hyprmac/signing-identity"
    if name is None and config.is_file():
        name = config.read_text().strip()
    match = re.fullmatch(r"Developer ID Application: .+ \(([A-Z0-9]{10})\)", name or "")
    if not match:
        raise SystemExit("Set HYPRMAC_SIGN_IDENTITY to a Developer ID Application identity.")
    return name, match[1]


def export(root, directory):
    if subprocess.check_output(["git", "status", "--porcelain"], cwd=root):
        raise SystemExit("Distribution requires a clean Git checkout.")
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip()
    print(f"Building {revision}", flush=True)
    source = directory / "source"
    source.mkdir()
    archive = directory / "source.tar"
    subprocess.run(["git", "archive", "-o", archive, revision], check=True, cwd=root)
    subprocess.run(["tar", "-xf", archive, "-C", source], check=True)
    return source


parser = argparse.ArgumentParser(description=__doc__)
mode = parser.add_mutually_exclusive_group(required=True)
mode.add_argument("--local", action="store_true", help="Build an ad hoc image for local use.")
mode.add_argument("--release", metavar="PROFILE", help="Sign and notarize with a Keychain profile.")
mode.add_argument("--verify", type=Path, metavar="DMG", help="Check a distribution image.")
args = parser.parse_args()
if args.verify:
    image.verify(args.verify.resolve())
    raise SystemExit(0)
if args.release is not None and not args.release.strip():
    parser.error("Provide a non-empty notarytool Keychain profile.")
signer, team = identity() if args.release is not None else ("-", "-")

root = Path(__file__).resolve().parents[2]
products = root / ".build"
products.mkdir(exist_ok=True)
with tempfile.TemporaryDirectory(dir=products) as work:
    source = root if args.local else export(root, Path(work))
    folder = Path(work) / "volume"
    payload.build(source)
    if args.release:
        tools = source / ".build/sparkle/sdk/bin"
        appcast.require_key(tools)
    version = payload.stage(source, folder, signer)
    dmg = image.create(folder, version, signer)
    image.verify(dmg, team, gatekeeper=False)
    if args.release:
        pending = Path(tempfile.mkdtemp(prefix="notary-", dir=products))
        dmg = dmg.replace(pending / dmg.name)
        print(f"Pending notarization: {dmg}", flush=True)
        notarize(dmg, args.release)
        image.verify(dmg, team)
        apps = (folder / (name + ".app") for name in payload.APPS)
        feeds = appcast.create(tools, apps, dmg, version)
    checksum = Path(work) / (dmg.name + ".sha256")
    checksum.write_text(f"{hashlib.sha256(dmg.read_bytes()).hexdigest()}  {dmg.name}\n")
    print(dmg.replace(products / dmg.name))
    print(checksum.replace(products / checksum.name))
    if args.release:
        for feed in feeds:
            print(feed.replace(products / feed.name))
        pending.rmdir()
