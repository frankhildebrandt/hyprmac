"""Sign inside out, then verify every item independently of the outer seal."""
import plistlib
import re
import subprocess

DEVELOPER_ID = "anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"


def sign(path, identity, identifier, entitlements=None):
    args = ["codesign", "--force", "--sign", identity, "--identifier", identifier]
    if path.suffix != ".dmg":
        args += ["--options", "runtime"]
    if entitlements:
        args += ["--entitlements", entitlements]
    args.append("--timestamp" if identity != "-" else "--timestamp=none")
    subprocess.run([*args, path], check=True)


def check_signature(path, identifier, team=None):
    command = ["/usr/bin/codesign", "--verify", "--strict", "--deep"]
    requirement = f'identifier "{identifier}"'
    if team != "-":
        requirement += " and " + DEVELOPER_ID
        if team:
            requirement += f' and certificate leaf[subject.OU] = "{team}"'
    if subprocess.run([*command, "-R=" + requirement, path]).returncode:
        raise SystemExit(f"Missing Developer ID signature or wrong identity on {path.name}.")
    info = subprocess.check_output(["codesign", "-dvvv", path], text=True, stderr=subprocess.STDOUT)
    if path.suffix != ".dmg" and not re.search(r"^CodeDirectory .*\bruntime\b", info, re.M):
        raise SystemExit(f"Missing hardened runtime on {path.name}.")
    if team == "-":
        return team
    match = re.search(r"^TeamIdentifier=([A-Z0-9]{10})$", info, re.M)
    if not match or "\nTimestamp=" not in info:
        raise SystemExit(f"Missing team or secure timestamp on {path.name}.")
    return match[1]


def check_microphone(path):
    command = ["codesign", "-d", "--entitlements", "-", "--xml", path]
    data = subprocess.check_output(command, stderr=subprocess.DEVNULL)
    if not data or plistlib.loads(data).get("com.apple.security.device.audio-input") is not True:
        raise SystemExit(f"Missing microphone entitlement on {path.name}.")


def check_code(path, identifier, team):
    check_signature(path, identifier, team)
    if path.suffix in (".app", ".xpc"):
        binary = path / "Contents/MacOS" / path.stem
    elif path.suffix == ".framework":
        binary = path / "Versions/B/Sparkle"
    else:
        binary = path
    if not binary.is_file() or binary.is_symlink():
        raise SystemExit(f"Missing binary: {binary}")
    subprocess.run(["lipo", binary, "-verify_arch", "arm64"], check=True)
    lines = subprocess.check_output(["otool", "-arch", "arm64", "-L", binary], text=True)
    libraries = {line.strip().split(" (", 1)[0] for line in lines.splitlines()[1:]}
    sparkle = "@rpath/Sparkle.framework/Versions/B/Sparkle"
    if path.suffix == ".framework" or (path.suffix == ".app" and path.stem != "Updater"):
        if sparkle not in libraries:
            raise SystemExit(f"Missing Sparkle linkage in {binary.name}.")
        libraries.remove(sparkle)
    for library in libraries:
        if not library.startswith(("/usr/lib/", "/System/Library/")):
            raise SystemExit(f"Unexpected dependency in {binary.name}: {library}")
