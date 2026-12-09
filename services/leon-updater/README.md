# leon-updater

Signed OTA updater for LeonOS (Phase 7). A CLI tool the user runs
explicitly. It has no daemon, no timer, no token and no network calls
other than the static release URLs. It never reboots the machine.

## How it works

1. Download the per-architecture manifest and its minisign signature
   from a static URL (`releases/latest/download/leonos-latest-<arch>.json`).
   No GitHub REST API, no token in the client.
2. Verify the ed25519 signature with `minisign` **before** reading the
   manifest. A bad signature stops here; the system is untouched.
3. Read and validate the manifest (JSON schema 1: `version`, `channel`,
   `arch`, `artifact.name/url/size/sha256`). A manifest for another
   architecture is rejected. A version older than or equal to the
   current one is rejected (no downgrade; `rollback` is the explicit
   restore path).
4. Download the artifact (the full system payload tarball) with
   `Range` resume when the server supports it.
5. Verify artifact size and SHA-256 against the signed manifest.
6. Take a pre-update snapshot: a read-only btrfs subvolume snapshot of
   the root, stored **outside** the root subvolume on the same btrfs
   filesystem (`/.snapshots/pre-update` by default, mode 0700 — it
   holds copies of system files such as `/etc/shadow`). If the root is
   not btrfs, `update` refuses unless `--allow-no-snapshot` is given
   (tests only; it then keeps a plain copy as the test snapshot).
7. Extract the payload safely into staging: absolute paths, `..`,
   device/FIFO members and links that escape the staging directory are
   rejected.
8. Sync staging to the root with `rsync --delete`, then verify that
   `etc/leonos-release` has the manifest version. Local state records
   the pending version.

## Commands

| Command | Meaning |
|---|---|
| `check` | Verify the signed manifest and print current vs available version. |
| `update` | Download, verify, snapshot, apply. Writes a `pending` marker. |
| `rollback` | Restore the pre-update snapshot (`rsync --delete` snapshot → root) and verify the restored version. |
| `status` | Print architecture, version, pending state, boot attempts, snapshot path. |
| `record-boot` | Count one boot attempt for a pending update. After 3 attempts without `confirm-boot`, roll back automatically. |
| `confirm-boot` | Mark the pending update good; clear the marker. |

Options: `--root`, `--base-url`, `--manifest-name`, `--public-key`,
`--snapshot-dir`, `--state-dir`, `--arch`, `--channel`,
`--allow-no-snapshot` (tests only).

Current version comes from `<root>/etc/leonos-release` (`VERSION="x.y.z"`).

## Security limits (declared)

- Signature verification uses `minisign` with the public key installed
  on the system (`/etc/leonos/release.pub`). The private key lives only
  as a secret of the GitHub `release` Environment. A compromised
  public key on disk is out of scope here.
- Boot counting is local state only in Phase 7. The GRUB boot-counted
  entries hook is **not** implemented yet.
- The payload is a complete root tree synced with `rsync --delete`,
  not a Debian package transaction applied by `dpkg`. Package-level
  atomicity is not claimed.
- Download uses plain HTTP on the local test server; production uses
  HTTPS from GitHub Releases. Integrity comes from the signed manifest,
  not from transport.

## Build and test

The tool is a single Python 3 script (standard library only), plus the
system tools above.

```sh
sh tests/updater-test.sh arm64   # or amd64
```

The test serves a signed payload from a local `python3 -m http.server`
on 127.0.0.1 and checks: valid signature accepted, tampered manifest
rejected with the root untouched, downgrade rejected, update applied
with snapshot and pending state, boot counting, and rollback restoring
the previous tree byte-for-byte. Test-only signing keys are generated
in a temp directory and deleted.
