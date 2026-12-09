# LeonOS tests

| File | Phase | Purpose |
|---|---|---|
| `boot-test.sh` | 1 | Boot ISO in QEMU, wait for login prompt on serial console, verify from log content |
| (future) QMP screendump scripts | 6 | GUI screenshots of installer/first boot via QMP `screendump` |
| (future) headless compositor screenshots | 3–4 | `grim` + headless backend for shell component review |

Rules:

- Tests run on Linux (CI or UTM VM), never as ISO builds on macOS.
- A test result is verified from observable output (console log, screenshot, exit code), never assumed.
- CI rendering is software (`llvmpipe`): animation smoothness is judged on UTM/real hardware, not in CI.
