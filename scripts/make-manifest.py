#!/usr/bin/env python3
"""Build the signed OTA manifest for one architecture (Phase 7).

Reads artifacts/leonos-<version>-<arch>.tar.gz, writes
leonos-latest-<arch>.json (schema 1) next to it. The caller signs the
manifest with minisign using the release Environment secret.
Linux/CI only; private keys never touch this script or the repo.

Usage: make-manifest.py <arch> <version> <artifacts-dir>
"""

from __future__ import annotations

import hashlib
import json
import os
import sys
from pathlib import Path


def main(argv):
    if len(argv) != 3:
        print("usage: make-manifest.py <arch> <version> <artifacts-dir>", file=sys.stderr)
        return 2
    arch, version, outdir = argv
    version = version[1:] if version.startswith("v") else version
    artifact_name = f"leonos-{version}-{arch}.tar.gz"
    artifact = Path(outdir) / artifact_name
    if not artifact.is_file():
        print(f"artifact not found: {artifact}", file=sys.stderr)
        return 1
    digest = hashlib.sha256()
    with open(artifact, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 256), b""):
            digest.update(chunk)
    manifest = {
        "schema": 1,
        "version": version,
        "channel": "stable",
        "arch": arch,
        "release": version,
        "published_at": os.environ.get("LEONOS_PUBLISHED_AT", ""),
        "changelog": os.environ.get("LEONOS_CHANGELOG", ""),
        "artifact": {
            "name": artifact_name,
            "url": artifact_name,
            "size": artifact.stat().st_size,
            "sha256": digest.hexdigest(),
        },
    }
    out = Path(outdir) / f"leonos-latest-{arch}.json"
    out.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"OK: {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
