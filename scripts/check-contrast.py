#!/usr/bin/env python3
"""LeonOS contrast gate (docs/DESIGN.md section 3, docs/SECURITY.md section 9).

Reads design/tokens/leonos.tokens.json and checks every text/background
pair used by the prototype (design/prototype/) against WCAG AA:
  - normal text  >= 4.5:1
  - large text   >= 3.0:1  (titles, display)
  - disabled text is exempt from AA by WCAG, but must stay >= 3.0:1 so it
    remains legible; it is reported, not hidden.

Usage: python3 scripts/check-contrast.py [--json PATH]
Exit code 0 = all pass, 1 = at least one failure.
No third-party packages: standard library only.
"""

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOKENS = ROOT / "design" / "tokens" / "leonos.tokens.json"

AA_NORMAL = 4.5
AA_LARGE = 3.0
DISABLED_MIN = 3.0

# (foreground token, background token, kind) pairs per theme.
PAIRS = [
    ("text-primary", "surface-0", "normal"),
    ("text-primary", "surface-1", "normal"),
    ("text-primary", "surface-2", "normal"),
    ("text-primary", "surface-3", "normal"),
    ("text-secondary", "surface-0", "normal"),
    ("text-secondary", "surface-1", "normal"),
    ("text-secondary", "surface-2", "normal"),
    ("accent", "surface-0", "normal"),
    ("accent", "surface-1", "normal"),
    ("accent-on", "accent", "normal"),
    ("text-primary", "accent-soft", "normal"),
    ("accent", "accent-soft", "normal"),
    ("danger", "surface-1", "normal"),
    ("warning", "surface-1", "normal"),
    ("text-primary", "danger-soft", "normal"),
    ("text-primary", "warning-soft", "normal"),
    ("text-disabled", "surface-1", "disabled"),
    ("focus-ring", "surface-0", "large"),   # focus ring is a non-text UI component: >= 3:1
    ("focus-ring", "surface-1", "large"),
]


def srgb_channel(c: int) -> float:
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def luminance(hex_color: str) -> float:
    h = hex_color.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    return 0.2126 * srgb_channel(r) + 0.7152 * srgb_channel(g) + 0.0722 * srgb_channel(b)


def ratio(fg: str, bg: str) -> float:
    l1, l2 = luminance(fg), luminance(bg)
    lo, hi = min(l1, l2), max(l1, l2)
    return (hi + 0.05) / (lo + 0.05)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--json", default="", help="write a machine-readable report to this path")
    ap.add_argument("--tokens", default=str(TOKENS), help="path to leonos.tokens.json")
    args = ap.parse_args()

    data = json.loads(Path(args.tokens).read_text(encoding="utf-8"))
    themes = data["color"]

    results = []
    failures = 0
    for theme, palette in themes.items():
        for fg, bg, kind in PAIRS:
            if fg not in palette or bg not in palette:
                results.append({
                    "theme": theme, "fg": fg, "bg": bg, "kind": kind,
                    "ratio": None, "required": None, "ok": False,
                    "error": "token missing",
                })
                failures += 1
                continue
            r = ratio(palette[fg], palette[bg])
            required = {"normal": AA_NORMAL, "large": AA_LARGE, "disabled": DISABLED_MIN}[kind]
            ok = r >= required
            if not ok:
                failures += 1
            results.append({
                "theme": theme, "fg": fg, "bg": bg, "kind": kind,
                "fg_hex": palette[fg], "bg_hex": palette[bg],
                "ratio": round(r, 2), "required": required, "ok": ok,
                "error": "",
            })

    print("LeonOS contrast gate — WCAG AA (normal >= 4.5, large/non-text >= 3.0)")
    for theme in themes:
        print(f"\n[{theme}]")
        for row in [x for x in results if x["theme"] == theme]:
            status = "PASS" if row["ok"] else "FAIL"
            line = (f"  {status}  {row['fg']:16s} on {row['bg']:13s} "
                    f"ratio={row['ratio']} req={row['required']} ({row['kind']})")
            if row.get("error"):
                line += f"  ERROR: {row['error']}"
            print(line)
    print(f"\n{'PASS' if failures == 0 else 'FAIL'}: {len(results) - failures}/{len(results)} pairs pass, "
          f"{failures} failure(s).")

    if args.json:
        out = Path(args.json)
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(
            {"ok": failures == 0, "failures": failures, "results": results}, indent=2) + "\n",
            encoding="utf-8")

    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
