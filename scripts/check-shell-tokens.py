#!/usr/bin/env python3
"""Check that shell/qml/Theme.qml mirrors design/tokens/leonos.tokens.json.

The tokens JSON is the source of truth (docs/DESIGN.md section 3). QML cannot
import JSON at build time without extra tooling, so Theme.qml repeats the
values; this script fails when the two drift apart.

Usage: python3 scripts/check-shell-tokens.py
Exit 0 = every colour in Theme.qml matches the token file.
"""

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOKENS = ROOT / "design" / "tokens" / "leonos.tokens.json"
THEME_QML = ROOT / "shell" / "qml" / "Theme.qml"

# readonly property color surface0: hc ? "#.." : (dark ? "#.." : "#..")
LINE = re.compile(
    r'readonly property color (\w+):\s*'
    r'hc \? "(#[0-9a-fA-F]{6})" : \(dark \? "(#[0-9a-fA-F]{6})" : "(#[0-9a-fA-F]{6})"\)'
)


def kebab(name: str) -> str:
    # surface0 -> surface-0, textCaption -> text-caption, accentOn -> accent-on
    name = re.sub(r"(?<=[a-z])(?=[A-Z])", "-", name)
    name = re.sub(r"(?<=[a-z])(?=[0-9])", "-", name)
    return name.lower()


def main() -> int:
    tokens = json.loads(TOKENS.read_text(encoding="utf-8"))["color"]
    text = THEME_QML.read_text(encoding="utf-8")

    found = {}
    for match in LINE.finditer(text):
        prop, hc, dark, light = match.groups()
        found[kebab(prop)] = {"high-contrast": hc.lower(), "dark": dark.lower(), "light": light.lower()}

    failures = 0
    if not found:
        print("FAIL: no colour lines matched in Theme.qml (format changed?)", file=sys.stderr)
        return 1

    for token, values in sorted(found.items()):
        for theme in ("light", "dark", "high-contrast"):
            expected = tokens.get(theme, {}).get(token)
            actual = values[theme]
            if expected is None:
                print(f"FAIL: {token}: not in tokens.json theme {theme}")
                failures += 1
            elif expected.lower() != actual:
                print(f"FAIL: {token} [{theme}]: Theme.qml {actual} != tokens {expected}")
                failures += 1

    print(f"checked {len(found)} colours x 3 themes: "
          f"{'PASS' if failures == 0 else f'{failures} failure(s)'}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
