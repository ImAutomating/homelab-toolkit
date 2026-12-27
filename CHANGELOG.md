# Changelog

## 0.1.0-alpha.4 — 2026-12-27

- Added a dedicated System Maintenance submenu with package index refresh, standard upgrade, full upgrade, autoremove, autoclean, cached check, reboot status and explicitly confirmed reboot.
- Standard upgrade now allows new dependencies (such as new kernels) without allowing package removals.
- Full upgrade and autoremove explicitly warn about removals and only run after reviewing the plan and confirming once.
- Revalidate APT plans after confirmation, aborting if the plan changes.
- Added dry-run and regression coverage for all new options, including reboot cancellation.
- No operating system release upgrades; no cPanel launcher change.

## 0.1.0-alpha.3 — 2026-12-27

- cPanel now serves a permanent launcher; each invocation fetches the public GitHub main snapshot.
- Added bounded HTTPS download, archive path/type validation, source syntax checks, argument forwarding and cleanup.
- CI verifies the launcher with mock archives and generates a one-file cPanel package.
- Updated distribution documentation; subsequent toolkit changes do not require cPanel uploads.

## 0.1.0-alpha.2 — 2026-12-27

- One confirmation per system or targeted application package upgrade, after refreshing indexes and displaying the proposed changes.
- APT no longer repeats the yes/no prompt for a confirmed update; preserves modified configuration files and uses a noninteractive frontend.
- Explicit metadata refresh no longer requires extra confirmation.
- Needrestart lists outstanding service restarts instead of prompting for them; no automatic reboot.
- Regression coverage for cancellation, one-confirmation system and application updates, noninteractive execution and error handling.

## 0.1.0-alpha.1 — 2026-12-27

- Initial interactive maintenance menu and direct commands.
- Ubuntu/Debian APT updates with confirmation, preflight and simulation.
- Application inventory and selective APT-managed application updates.
- Read-only container inventory, health checks and action logs.
- Standalone bundle builder, checksum, CI and mocked regression tests.
- Documentation for manual verified toolkit updates.
- cPanel-ready standalone distribution with checksum and version metadata; CI generates a downloadable package.
