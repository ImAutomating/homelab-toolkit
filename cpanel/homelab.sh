#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# MIT License
# 
# Copyright (c) 2026 Automating
# 
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
# 
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
# 
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.
# Permanent custom-domain launcher for Homelab Toolkit by Automating.
# Fetch one complete snapshot of the public main branch on every invocation.
set -euo pipefail

launch() {
    local url='https://github.com/ImAutomating/homelab-toolkit/archive/refs/heads/main.tar.gz'
    local tool file path special root=homelab-toolkit-main
    for tool in curl tar gzip mktemp find grep bash xargs; do
        command -v "$tool" >/dev/null || { printf 'Automating requires %s.\n' "$tool" >&2; return 1; }
    done

    work="$(mktemp -d /tmp/homelab-toolkit.XXXXXXXX)"
    trap 'rm -rf -- "$work"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM HUP
    printf 'Automating | Fetching Homelab Toolkit from GitHub...\n' >&2
    if ! curl -q --proto '=https' --proto-redir '=https' --retry 2 --connect-timeout 15 \
        --max-time 120 --max-filesize 16777216 -fsSL -o "$work/source.tar.gz" "$url"; then
        printf 'Could not download Homelab Toolkit. Check GitHub connectivity and retry.\n' >&2
        return 1
    fi

    # Validate paths and entry types before extraction; reject links, device files
    # and unusual names. GitHub archives have one known top-level directory.
    if ! gzip -t "$work/source.tar.gz" ||
       ! LC_ALL=C tar -tzf "$work/source.tar.gz" > "$work/paths" ||
       ! LC_ALL=C tar -tvzf "$work/source.tar.gz" > "$work/types"; then
        printf 'Invalid or incomplete GitHub archive. Toolkit stopped.\n' >&2
        return 1
    fi
    while IFS= read -r path; do
        if [[ ! "$path" =~ ^[A-Za-z0-9._/-]+$ || "$path" != "$root/"* ]]; then
            printf 'Unexpected archive path. Toolkit stopped.\n' >&2
            return 1
        fi
        case "/$path/" in
            */../*|*/./*) printf 'Unsafe archive path. Toolkit stopped.\n' >&2; return 1;;
        esac
    done < "$work/paths"
    if grep -qvE '^[d-]' "$work/types"; then
        printf 'Unexpected archive entry type. Toolkit stopped.\n' >&2
        return 1
    fi

    mkdir "$work/source"
    if ! tar -xzf "$work/source.tar.gz" -C "$work/source" --strip-components=1 \
        --no-same-owner --no-same-permissions; then
        printf 'Could not extract GitHub archive. Toolkit stopped.\n' >&2
        return 1
    fi
    if ! special="$(find "$work/source" ! -type d ! -type f -print -quit)" || [[ -n "$special" ]]; then
        printf 'Unexpected extracted file type. Toolkit stopped.\n' >&2
        return 1
    fi
    for file in homelab.sh VERSION; do
        [[ -s "$work/source/$file" ]] || { printf 'Missing %s. Toolkit stopped.\n' "$file" >&2; return 1; }
    done
    # Validate every Bash script without executing it. Future modules are included
    # automatically in the snapshot; the launcher never needs a module list.
    if ! find "$work/source" -type f -name '*.sh' -print0 | xargs -0 -r -n1 bash -n; then
        printf 'Invalid shell source. Toolkit stopped.\n' >&2
        return 1
    fi

    # Preserve stdin for the menu, forward all flags and return the toolkit status.
    bash "$work/source/homelab.sh" "$@"
}

launch "$@"
