#!/usr/bin/env bash
set -euo pipefail

# Requires the Autotools toolchain and libevent/OpenSSL/zlib development files.
project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build_directory="$(mktemp -d -t nitrotor-consensus-tests.XXXXXX)"
trap 'rm -rf "$build_directory"' EXIT

cp -R "$project_root/crates/libtor-sys/vendor/tor" "$build_directory/tor"
cd "$build_directory/tor"
for patch in "$project_root"/crates/libtor-sys/patches/tor-*.patch; do
  git apply "$patch"
done
# Tor's full unit-test binary needs the relay helper omitted from our library.
git apply -R "$project_root/crates/libtor-sys/patches/tor-0008-exclude-unused-file.patch"
sh autogen.sh
./configure --enable-unittests --disable-asciidoc --disable-manpage \
  --disable-html-manual --disable-module-pow --disable-seccomp \
  --disable-libscrypt --disable-lzma --disable-zstd --disable-systemd \
  --disable-tool-name-check
# Building the test target directly does not generate this header first.
make micro-revision.i
make -j4 src/test/test
./src/test/test dir/missing_protocol_shutdown
