# LeonOS — Design review log

One entry per UI phase (starting Phase 2). Each entry records screenshots from CI
(`gh run download`), theme (light/dark/high-contrast), and the criteria below.
A failing criterion means: fix, rebuild, re-shoot. Never judge the code description
instead of the image.

## Criteria

- Visual hierarchy: one clear focal point per surface.
- Alignment: elements sit on the 4px spacing scale.
- Density: calm, not cramped; no decorative clutter.
- Radius coherence: only `--radius-0/1/2` from `docs/DESIGN.md`.
- Contrast: WCAG AA measured, not guessed (text ≥ 4.5:1, large text ≥ 3:1).
- States: hover / focus / disabled all distinct and visible.
- Text at 150%: layout stays correct, nothing clipped.

## Entries

### Phase 1 — foundations (no UI yet)

- Screenshots: none (no shell components exist).
- Status: criteria not yet applicable. First review: Phase 2 design system.

### Phase 2 — design system (2026-12-09)

Artifacts: `design/tokens/` (CSS + JSON, 3 themes), `design/fonts/`
(IBM Plex Sans variable + IBM Plex Mono static, OFL 1.1 with licence files),
`design/icons/leon-icons.svg` (32 hand-drawn glyphs, GPL-3.0, registered in
`design/icons/README.md`), `design/wallpapers/` (3 procedural SVGs from
`generate-wallpapers.py`), static prototype `design/prototype/index.html`.
CI gate: `scripts/check-contrast.py` (WCAG AA, 57/57 pairs PASS) +
`scripts/render-prototype.py` screenshots (`.github/workflows/design.yml`).

Screenshot rounds (CI artifacts, judged as images):

| Round | Run | Result |
|---|---|---|
| 1 | 48317258086 | Light/dark/high-contrast render. FAIL: gear icon read as a sun (same silhouette as `brightness`); 150% variant did not scale (root font-size only, token px sizes unchanged, so text looked identical); bluetooth glyph had crossing diagonals. |
| 2 | 48317982793 | Gear redrawn as toothed outline, bluetooth cleaned, 150% scales `--text-*`/`--space-*` tokens. FAIL: 150% page taller than the 3200px window — Dock and specimen clipped. |
| 3 | 48318376132 | Per-variant window heights (5600px at 150%). PASS all criteria below. |

Criteria verdict (round 3, light + dark + high-contrast + 150%):

- Visual hierarchy: PASS — one focal heading per sheet; privacy panel reads
  as the identity component (icon, name, reason, time, revoke switch).
- Alignment: PASS — all spacing on the 4px scale; rows align.
- Density: PASS — calm; no decorative clutter; glass only on Barra
  superiore and Centro di controllo.
- Radius coherence: PASS — only 0/6/12px.
- Contrast: PASS — script-measured AA (see `design/tokens/` report);
  accent `#0B6E4F` 5.64:1 on light bg, `#3ECF8E` 8.90:1 on dark bg.
  Disabled text darkened in Phase 2 to keep a 3:1 legibility floor
  (WCAG-exempt, recorded in `docs/DESIGN.md` section 3).
- States: PASS — hover/active/disabled switches, buttons, chips distinct in
  all themes; focus ring token present (keyboard focus not exercised in
  headless screenshots — static markup only).
- Text at 150%: PASS — layout reflows, nothing clipped (round 3 crop).

Known limits, honestly:

- The prototype is static HTML/CSS. Real compositor blur, animations and
  Dock magnification are **not verified** — they need the Phase 3 shell on
  UTM/hardware, never CI software rendering.
- Fonts: IBM Plex Sans chosen (variable font from google/fonts, OFL 1.1);
  Source Sans 3 alternative not prototyped. Decision closed for Phase 2;
  reopen only with a new screenshot round.
- Wallpapers verified only as flat backgrounds; glass contrast over the
  lightest wallpaper area is covered by the top-bar-on-wallpaper render
  in round 3 (text stays AA on the pale field).

Status: Phase 2 criteria PASS. Next review: Phase 3 (shell prototype).

### Phase 3 — compositor + shell skeleton (2026-12-09)

Two deliverables, two kinds of evidence:

- **Compositor** (`compositor/`): no UI of its own; evidence is the protocol
  smoke test, not a picture. Run `48329018569`: builds on amd64 and arm64,
  starts nested under Xvfb with software GL, prints its Wayland socket, and a
  real client (`wayland-info`) sees 8 globals including `wl_compositor`,
  `wl_shm`, `xdg_wm_base`, `wl_output`, `wl_seat`,
  `wl_data_device_manager` — PASS on both architectures.
