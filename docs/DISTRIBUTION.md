# cPanel distribution

Homelab Toolkit is distributed as the complete standalone Bash bundle,
not a script that fetches private GitHub content. Machines running it
do not require GitHub accounts, tokens, or deploy keys.

## Build

From a reviewed commit:

```bash
bash tests/test.sh
bash scripts/package-cpanel.sh
```

This creates `dist/Homelab-Toolkit-<version>-cPanel.zip`. The CI workflow
also makes this available as the `homelab-toolkit-cpanel` workflow artifact
when CI passes. Access to GitHub is only needed by the maintainer.

The ZIP contains exactly three static files at the root:

- `homelab.sh` — complete standalone script, with the MIT licence embedded.
- `homelab.sh.sha256` — SHA-256 checksum for the script.
- `homelab.version` — current distributed version.

## Deploy

1. Sign in to your existing cPanel account and open File Manager.
2. Locate the **automating.pw** document root using Domains; it is the
   directory containing the existing `pterodactyl.sh` launcher.
3. Upload the ZIP into that directory and extract its three files there.
   Do not extract into a nested folder, overwrite unrelated files, change
   permissions on the site, or leave the ZIP in the public document root.
4. Verify the downloaded files match the reviewed local build. Do not
   advertise the URLs until all checks pass.

Expected endpoints:

- https://automating.pw/homelab.sh
- https://automating.pw/homelab.sh.sha256
- https://automating.pw/homelab.version

A private source repository does not make a web-served Bash script private.
Anyone with the public URL can read the distributable script. Do not include
tokens, credentials, private hostnames or unpublished proprietary material.

## Test and verify

Use a disposable Ubuntu or Debian VM, not a production host. Download first,
verify the entire file, then execute it without root in dry-run mode:

```bash
workdir="$(mktemp -d)" &&
cd "$workdir" &&
curl -fsSL --proto '=https' https://automating.pw/homelab.sh -o homelab.sh &&
curl -fsSL --proto '=https' https://automating.pw/homelab.sh.sha256 -o homelab.sh.sha256 &&
sha256sum -c homelab.sh.sha256 &&
bash -n homelab.sh
```

Do not proceed if any step fails. Compare the script's SHA-256 with the digest
from the reviewed CI/local build via an independent trusted channel before
running `bash homelab.sh --dry-run`. The hosted checksum alone detects corruption, not a compromised
website. The current alpha is not cryptographically signed.

For repeated use, after reviewing and verifying the exact file, install
the standalone bundle with a root-owned mode-0755 destination and use
`homelab --dry-run`. Never pipe an unverified remote script directly to root.

## Future updates

Run CI against the reviewed commit, download the new cPanel artifact, and
replace only these three files. Keep a local copy of the previous bundle
for rollback. No automated cPanel publishing is enabled; a hosting
credential is not needed in GitHub. When switching releases, downloaders
must check the pinned digest and retry if script/checksum do not match.
