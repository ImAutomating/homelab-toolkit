# cPanel distribution

The domain serves a **permanent launcher** only. Each invocation downloads
one complete snapshot of the public GitHub repository's main branch.
All toolkit code, modules and version metadata are maintained in GitHub.
Machines running it need no GitHub tokens, accounts or deploy keys.

## One-time deployment

From a reviewed commit:

```bash
bash tests/test-launcher.sh
bash scripts/package-cpanel.sh
```

This creates `dist/Homelab-Toolkit-Launcher-cPanel.zip`. The CI workflow
also produces the `homelab-toolkit-cpanel` artifact after its checks pass.

1. In cPanel File Manager, open the automating.pw document root (the same
   directory as the existing pterodactyl.sh launcher).
2. Upload and extract the ZIP directly into that directory, replacing only
   homelab.sh. Remove the uploaded ZIP after extraction.
3. Remove the obsolete homelab.version and homelab.sh.sha256 files left
   by the old static distribution; they no longer represent the current
   toolkit. The launcher itself is stable and its hash should be verified
   against the reviewed cpanel/homelab.sh file in GitHub.
4. Fetch the launcher from the public domain, verify it, and test it on a
   disposable Ubuntu/Debian VM.

## Usage

Review the [launcher](https://github.com/ImAutomating/homelab-toolkit/blob/main/cpanel/homelab.sh)
and [source](https://github.com/ImAutomating/homelab-toolkit/tree/main).
After reviewing and verifying the launcher, invoke it in dry-run mode.

```bash
bash <(curl -fsSL https://automating.pw/homelab.sh) --dry-run
```

Other CLI commands pass through to the current toolkit:

```bash
bash <(curl -fsSL https://automating.pw/homelab.sh) version
```

For higher assurance download the entire launcher, compare its SHA-256
with a trusted reviewed copy, inspect the GitHub source, and run the
downloaded file locally. Do not execute unreviewed remote code as root.

The launcher downloads the fixed HTTPS GitHub main-branch archive into a
private temporary directory. It validates the archive before extraction,
checks Bash syntax, forwards command-line arguments and stdin, and
cleans up when finished. It does not escalate privileges, install packages
or request credentials. The toolkit may install packages only after its
normal root/confirmation requirements.

## Future updates

Update the repository through GitHub, run CI and merge reviewed code into
main. The next launch retrieves the updated toolkit with all its modules
from a single consistent snapshot. No cPanel upload is necessary for
ordinary toolkit updates. Only a change to the launcher's own routing or
download mechanism would require replacing the launcher.

The mutable main branch is trusted for this development preview. HTTPS
transport and archive checks do not replace cryptographic publisher
verification or protect against compromised GitHub/cPanel accounts.
Keep main protected and review changes before they are merged. Signed,
version-pinned releases are planned for stable distribution. For a pinned
offline build, use scripts/build.sh on a reviewed commit as described in
RELEASE.md.