- **Shell skeleton** (`shell/`): the real Qt 6 / QML app, no window manager or
  live data yet. Run `48330298371` renders three screenshots headless
  (offscreen + Qt Quick software) on amd64 and arm64:
  `shell-light.png`, `shell-dark.png`, `shell-high-contrast.png`.

Review of the shell skeleton screenshots (light, dark, high-contrast):

- Visual hierarchy: PASS (after fix) — round 1 (run `48328245843`) had a fixed
  360px panel with dead space under the subtitle; the panel now sizes to its
  content, so title, subtitle and the three rows read as one block.
- Alignment: PASS — 24px padding, 56px rows, 4px scale only.
- Density: PASS — one panel, one dock; empty desktop is correct at this stage.
- Radius coherence: PASS — 12px panel and dock, 6px dock tiles, 2px active dot
  (the dot is a 4px circle, the only non-token radius; recorded here).
- Contrast: PASS — colours come from `Theme.qml`, checked against
  `design/tokens/leonos.tokens.json` by `scripts/check-shell-tokens.py`
  (13 colours × 3 themes), which in turn passed the WCAG AA gate in Phase 2.
  The screenshots show the expected light/dark/high-contrast palettes.
- States: not applicable yet — the skeleton has no interactive controls; the
  bar, panel and dock are static. Component states arrive with Phase 4.
- Text at 150%: not tested in the shell yet (the QML app has no scale factor);
  Phase 2 covers the token behaviour. This is a known gap, not a pass.

Limits, honestly stated:

- The compositor has no DRM/KMS backend, no layer-shell, no screenshot
  protocol. Real sessions on hardware remain unverified.
- The interactive Wayland session (compositor + shell on the same socket) is
  not tested: the local UTM VM does not exist yet (docs/DEVELOPMENT.md s.2).
  CI runs the two parts separately.
- Fonts in the screenshots come from `design/fonts`; if IBM Plex is missing the
  app falls back to the system sans, so a screenshot alone does not prove the
  font loaded (CI logs `fonts registered: N`).

Status: Phase 3 skeleton criteria PASS with the gaps above. Component-level
review (top bar, dock, privacy panel as interactive surfaces) is Phase 4.

### Phase 4 — interactive shell components (2026-12-09)

The shell is interactive now. Top bar: app name + app menu with a real
disabled item, privacy indicator, network, clock. Dock: click or
Space/Enter switches the active app and the dot follows. Privacy panel:
four apps with access kind, time, and a revoke/restore switch. Hover,
keyboard focus and disabled states live in `BarButton.qml`,
`LeonSwitch.qml`, `TopBar.qml`, `Dock.qml` and `PrivacyPanel.qml`;
`Theme.qml` gained a UI scale factor (100–200%).

CI run `48340058956` (amd64 + arm64): build green, five screenshots per
architecture — `shell-light.png`, `shell-dark.png`,
`shell-high-contrast.png`, `shell-states.png` (menu open, forced hover on
one menu row, the privacy chip and a dock tile, focus ring on the Camera
switch, Maps revoked, Close window disabled) and `shell-scale-150.png`.

Round 1 (`48339368001`) failed this review: the offscreen platform reported
a cursor inside the "Files" button, so the default shot showed a hover fill
with no pointer. Fixed by turning pointer hover off in headless mode
(`Startup.headless`); review shots use explicit preview states. Round 2 is
the run above.

Criteria verdict (light, dark, high-contrast, states, 150%):

- Visual hierarchy: PASS — the privacy panel is the single focal point;
  the app menu in the states shot stays secondary (top-left, 192px wide).
- Alignment: PASS — 24px panel padding, 56px rows, 8px bar margin; the
  logical layout stays on the 4px scale and at 150% all tokens scale
  together, so no element leaves the grid.
- Density: PASS — one bar, one panel, one dock; no decorative element was
  added, and the empty desktop stays calm.
- Radius coherence: PASS — only 0/6/12px; the switch track and the 4px
  active dot are functional shapes (radius = half height), the same
  exception recorded in Phase 3.
- Contrast: PASS — every colour comes from `Theme.qml`, still checked
  against the token file (13 × 3 themes) and measured by the Phase 2 gate.
  The focus ring is accent on surface1: 6.25:1 on light, 7.96:1 on dark.
- States: PASS — hover (dock tile, menu row, privacy chip), focus (Camera
  switch ring), disabled (Close window, `#86837C` on white) and revoked
  (Maps row in warning colour, switch off) are distinct in the states shot.
- Text at 150%: PASS — bar, panel and dock reflow inside 1440×900 with no
  clipping. The shell implements 150% as a UI scale (type + spacing +
  radii together), not as a text-only multiplier; a text-only setting, if
  needed, belongs to Settings.

