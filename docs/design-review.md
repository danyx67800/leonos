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
