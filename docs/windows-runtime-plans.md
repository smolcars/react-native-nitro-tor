# Windows Tor Runtime Plans

This note captures the two realistic embedded runtime paths for React Native
Windows. The common requirement is that the RNW-facing module stays MSVC-built:
`ReactPackageProvider`, the Craby-generated C++ TurboModule, and the
`reactnativenitrotor` Rust/Craby artifact must remain compatible with the
Visual Studio/MSBuild toolchain used by React Native Windows.

## Plan A: MSVC Craby Module + MinGW `tor_ffi.dll`

Use this as the near-term in-process path if we want Windows support before
`tor-rust-sdk` has a true MSVC native Tor build.

Architecture:

- Build the RNW package provider and Craby C++ TurboModule with MSVC.
- Build the NitroTor Rust/Craby layer for `x86_64-pc-windows-msvc`.
- On Windows only, route NitroTor's Rust implementation through a small C ABI
  adapter instead of linking directly to `tor-rust-sdk/tor`.
- Build `tor-rust-sdk/tor-ffi` as `tor_ffi.dll` with
  `x86_64-pc-windows-gnu`.
- Load or link the DLL from the MSVC side using only C ABI symbols.

Boundary rules:

- Only pass fixed-width primitives, pointers, and C-compatible structs.
- Do not pass Rust-owned, C++-owned, or STL-owned objects across the boundary.
- Do not let MSVC-side code free MinGW/Rust-GNU allocations.
- Every string or response allocated by `tor_ffi.dll` must be released through
  `tor_ffi.dll` exported free functions.
- Prefer `LoadLibrary` / `GetProcAddress` or an MSVC import library generated
  from the DLL exports. Do not statically link GNU artifacts into the MSVC DLL.

Pros:

- Avoids spawning `tor.exe`.
- Keeps Tor embedded in-process from the app's perspective.
- Reuses the existing `tor-rust-sdk/tor-ffi` surface.
- Avoids the full native MSVC Tor/libevent/OpenSSL build port up front.
- Should have negligible performance overhead because calls are coarse-grained.

Costs and risks:

- Windows packaging must ship `tor_ffi.dll` and any required runtime DLLs.
- Missing DLLs become runtime failures rather than link-time failures.
- The C ABI needs tightening around bools, integer widths, and struct layout.
- Debugging crosses MSVC RNW, MSVC Rust/Craby, and GNU Rust/Tor layers.
- CI must build both `x86_64-pc-windows-msvc` and `x86_64-pc-windows-gnu`.

Expected effort:

- 1-2 days for a local integration if the GNU DLL already builds.
- 2-4 additional days for packaging, CI, dependency copying, and failure-mode
  cleanup.

## Plan B: True MSVC Support In `tor-rust-sdk`

Use this as the long-term clean path. This makes NitroTor's Windows runtime a
normal MSVC-native dependency and removes the mixed-toolchain DLL boundary.

Architecture:

- Add a dedicated `windows-msvc` build path to `tor-rust-sdk/vendor/libtor-sys`.
- Build libevent, zlib, OpenSSL, and Tor with MSVC-compatible artifacts.
- Emit Cargo metadata for MSVC `.lib` search paths and native link libraries.
- Keep NitroTor linked through the existing Craby Rust staticlib path.
- Keep the RNW package provider registering the existing Craby-generated
  `CxxReactNativeNitroTorModule`.

What is blocked today:

- `libtor-sys` currently uses an autotools build path for vendored Tor.
- The build script explicitly rejects `windows-msvc`.
- The Windows path in `tor-rust-sdk` currently targets
  `x86_64-pc-windows-gnu`.
- Libevent has native Windows build options, but the current build script does
  not use them.
- Tor's checked-in Windows makefiles are not enough by themselves for the
  current vendored library build shape.

Pros:

- Cleanest final ABI story.
- No MinGW runtime DLL packaging.
- Normal MSVC linker behavior for RNW.
- Simpler crash/debug tooling once implemented.
- One Rust target for the NitroTor Windows artifact.

Costs and risks:

- This is a real native build-system port, not a target allowlist change.
- We need a repeatable way to build or source MSVC-compatible OpenSSL and zlib.
- Tor/libevent build flags must match the minimized embedded configuration used
  by the current mobile builds.
- CI setup will be heavier because it must provision Visual Studio native tools
  and native dependency artifacts.

Expected effort:

- Several days for a proof-of-build if using prebuilt/vcpkg dependencies.
- Longer if we insist on fully vendored source builds for every dependency.
- Additional time to validate runtime behavior, shutdown semantics, hidden
  services, and HTTP-over-Tor on RNW.

## Recommendation

Use Plan A if we need an embedded Windows runtime soon and can tolerate a
temporary mixed-toolchain boundary. Use Plan B as the final architecture.

Do not make `tor.exe` the primary plan unless we explicitly decide that a child
process runtime is acceptable. It is useful as a fallback or diagnostic path,
but it changes packaging, lifecycle, and failure semantics compared with an
embedded runtime.
