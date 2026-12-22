"""Create and inspect a disk image without Finder or launching its apps."""
import subprocess
import tempfile
from pathlib import Path

import payload
from signing import check_signature, sign


def create(folder, version, identity):
    suffix = "-local" if identity == "-" else ""
    image = folder.parent / f"HyprMac-{version}-arm64{suffix}.dmg"
    subprocess.run(["hdiutil", "create", "-volname", f"HyprMac {version}", "-fs", "HFS+",
                    "-format", "UDZO", "-srcfolder", folder, image], check=True)
    sign(image, identity, payload.IMAGE)
    return image


def verify(image, team=None, gatekeeper=True):
    team = check_signature(image, payload.IMAGE, team)
    subprocess.run(["hdiutil", "verify", "-quiet", image], check=True)
    if gatekeeper:
        subprocess.run(["xcrun", "stapler", "validate", image], check=True)
        subprocess.run(["spctl", "--assess", "--type", "open", "--context",
                        "context:primary-signature", "-vv", image], check=True)

    mount = Path(tempfile.mkdtemp(prefix="hyprmac-mount-"))
    try:
        subprocess.run(["hdiutil", "attach", image, "-quiet", "-readonly", "-nobrowse",
                        "-noautoopen", "-mountpoint", mount], check=True)
        try:
            payload.verify(mount, team, gatekeeper)
        finally:
            subprocess.run(["hdiutil", "detach", "-quiet", mount], check=True)
    finally:
        if mount.exists() and not mount.is_mount():
            mount.rmdir()
    print(f"Verified {image.name}", flush=True)
