# Security Policy

## Supported versions

| Version | Supported |
|---|---|
| Latest release on the `stable` channel | Yes |
| Older releases | Security fixes only if listed in the release notes |

## Reporting a vulnerability

**Do not open a public issue for security bugs.**

Report privately through GitHub Private Vulnerability Reporting:

1. Open the repository on GitHub.
2. Go to **Security → Report a vulnerability**.
3. Describe the problem, affected component, and steps to reproduce.

This document is public. It describes what LeonOS protects and how each measure is verified
in `docs/SECURITY.md`. Private reports stay private until a fix is available.

## What to include

- Component (compositor, shell, `leon-updater`, installer, image build).
- Steps to reproduce and expected vs actual behaviour.
- Architecture tested (amd64/arm64) and whether the test ran in a VM or on real hardware.

## Response target

- Acknowledgement: within 7 days.
- Fix or mitigation plan: before any public disclosure.
- Credit: credited in the release notes unless you prefer to stay anonymous.

No telemetry, analytics, or remote crash reporting is sent by default. Online services are
opt-in and documented in `docs/SECURITY.md`.