Known limits, honestly stated:

- Tab traversal and Space/Enter activation are implemented but not
  exercised in CI: the screenshots use forced preview states. Real keyboard
  input still needs the UTM session, which does not exist yet.
- Dock tiles show initials: the Leon Icons set is not wired into QML yet.
- Privacy data is local sample data; there is no xdg-desktop-portal or
  `leon-privacy` feed (Phase 5).
- Menu actions only close the menu: there is no window manager yet.
- Motion is 150ms state feedback; fluidity is not judged in CI (software
  rendering).

Status: Phase 4 criteria PASS with the gaps above. Next: Phase 5 (live
privacy feed + Settings) or the UTM VM for a real interactive session —
owner's choice.

### Phase 5 — live privacy feed + Settings (2026-12-09)

Two deliverables:

- **`services/leon-privacy`**: per-user session-bus service
  (`org.leonos.Privacy`) with a JSON access log (file 0600, directory 0700),
  7-day retention, 1000-entry cap, and revoke/restore that survives
  `ClearHistory`. No network, no root. D-Bus test run `48346191216`: green on
  amd64 and arm64 (record, validation, revoke/restore, old/future rejection,
  clear history, newest-first order, file modes).
- **Shell**: `PrivacyClient` (Qt 6 D-Bus) exposes the feed to QML. The
  privacy panel and the new Settings window read it; no sample rows remain.
  If the service is not running, the UI says so. Settings has a searchable
  sidebar, Privacy / Updates / About pages and Clear history.

Shell screenshots run `48346968597` (amd64 + arm64), rendered inside one
private `dbus-run-session` with four seeded test events; the run also
asserts the bridge with `--check-privacy` (`available=true accesses=4`).

Screenshot rounds:

| Round | Runs | Result |
|---|---|---|
| 1 | 48344468997 / 48344468867 | FAIL: the test and screenshot scripts were not executable, so `dbus-run-session` could not exec them. Fixed with mode 755. |
| 2 | 48345279486 | Build and shots green, but the image showed the feed oldest-first: the store prepended events instead of sorting by timestamp. Fixed the store; the first order assertion (run `48345832832`) kept an older event and failed, then passed with a clean history. |
| 3 | 48346968597 | PASS. The Settings shot now also forces a sidebar hover (Updates) and the first switch focus ring (Camera). |

Criteria verdict (light, dark, high-contrast, states, settings, settings 150%, desktop 150%):

- Visual hierarchy: PASS — Settings has one focal page title; the sidebar
  and Clear history stay secondary. The desktop panel remains the identity
  component.
- Alignment: PASS — 8/12/24px insets, 56px rows, 4px logical grid; every
  token scales together at 150%.
- Density: PASS — calm, not cramped; the empty space under four rows is
  data-dependent, not a fixed box.
- Radius coherence: PASS — only 0/6/12px; switch track and active dot are
  functional shapes (radius = half height), as recorded before.
- Contrast: PASS — colours come only from `Theme.qml`; revoked text uses the
  measured warning token and the focus ring the measured accent.
- States: PASS — sidebar selected (accentSoft + 2px bar), hover (Updates),
  switch focus ring (Camera); the desktop states shot still covers disabled
  menu item, revoked row and dock/menu hover.
- Text at 150%: PASS — Settings scales to 1368×678 inside 1440×900 with no
  clipping; the desktop 150% shot is unchanged.

Known limits, honestly stated:

- `xdg-desktop-portal` is not connected: no real camera, microphone,
  location or file access is recorded. The feed in CI comes from events
  inserted over D-Bus by `tests/privacy-seed.sh`.
- Any process of the same user can call the service: the session bus is the
  trust domain.
- Keyboard traversal inside Settings is implemented but not exercised in CI;
  the screenshots use forced focus states.
- No window manager yet: Settings is a shell surface, not a managed window.
- Motion smoothness is not judged in CI (software rendering).

Status: Phase 5 criteria PASS with the gaps above. Next: Phase 6 (installer)
or the UTM VM for a real interactive session — owner's choice.

### Phase 6 — installer UI prototype + backend (2026-12-09)

Two deliverables, two kinds of evidence:

- **Installer UI prototype** (`shell/qml/InstallerView.qml`): three steps —
  Disk, Account, Confirm — with the same tokens, spacing and states as the
  shell. Screenshots come from the shell CI (`tests/shell-screenshots.sh`,
  six additional shots).
