# Module framework

- core/common.sh: terminal output, confirmation, OS support, logging.
- core/health.sh: health and APT preflight.
- modules/apt.sh: APT planning, index refresh, apply.
- modules/apps.sh: application registry, detection, capability policy and dispatch.
- core/cli.sh: user-facing menu and arguments.
- scripts/build.sh: concatenate reviewed modules into one runnable bundle.

The initial application registry maps a fixed ID to a label, packages,
detection signature and update capability. Application packages must come
from the allowlist and an installed-package query, never raw user input.

Future application modules should provide detection, version check, backup
prerequisites, explicit dry-run plan, confirmation, apply and post-update
verification. Keep upstream release selection and data migrations
application-specific. Complex apps remain manual until the module is tested
against supported installation variants. Avoid executing arbitrary scripts
or replacing tags without validating source, versions and rollback strategy.
