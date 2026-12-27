# Bundle distribution and self-update

The alpha is distributed via a permanent custom-domain launcher that fetches main. See [cPanel distribution](DISTRIBUTION.md). A separately reviewed standalone script remains available for pinned or offline installation.

1. Review the source and choose a full commit SHA or a verified signed release.
2. Run ShellCheck and mocked tests, and test in disposable real Ubuntu and Debian VMs.
3. Run bash scripts/build.sh to create dist/homelab and dist/homelab.sha256.
4. Recompute the checksum and compare with a separately trusted value before deploying.
5. After review, install with sudo install -o root -g root -m 0755 dist/homelab /usr/local/bin/homelab.
6. Verify homelab version and homelab --dry-run check.

Checksums built alongside the script detect accidental corruption but do not
authenticate the publisher. Before stable distribution, define a signed
release verification policy with an independently distributed trusted key.
A future self-updater must verify authenticity and contents, require explicit
approval and atomically replace only the installed toolkit command.
