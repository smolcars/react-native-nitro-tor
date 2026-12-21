#!/usr/bin/env bash
set -euo pipefail

# Apps link this archive straight into their binary, so global symbols from
# Tor, OpenSSL and libevent (e.g. memwipe) can clash with another native
# library (#22). Prefix every symbol the archive defines, except the cxx bridge
# and the bridge glue in ffi.rs.o, which the pod also compiles.
objcopy="$(rustc --print sysroot)/lib/rustlib/$(rustc -vV | sed -n 's/^host: //p')/bin/rust-objcopy"

for archive in "$@"; do
  work="$(mktemp -d)"
  archs="$(xcrun lipo -archs "$archive")"
  slices=()
  for arch in $archs; do
    thin="$work/$arch.a"
    if [ "$archs" = "$arch" ]; then
      cp "$archive" "$thin"
    else
      xcrun lipo "$archive" -thin "$arch" -output "$thin"
    fi
    xcrun nm -gUA "$thin" 2>/dev/null | awk '
      $1 ~ /-ffi\.rs\.o:$/ { keep[$NF] = 1; ffi = 1 }
      { defined[$NF] = 1 }
      END {
        if (!ffi) { print "ffi.rs.o not found" > "/dev/stderr"; exit 1 }
        # A renamed copy of rust_eh_personality would count as an extra
        # personality routine; compact unwind fits only three per binary.
        for (name in defined)
          if (!(name in keep) && name !~ /cxxbridge1|^_nitrotor/ && name != "_rust_eh_personality")
            print name, "_nitrotor" name
      }
    ' > "$work/$arch.map"
    "$objcopy" --redefine-syms="$work/$arch.map" "$thin"
    slices+=("$thin")
  done
  if [ "${#slices[@]}" -eq 1 ]; then
    cp "${slices[0]}" "$archive"
  else
    xcrun lipo -create "${slices[@]}" -output "$archive"
  fi
  rm -rf "$work"
done