- **Installer backend** (`installer/leon-install`): no UI of its own; evidence
  is the install/verify/boot log, not a picture. Run `48396816758`: the
  backend installs into a disk image (GPT, LUKS2 + recovery key, btrfs
  `@`/`@home`, user, GRUB removable EFI) on amd64 and arm64; verification
  checks LUKS2, fstab, crypttab, account, hardening and GRUB, opens the
  volume with passphrase and recovery key, and boots the installed amd64
  disk in QEMU/OVMF to a serial `login:` prompt (`BOOT OK`).

Criteria verdict (installer screenshots: disk, account, confirm, steps 1–3):

- Visual hierarchy: PASS — one title and one primary action per step; the
  step indicator stays secondary.
- Alignment: PASS — same 4px grid and 24px insets as the shell; content
  starts below the step indicator (no overlap, fixed after round 1).
- Density: PASS — calm form; no decorative clutter.
- Radius coherence: PASS — only 0/6/12px.
- Contrast: PASS — colours come only from `Theme.qml` (Phase 2 gate).
- States: PASS — primary button and form fields show hover/focus/disabled
  states in the screenshots.
- Text at 150%: PASS — the installer views scale with the shell UI scale;
  no clipping in the shots.

Known limits, honestly stated:

- The UI is a prototype: values are sample data and the Install button is
  not wired to the backend. No live ISO with the installer UI yet.
- No real disk detection, no privileged UI→backend channel yet.
- Secure Boot/shim and TPM are not integrated; real hardware install is
  unverified. arm64 boot of the installed disk is not covered (install +
  verify only).

Status: Phase 6 criteria PASS with the gaps above. Next: live image with
the installer UI, or the UTM VM for a real interactive session — owner's
choice.

### Phase 7 — OTA updater (no new UI surface, 2026-12-09)

No new QML surface in this phase; the Settings Updates page keeps its
Phase 5 honest static text ("no update service in this build") until it is
wired to `leon-updater` in a later phase. Design criteria therefore do not
re-apply; nothing visual changed.

Evidence is the updater test log, not a picture. Run `48412110786`
(amd64 + arm64): valid minisign signature accepted, tampered manifest
rejected with the root untouched, downgrade rejected, update applied with
pre-update snapshot and pending state, boot counting recorded, rollback
restoring the previous tree byte-for-byte. Lint run `48412110808`: green.

Known limits, honestly stated:

- Settings Updates page not wired to the client; beta channel not
  published; GRUB boot-counted entries not hooked (boot counting is local
  client state only).
- No release tag cut yet: the production signing key in the `release`
  Environment does not exist, so no real signed release has been published
  or verified end-to-end (test keys only).

Status: Phase 7 OTA criteria PASS with the gaps above. Next: Phase 8
(polish and QA).

### Phase 8 — final design review (2026-12-09)

Final review of the shipped headless surfaces, from run `48416038109`
(amd64 + arm64, same shots): `shell-light.png`, `shell-dark.png`,
`shell-high-contrast.png`, `shell-states.png`, `shell-scale-150.png`,
`shell-settings.png`, `shell-settings-150.png`, `shell-install-disk.png`,
`shell-install-account.png`, `shell-install-confirm*.png` (light, dark,
high-contrast), plus the contrast gate run `48416044000`.

Judged as images (light, dark, high-contrast, states, 150%, installer):

- Visual hierarchy: PASS — one focal title per surface; the installer
  Confirm keeps steps secondary and the erase warning in warning colour.
- Alignment: PASS — 4px grid holds in every theme and at 150%.
- Density: PASS — calm; no decorative clutter; the installer form stays
  one column with one primary action.
- Radius coherence: PASS — only 0/6/12px (switch/dot functional shapes
  excepted, as recorded since Phase 3).
- Contrast: PASS — `Theme.qml` still matches the token file; the Phase 2
  WCAG AA gate is measured, not guessed (57/57 pairs).
- States: PASS — hover, focus ring, disabled and revoked remain distinct
  in `shell-states.png`; installer dark/high-contrast shots keep the
  primary action readable.
- Text at 150%: PASS — shell and installer layouts reflow with no clipping
  (`shell-scale-150.png`, `shell-install-account-150.png`).

Known limits, honestly stated (see `docs/qa-report.md`):

- Headless software rendering only. Real keyboard input, DRM/KMS and the
  interactive Wayland session are NOT VERIFIED (no UTM VM yet).
- The installer UI is still a prototype not wired to the backend; the
  Settings Updates page is not wired to `leon-updater`.
- Motion smoothness is not judged in CI.

Status: Phase 8 final review PASS for the headless surfaces, with the
limits above. Phases 1–8 are closed; see `docs/qa-report.md`.
