# Leon Icons — origin and licence register

Rule (docs/DESIGN.md section 7): every icon records its origin and licence here
**before** it is used. No icon enters the set without a row in this table.

| Icon | File | Origin | Licence | Notes |
|---|---|---|---|---|
| all icons in `leon-icons.svg` | `design/icons/leon-icons.svg` | Hand-drawn for LeonOS (Phase 2), 24px grid, 1.5px stroke | GPL-3.0 (same as repo) | Stroke-only; optical alignment per shape (see `design/prototype/` specimen) |

Starting points allowed by DESIGN.md section 7 (Lucide, ISC) were **not** used
as-is in Phase 2: the first set is drawn by hand so the stroke and corner
language is LeonOS's own. If a Lucide glyph is adapted later, add its row here
with the upstream file name and ISC licence text before committing it.

## Grid and stroke rules

- Canvas 24×24, stroke 1.5px, round caps/joins derived from the stroke.
- Optical alignment: circles sit on a 20px box, squares on 18px, horizontal
  lines keep 1.5px weight at 12px centre — shapes are nudged so they *look*
  aligned, not just mathematically aligned.
- Icons inherit `currentColor`; the set has no fill except a few dots/cores
  that are part of the glyph (privacy dot).
