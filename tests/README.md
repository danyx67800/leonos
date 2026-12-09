# LeonOS tests

| File | Phase | Purpose |
|---|---|---|
| `boot-test.sh` | 1 | Boot ISO in QEMU, wait for login prompt on serial console, verify from log content |
| `compositor-smoke.sh` | 3 | Start the compositor nested, wait for its Wayland socket, check the exported globals |
| `privacy-service-test.sh` | 5 | Start `leon-privacy` on a private session bus and check records, revoke/restore, retention, clear-history and file permissions |
| `privacy-seed.sh` | 5 | Insert four sample access events for the shell screenshots (test data only) |
| `shell-screenshots.sh` | 5 | Start the privacy service, seed events, render all shell screenshots inside one private session bus |
| (future) QMP screendump scripts | 6 | GUI screenshots of installer/first boot via QMP `screendump` |
| (future) headless compositor screenshots | 3–4 | `grim` + headless backend for shell component review |

Rules:

- Tests run on Linux (CI or UTM VM), never as ISO builds on macOS.
- A test result is verified from observable output (console log, screenshot, exit code), never assumed.
- CI rendering is software (`llvmpipe`): animation smoothness is judged on UTM/real hardware, not in CI.
