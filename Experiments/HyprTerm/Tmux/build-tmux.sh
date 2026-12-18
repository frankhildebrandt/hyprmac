#!/bin/sh
set -eu
cd "$(mktemp -d /private/tmp/hypr-tmux-build.XXXXXXXX)"
printf 'Build directory: %s\n' "$PWD"
curl -qfsSLO https://github.com/tmux/tmux/releases/download/3.8a/tmux-3.8a.tar.gz
curl -qfsSLO https://github.com/libevent/libevent/releases/download/release-2.1.13-stable/libevent-2.1.13-stable.tar.gz
shasum -a 256 -c - <<'HASHES'
fabf29af2d69e2760f3d07aed912f281907290a25ec4459e31e4b8cff154d0c9  tmux-3.8a.tar.gz
f7e9383b8c0baa81b687e5b5eecc01beefaf1b19b64151d95ed61647fe7a315c  libevent-2.1.13-stable.tar.gz
HASHES
base=$PWD
tar xzf libevent-2.1.13-stable.tar.gz
tar xzf tmux-3.8a.tar.gz
cd libevent-2.1.13-stable
ac_cv_func_pipe2=no ./configure --prefix="$base/local" --disable-openssl --disable-shared --disable-samples --disable-libevent-regress
make -j4
make install
cd ../tmux-3.8a
PKG_CONFIG_PATH="$base/local/lib/pkgconfig" \
    CPPFLAGS="-I$base/local/include" LDFLAGS="-L$base/local/lib" \
    ./configure --disable-utf8proc --disable-jemalloc --prefix="$base/local"
make -j4
./tmux -V
otool -L ./tmux
printf 'export TMUX_BIN=%s/tmux\n' "$PWD"
