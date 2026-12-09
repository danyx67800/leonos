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
