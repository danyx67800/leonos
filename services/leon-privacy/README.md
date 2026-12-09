# leon-privacy

Local privacy access log for LeonOS. It runs as the user on the **session
bus**. It does not use root, does not open network sockets and does not
contact any server.

## D-Bus API

| Item | Value |
|---|---|
| Bus name | `org.leonos.Privacy` |
| Object | `/org/leonos/Privacy` |
| Interface | `org.leonos.Privacy` |
| Signal | `Changed()` |

Methods:

| Method | Signature | Meaning |
|---|---|---|
| `Record` | `s app, s kind, t timestamp` → `b` | Add an access event. `kind` is `camera`, `microphone`, `location` or `files`. Events older than 7 days or more than 5 minutes in the future are rejected. |
| `Revoke` | `s app, s kind` → `b` | Deny access for this app/kind. Persists across `ClearHistory`. |
| `Restore` | `s app, s kind` → `b` | Remove the denial. |
| `ClearHistory` | → `b` | Delete access events. Revocations stay. |
| `ListAccesses` | → `s` | JSON, newest first: `{"version":1,"accesses":[{"app":"Camera","kind":"camera","timestamp":1765000000,"allowed":true}]}` |

## State

- Path: `$XDG_STATE_HOME/leonos/privacy.json`, fallback
  `~/.local/state/leonos/privacy.json`.
- `LEONOS_PRIVACY_STATE` overrides the full file path (tests only).
- File mode 0600, directory 0700, written atomically with `QSaveFile`.
- Retention 7 days, maximum 1000 events. Corrupt state starts empty and logs a
  warning; it never blocks startup.

## Security limits (declared)

- Any process of the same user can call the service. That is the same trust
  domain as the user session.
- `xdg-desktop-portal` is **not** connected yet: in this phase no real access
  is recorded. Tests and screenshots insert events over D-Bus.

## Build and test

```sh
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
sh tests/privacy-service-test.sh services/leon-privacy/build/leon-privacy
```

The test starts a private `dbus-run-session`; it does not touch the real
session bus or the real state directory.
