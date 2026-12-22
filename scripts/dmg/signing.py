"""Sign inside out, then verify every item independently of the outer seal."""
import re
import subprocess

DEVELOPER_ID = "anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"


def sign(path, identity, identifier):
    args = ["codesign", "--force", "--sign", identity, "--identifier", identifier]
    if path.suffix != ".dmg":
        args += ["--options", "runtime"]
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


def check_code(path, identifier, team):
    check_signature(path, identifier, team)
    binary = path / "Contents/MacOS" / path.stem if path.suffix == ".app" else path
    if not binary.is_file() or binary.is_symlink():
        raise SystemExit(f"Missing binary: {binary}")
    subprocess.run(["lipo", binary, "-verify_arch", "arm64"], check=True)
    libraries = subprocess.check_output(["otool", "-L", binary], text=True).splitlines()[1:]
    for library in libraries:
        if not library.strip().startswith(("/usr/lib/", "/System/Library/")):
            raise SystemExit(f"Unexpected dependency in {binary.name}: {library.strip()}")
