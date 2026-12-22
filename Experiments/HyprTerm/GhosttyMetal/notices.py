"""Collect notices from the exact sources used for this Ghostty build."""
import re
import sys
from pathlib import Path


def dependency(source, package, notice):
    manifest = source / "build.zig.zon"
    if (source / "pkg" / package).is_dir():
        manifest = source / "pkg" / package / "build.zig.zon"
    for url, digest in re.findall(r'\.url = "([^"]+)",\s*\.hash = "([^"]+)"', manifest.read_text()):
        path = source / "zig-pkg" / digest
        matches = digest.startswith(package + "-") or url.split("/")[-1].startswith(package + "-")
        if (path / notice).is_file() and (manifest.parent != source or matches):
            return path, url
    raise SystemExit(f"Missing package for third-party notices: {package}")


def collect(zig, source, output):
    entries = [
        ("Zig", zig / "LICENSE"),
        ("Ghostty", source / "LICENSE"),
        ("simdutf", source / "pkg/simdutf/vendor/LICENSE-MIT"),
        ("Fonts", source / "src/font/res/OFL.txt"),
        ("Nerd Fonts", source / "vendor/nerd-fonts/LICENSE"),
    ]
    for package, files in {
        "aro": ["LICENSE", "LICENSE-UNICODE"],
        "highway": ["LICENSE-BSD3"],
        "translate-c": ["LICENSE"],
        "uucode": ["LICENSE.md"],
        "wuffs": ["LICENSE-MIT"],
        "dcimgui": ["LICENSE.txt"],
        "freetype": ["docs/FTL.TXT"],
        "glslang": ["LICENSE.txt"],
        "libintl": ["gettext-runtime/intl/AUTHORS", "gettext-runtime/intl/COPYING.LIB"],
        "libpng": ["LICENSE"],
        "oniguruma": ["COPYING"],
        "spirv-cross": ["LICENSE"],
        "zlib": ["LICENSE"],
        "JetBrainsMono": ["OFL.txt"],
        "NerdFontsSymbolsOnly": ["LICENSE"],
        "z2d": ["LICENSE", "COPYING"],
        "libxev": ["LICENSE"],
        "vaxis": ["LICENSE"],
        "zf": ["LICENSE"],
        "zig_objc": ["LICENSE"],
        "zigimg": ["LICENSE"],
    }.items():
        directory, url = dependency(source, package, files[0])
        entries.extend((f"{package}\n{url}", directory / name) for name in files)

    with output.open("wb") as stream:
        for name, file in entries:
            stream.write(f"=== {name} ===\n\n".encode())
            stream.write(file.read_bytes())
            stream.write(b"\n\n")


collect(*map(Path, sys.argv[1:]))
