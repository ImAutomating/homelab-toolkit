#!/usr/bin/env bash
# Homelab Toolkit by Automating
set -uo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)" || exit 1
VERSION="$(cat "$ROOT_DIR/VERSION")" || exit 1
# shellcheck source=core/common.sh
source "$ROOT_DIR/core/common.sh"
# shellcheck source=core/health.sh
source "$ROOT_DIR/core/health.sh"
# shellcheck source=modules/apt.sh
source "$ROOT_DIR/modules/apt.sh"
# shellcheck source=modules/apps.sh
source "$ROOT_DIR/modules/apps.sh"
# shellcheck source=core/cli.sh
source "$ROOT_DIR/core/cli.sh"
main "$@"
