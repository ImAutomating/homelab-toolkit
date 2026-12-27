# Homelab Toolkit

**By Automating** · [Discord support](https://discord.gg/automating) · [Automating](https://automating.pw)

A modular, interactive Linux maintenance utility for homelabs and small servers. One command opens a maintenance menu, finds installed applications and helps you review package updates before applying them.

**Status: 0.1.0-alpha.3 — development preview.** Test on a disposable VM or snapshot-backed non-production system first. No production compatibility is claimed yet.

## Getting started

Review the [custom-domain launcher](cpanel/homelab.sh) and the source in this repository before running the development preview.

Once the launcher is deployed, use:

```bash
bash <(curl -fsSL https://automating.pw/homelab.sh) --dry-run
```

The permanent launcher fetches the public main branch from GitHub on each invocation with no GitHub credentials needed. Review the current source before using it with elevated privileges. For a more controlled workflow, clone a reviewed commit:

```bash
git clone https://github.com/ImAutomating/homelab-toolkit.git
cd homelab-toolkit
bash homelab.sh --dry-run
```

The menu can be used without root for read-only functions. Docker inventory may require appropriate daemon access. To apply updates, run the reviewed source with root privileges from a trusted, root-controlled checkout. Never execute a writable or untrusted checkout as root.

Build a standalone script (Bash and standard Linux tools only):

```bash
bash scripts/build.sh
(cd dist && sha256sum -c homelab.sha256)
bash dist/homelab --dry-run
```

After reviewing and verifying the bundle, install it as an ordinary root-owned command:

```bash
sudo install -o root -g root -m 0755 dist/homelab /usr/local/bin/homelab
homelab
```

Use `sudo homelab` when you intend to apply an update. The project does not require a daemon, agent, account or telemetry. CI packages the permanent launcher for a one-time deployment to cPanel; see [distribution and deployment](docs/DISTRIBUTION.md). Subsequent toolkit changes are delivered directly through GitHub.

## Menu

```text
HOMELAB TOOLKIT
By Automating | v0.1.0-alpha.3
────────────────────────────────────────
[1] Check available system updates
[2] Refresh package indexes
[3] Update system packages
[4] Detect and update applications
[5] Docker container inventory
[6] System health and diagnostics
[7] Maintenance logs
[8] Toolkit update information
[9] Toggle dry-run mode
[0] Exit
────────────────────────────────────────
```

## Commands

| Command | Behaviour |
|---|---|
| `homelab` | Interactive menu |
| `homelab check` | Simulate safe APT upgrades (cached indexes) |
| `sudo homelab refresh` | Refresh APT indexes (no package installation) |
| `homelab detect` | Discover known application signatures |
| `homelab update system --dry-run` | Preview system upgrades without refreshing indexes |
| `sudo homelab update system` | Check, refresh, simulate, confirm once, then upgrade |
| `homelab update app cloudflared --dry-run` | Preview a selected APT-managed app |
| `sudo homelab update app cloudflared` | Upgrade its detected installed package(s) |
| `homelab docker` | Read-only container inventory |
| `homelab health` | Disk, memory, uptime, failed units and reboot recommendation |
| `sudo homelab logs` | Private maintenance action/status logs |
| `homelab self-update` | Reviewed standalone bundle update instructions |
| `homelab version` | Installed version |

Dry-run does not refresh APT indexes, write maintenance logs or install packages. Its results depend on local cached metadata and may differ from a later real update. The OS and installed packages may change between planning and execution. Review the toolkit’s APT plan before confirming. APT may recalculate the plan if the host changes in the meantime.

## Compatibility

Detection supports standard installation paths, package names and Docker image signatures; it is best-effort. A detected application is not necessarily eligible for automatic updates.

| Platform/application | Alpha support |
|---|---|
| Ubuntu, Debian | Conservative APT upgrade and cached simulation |
| Proxmox VE | Host health only; APT changes blocked |
| Docker Engine, Compose plugin | Installed APT packages only; container inventory |
| Cloudflared, Nginx, Redis, Tailscale | Installed supported APT packages only |
| MariaDB / MySQL | Detection only for explicit application updates |
| Pterodactyl Panel / Wings | Detection only |
| Nextcloud AIO, Immich, Vaultwarden, Uptime Kuma, Zipline, Portainer | Detection only; use vendor-specific update procedures |

System-wide APT upgrades may still upgrade installed database and application packages managed by APT. Upgrading software can interrupt services even without a reboot. Make sure you have tested backups and a maintenance window.

## Safety

- No automatic dist-upgrade, package removals, OS release upgrade, reboot, cleanup or container replacement.
- System/application package installation requires root and one interactive confirmation after refresh and simulation; the default is cancel. Index-only refresh is explicit but does not prompt.
- APT update requires successful index refresh and simulation before installation.
- Following approval, APT assumes yes for the approved operation, preserves locally modified dpkg/ucf configuration, and uses a noninteractive debconf frontend. The needrestart hook lists outstanding service restarts rather than prompting for them. Other maintainer scripts may still restart services or request input; no blanket unattended-update mode is provided.
- Package operation exit status is recorded in private logs in `/var/log/homelab-toolkit`. APT's full output is not captured by these logs.
- Basic disk space and package consistency checks are not a substitute for backups.
- No automated rollback, backup, installed-binary self-updater or multi-host orchestration in this alpha. The custom-domain launcher fetches the current main snapshot each time.
- No telemetry; no secret/token storage.

## Development

```bash
bash tests/test.sh
bash tests/test-launcher.sh
bash scripts/build.sh
```

See [module development](docs/MODULES.md), [release workflow](docs/RELEASE.md) and the [roadmap](docs/ROADMAP.md).

Please report reproducible bugs in GitHub Issues (when available) or ask in [Discord](https://discord.gg/automating). Redact personal paths, URLs, secrets and server details.

MIT © 2026 Automating.
