# leon-compositor

Wayland compositor for LeonOS, built on [Smithay](https://github.com/Smithay/smithay) 0.7.0.

Phase 3 status: **skeleton**. It implements what a session needs to start and
map windows — `wl_compositor`, `wl_shm`, `xdg_wm_base` (toplevels and popups,
move/resize grabs), `wl_seat` (keyboard + pointer), `wl_output`, data device
(clipboard) — and renders with GLES. It runs nested inside an existing display
server through Smithay's winit backend (X11 or Wayland).

Not implemented yet: DRM/KMS backend (bare metal), layer-shell, screenshots
(`wlr-screencopy`), input method, XWayland, multi-output, session locking.

## Run (Linux only)

The Mac is not a build or run system for this crate (`docs/DEVELOPMENT.md`).
Use the Debian arm64 VM, or the CI workflow `.github/workflows/compositor.yml`.

```sh
cd compositor
cargo build --release
# Nested inside your current X11/Wayland session:
./target/release/leon-compositor --command weston-terminal
# -> prints: LEONOS_SOCKET=wayland-0
```

Smoke test (nested, checks that a real client can connect and sees the core
globals):

```sh
xvfb-run -a ./tests/compositor-smoke.sh ./compositor/target/release/leon-compositor
```

## Licence and origin

GPL-3.0-only, same as the repository. Source derived from the Smithay
`smallvil` example; see `NOTICE.md` for the upstream MIT notice.
