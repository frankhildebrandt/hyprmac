#!/bin/bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
mkdir -p .build
prefix="$PWD/.build/vt"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"

fetch() {
    curl -fsSL --retry 2 "$1" -o "$2"
    echo "$3  $2" | shasum -a 256 -c -
}

zig=zig-aarch64-macos-0.17.1
fetch "https://ziglang.org/download/0.17.1/$zig.tar.xz" zig.tar.xz \
    75f1bc7a1e9852f17ec9a0c1895f767c4ec56d46bc8a834920eece1d0359dd8d
tar xf zig.tar.xz

# ghostty-org/ghostty tag vt-1.1.0
revision=58deb5fb92503433c9da25047f9e7932b0ef1a2c
fetch "https://codeload.github.com/ghostty-org/ghostty/tar.gz/$revision" source.tar.gz \
    586c5b87bff4e93322cb84e98f4144cd8c2832ced068234d7e032a53b3499cad
tar xf source.tar.gz
cd "ghostty-$revision"
echo 1.1.0 > LIB_VERSION
export ZIG_GLOBAL_CACHE_DIR="$work/cache"
compiler="$work/$zig/zig"
"$compiler" build -Demit-lib-vt -Doptimize=ReleaseFast -j3 --prefix "$prefix"
