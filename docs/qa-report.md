# LeonOS — QA report (Phase 8, 2026-12-09)

Final QA for Phases 1–7. One line per checklist row in `docs/SECURITY.md`
section 9: `PASS`, `FAIL` or `NOT VERIFIED`, always with proof (run ID or
local run) and the honest limit. A row with no proof is never `PASS`.

## Evidence runs (all on `main`, 2026-12-09)

| Run | Workflow | Result |
|---|---|---|
| `48422337877` | CI lint (`7ce5531`..`3657e9e`) | success |
| `48422338053` | Installer (`ae24cf6`..`3657e9e`) | success, amd64 + arm64 |
| `48422337851` | Integration QA (`3657e9e`) | success, amd64 + arm64 |
| `48417978770` | Installer with verify tracing | success |
| `48416038109` | Shell screenshots (final design review) | success |
| `48416044000` | Design contrast + prototype | success |
| `48412110786` | Updater, local server test (Phase 7) | success |

Integration local proof (privileged container, same tools as CI):
`PASS=12 FAIL=0 SKIP=1` on arm64 before the CI split; after the split the
installer step runs on the runner host (proof: run `48422338053`), the
container keeps lint, privacy D-Bus, OTA and the static gates.

## Security checklist (docs/SECURITY.md section 9)

| Row | Verdict | Proof / limit |
|---|---|---|
| `lynis audit system` score and threshold | NOT VERIFIED | `lynis` is not installed in the CI containers; the integration log records `LYNIS_MISSING`. Install it on a real installed system, measure, then fix the threshold. Never guess. |
| Port 22 blocked by default (nftables) | NOT VERIFIED | The minimal ISO and the test disk ship no firewall ruleset and no `sshd` (nothing listens on 22, verified in the install/boot tests). Rules are not written yet, so the row stays open. |
| No listening port outside the approved list (`ss -tlnp`) | PASS (test scope) | The installer enables no listening service; the integration static gate finds no `socket.bind`/`listen` in production installer/updater code, and the installed-disk boot reaches `login:` with no extra service. A full `ss` capture on a running installed system is still TODO. |
| sysctl hardening values | PASS | `install-test.sh` asserts `/etc/sysctl.d/90-leonos-hardening.conf` on the installed disk (kptr_restrict=2, dmesg_restrict=1, unprivileged_bpf_disabled=2, yama.ptrace_scope=1); runs `48422338053`, `48422337851`. |
| AppArmor enforce for LeonOS services | NOT VERIFIED | No LeonOS AppArmor profiles are shipped yet. The ISO hook sets `apparmor=1 security=apparmor`, but enforce needs real profiles. |
| LUKS2 on the data partition after install | PASS | `install-test.sh` checks `cryptsetup isLuks` + `Version: 2`, opens with passphrase and recovery key; runs `48422338053`, `48422337851` (amd64 + arm64). |
| No root login (console and SSH) | PASS | `install-test.sh` asserts `root:!` in the installed `/etc/shadow`; the installer removes `ssh.service`. Same runs as above. |
| No outbound connection to project endpoints (no telemetry) | NOT VERIFIED (runtime) / PASS (static) | Static: the integration gate finds no telemetry/analytics strings and only the documented GitHub Releases URL in the updater. Runtime: no firewall log exists yet, so a clean-boot capture is still TODO. |
| OTA manifest with wrong signature rejected | PASS | `tests/updater-test.sh`: tampered manifest rejected with the root untouched, downgrade rejected, rollback byte-for-byte; run `48412110786`, re-run inside `48422337851`. |
| gitleaks clean on repo and PRs | PASS | The pre-commit hook runs on every commit of this session (`no leaks found`); CI lint run `48422337877` green. |
| ISO and manifest signed, SHA-256 published, provenance present | NOT VERIFIED | Needs a real `v*` tag and the production key in the `release` Environment. No tag has been cut. `release.yml` refuses to publish without the secret, by design. |

## Integration results (tests/integration-test.sh)

- Lint statico (bash -n, shellcheck, py_compile, YAML parse): PASS in
  `48422337851` (both architectures).
- Installer install+verify (+ boot on amd64): PASS on the runner host in
  `48422338053`; inside the CI container the loop partition nodes exist
  and pass shell tests but `cryptsetup` rejects them
  (`does not exist or access denied`, runs `48420418571`,
  `48421327945`). The workflow now splits the two contexts; the limit is
  recorded here, not hidden.
- Privacy service over a private session bus: PASS in `48422337851`.
- OTA with a local server: PASS in `48422337851`.
- Hardening values, locked root, ssh/getty handling: PASS (assertions in
  `install-test.sh` + static gates).
- Listening-socket and telemetry static gates: PASS.
- `lynis`: SKIP with `LYNIS_MISSING` (see table).

## Final design review

See the Phase 8 entry in `docs/design-review.md` (screenshots from run
`48416038109`). All criteria PASS for the headless surfaces; real Wayland
input, DRM and hardware remain NOT VERIFIED.

## NOT VERIFIED (honest list)

- Real hardware, Secure Boot, TPM.
- Interactive Wayland session (no UTM VM yet): real keyboard input, DRM/KMS,
  compositor + shell on one socket.
- arm64 boot of the installed disk (install + verify only).
- Firewall ruleset, AppArmor profiles, runtime telemetry capture, `lynis`
  threshold: code/config limits recorded in the table above.
- Real signed release: needs a `v*` tag and the production signing key.
- Settings Updates page wired to `leon-updater`; beta channel; GRUB
  boot-counting hook; delta updates.
