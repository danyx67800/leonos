# LeonOS

LeonOS is a Debian 13 (Trixie) based operating system with a calm, macOS-like desktop
environment, built for ordinary PC hardware. Priorities, in order: design, security and
privacy, installation and updates.

**No telemetry by default.** No analytics, no remote crash reporting, no "phone-home"
network calls unless you explicitly opt in.

> Status: **Phase 7 — signed OTA updater (verified 2026-12-09, updater run
> `48412110786`, lint run `48412110808`).** Phases 1–6 are closed: minimal
> bootable Trixie ISO, design system, Smithay compositor + QML shell,
> interactive bar, Dock and privacy panel, privacy service + Settings, installer
> backend + UI prototype. Phase 7 adds `services/leon-updater`: a signed
> per-architecture manifest (minisign/ed25519, verified before it is read),
> payload download with resume and SHA-256 check, btrfs pre-update snapshot,
> explicit rollback, local boot counting, and a release workflow that builds
> and signs payloads from `v*` tags — tested with a local HTTP server on amd64
> and arm64. The Settings Updates page is not wired to the client yet, the
> beta channel is not published, GRUB boot counting is not hooked up, and a
> release tag has not been cut (no production signing key yet). The live ISO
> with the installer UI, real disk detection, Secure Boot and TPM are not done
> yet. Bare-metal DRM, an interactive session and real hardware remain unverified.
> Next: Phase 8 (polish and QA).

## Principles

- **Calm:** few surfaces, few decisions, no visual noise.
- **Readable privacy:** you always see which apps use your camera, microphone,
  location, or files — and you can revoke access in one click.
- **No surprises:** updates never reboot the machine without your choice.

## Decisions (Phase 1, confirmed by the owner)

| Topic | Choice |
|---|---|
| Licence | GPL-3.0 (`LICENSE`) |
| Update model | btrfs snapshot before each update + boot-counted rollback; GitHub Releases as channel |
| Default browser | Firefox ESR (Debian), hardened profile documented in `docs/` |
| Shell toolkit | Qt 6 + QML (Smithay compositor) |

## Documentation

| Document | Contents |
|---|---|
| [`docs/DESIGN.md`](docs/DESIGN.md) | Concept, palette tokens, type, spacing, icons, motion, components |
| [`docs/SECURITY.md`](docs/SECURITY.md) | Threat model and verifiable security checklist |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Stack choices, update model, dependency register |
| [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) | macOS dev setup, UTM VM, CI rules, GitHub settings |
| [`docs/design-review.md`](docs/design-review.md) | Screenshot review log (starts Phase 2) |
| [`SECURITY.md`](SECURITY.md) | How to report vulnerabilities privately |

## Development

The Mac is the editor/orchestrator, never the build system. ISO builds run on Linux
(CI or a Debian arm64 VM under UTM). See `docs/DEVELOPMENT.md`.

```sh
# Local lint (macOS)
actionlint
shellcheck scripts/*.sh tests/*.sh
gitleaks detect --no-git
git config core.hooksPath .githooks   # optional: enable the pre-commit secret scan

# Build the minimal Phase 1 ISO (Linux/CI only)
./scripts/build-iso.sh amd64          # or: arm64

# Boot-test the ISO in QEMU (Linux/CI only, needs /dev/kvm for speed)
./tests/boot-test.sh artifacts/leonos-0.1.0-phase1-amd64.iso amd64
```

CI: `gh workflow run build.yml`, then `gh run watch` and `gh run download` to inspect
ISO checksums and boot logs.

## Repository layout

```
docs/        design, security, architecture, development docs
compositor/  Wayland compositor (Phase 3)
shell/       top bar, Dock, Search, Control Centre, Settings (Phase 3–4)
services/    leon-updater, leon-privacy, leon-setup (Phase 4–7)
installer/   live installer + partitioning backend (Phase 6)
image/       live-build config, hooks, security profiles
design/      tokens, icons, wallpapers, fonts (with licences)
tests/       QEMU/KVM boot tests, QMP screenshot scripts
scripts/     build utilities (Linux only)
.github/     workflows: ci (lint), build (ISO + boot test), release (sign + publish)
```

## Licence

GPL-3.0. See [`LICENSE`](LICENSE). No Apple assets, fonts, icons, logos, or names are used.
