#!/usr/bin/env python3
"""Render LeonOS prototype screenshots for the design review.

Builds a self-contained HTML (icons inlined from leon-icons.svg, fonts
referenced by relative path) and screenshots it in headless Chromium at
1440x900 for the three themes, plus a 150% text-scale variant of light.
The page itself is static: no JavaScript runs in the prototype; the only
script here is the screenshot driver.

Requires: chromium or google-chrome on PATH (CI installs it), or
--check mode which only validates assets and prints the render plan.

Usage:
  python3 scripts/render-prototype.py --out DIR [--check]
Exit 0 = all screenshots written (or, with --check, all assets valid).
"""

import argparse
import html as html_mod
import re
import shutil
import subprocess
import sys
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
PROTO = ROOT / "design" / "prototype" / "index.html"
TOKENS = ROOT / "design" / "tokens" / "leonos.tokens.css"
ICONS = ROOT / "design" / "icons" / "leon-icons.svg"
WALLPAPERS = {
    "light": ROOT / "design" / "wallpapers" / "dune-paper.svg",
    "dark": ROOT / "design" / "wallpapers" / "forest-night.svg",
    "high-contrast": ROOT / "design" / "wallpapers" / "ridge.svg",
}
FONTS = [
    ROOT / "design" / "fonts" / "IBMPlexSans" / "IBMPlexSans[wdth,wght].ttf",
    ROOT / "design" / "fonts" / "IBMPlexMono" / "IBMPlexMono-Regular.ttf",
    ROOT / "design" / "fonts" / "IBMPlexMono" / "IBMPlexMono-SemiBold.ttf",
]

# (name, html attribute, window height). The 150% variant reflows taller,
# so it needs a taller window or the bottom sheets are clipped.
VARIANTS = [
    ("light", "", 3200),
    ("dark", 'data-theme="dark"', 3200),
    ("high-contrast", 'data-theme="high-contrast"', 3200),
    ("light-150pct", 'data-scale="150"', 5600),
]


def check_assets():
    problems = []
    for path in [PROTO, TOKENS, ICONS, *WALLPAPERS.values(), *FONTS]:
        if not path.exists():
            problems.append(f"missing: {path.relative_to(ROOT)}")
    if problems:
        return problems
    ET.parse(str(ICONS))
    for w in WALLPAPERS.values():
        ET.parse(str(w))
    ids = {e.get("id") for e in ET.parse(str(ICONS)).iter() if e.get("id")}
    proto = PROTO.read_text(encoding="utf-8")
    used = set(re.findall(r'href="#(icon-[a-z0-9-]+)"', proto))
    missing = sorted(used - ids)
    if missing:
        problems.append("prototype uses icons not in sprite: " + ", ".join(missing))
    return problems


def build_page(variant_attr: str, out_html: Path):
    """Inline tokens CSS + icon sprite into one HTML file.

    Fonts and wallpapers keep relative URLs, so the output dir must sit
    beside design/ (we write into out dir under repo via symlink-free
    copy of relative paths: simplest is to write the built HTML inside
    design/prototype/render/ so ../tokens etc. still resolve).
    """
    src = PROTO.read_text(encoding="utf-8")
    tokens_css = TOKENS.read_text(encoding="utf-8")
    sprite = ICONS.read_text(encoding="utf-8")
    # Extract the <defs> group from the sprite.
    m = re.search(r"<defs>(.*?)</defs>", sprite, re.S)
    defs_inner = m.group(1) if m else ""
    src = src.replace(
        '<link rel="stylesheet" href="../tokens/leonos.tokens.css">',
        "<style>\n" + tokens_css + "\n</style>",
    )
    src = src.replace(
        "<!-- Icons are inlined by the screenshot builder from leon-icons.svg;\n"
        "         placeholders below are replaced at build time. -->",
        defs_inner,
    )
    if variant_attr:
        src = src.replace("<html lang=\"en\">", f'<html lang="en" {variant_attr}>', 1)
    out_html.parent.mkdir(parents=True, exist_ok=True)
    out_html.write_text(src, encoding="utf-8")
    return out_html


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--out", default=str(ROOT / "design" / "prototype" / "render"))
    ap.add_argument("--check", action="store_true", help="validate assets only, no screenshots")
    args = ap.parse_args()

    problems = check_assets()
    if problems:
        for p in problems:
            print(f"ERROR: {p}", file=sys.stderr)
        return 1
    print("assets OK: tokens, icons (sprite ids), wallpapers, fonts present and valid")

    if args.check:
        used = set(re.findall(r'href="#(icon-[a-z0-9-]+)"',
                              PROTO.read_text(encoding="utf-8")))
        print(f"icons used by prototype: {len(used)}")
        print("render plan: " + ", ".join(name for name, _, _h in VARIANTS))
        return 0

    chrome = shutil.which("chromium") or shutil.which("chromium-browser") or shutil.which("google-chrome")
    if not chrome:
        print("ERROR: no chromium/google-chrome on PATH (CI installs it)", file=sys.stderr)
        return 1

    out = Path(args.out)
    if not out.is_absolute():
        out = ROOT / out
    out.mkdir(parents=True, exist_ok=True)
    shots = []
    for name, attr, height in VARIANTS:
        page = build_page(attr, out / f"prototype-{name}.html")
        shot = out / f"prototype-{name}.png"
        cmd = [
            chrome, "--headless=new", "--disable-gpu", "--no-sandbox",
            "--hide-scrollbars", f"--window-size=1440,{height}",
            f"--screenshot={shot}", f"file://{page.resolve()}",
        ]
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
        if r.returncode != 0 or not shot.exists():
            print(f"ERROR: {name} screenshot failed\n{r.stderr[-1500:]}", file=sys.stderr)
            return 1
        print(f"wrote {shot.relative_to(ROOT)} ({shot.stat().st_size} bytes)")
        shots.append(shot)
    print(f"done: {len(shots)} screenshots")
    return 0


if __name__ == "__main__":
    sys.exit(main())
