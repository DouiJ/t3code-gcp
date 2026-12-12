# t3code-gcp

[![CI](https://github.com/DouiJ/t3code-gcp/actions/workflows/ci.yml/badge.svg)](https://github.com/DouiJ/t3code-gcp/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![ShellCheck](https://img.shields.io/badge/shell-shellcheck%20clean-brightgreen.svg)](.github/workflows/ci.yml)

Run [T3 Code](https://github.com/pingdotgg/t3code) on a Google Compute Engine VM and drive your coding agents (Claude Code, Codex, Antigravity) from your phone, with your own computer switched off.

> **Disclaimer.** This is an unofficial community guide. It is not affiliated with or endorsed by T3 Code, Google, Anthropic, OpenAI or Tailscale. The `t3` commands come from the official T3 Code docs (`docs/user/remote-access.md`, `background-service.md`, `install.md` in the T3 Code repo), so re-check them there if something has changed. The scripts create billable cloud resources and run `sudo`; read them before running them. Prices are estimates from a published catalog and may change.

## Quick start

```bash
# 1. Create the VM (from Cloud Shell or any machine with gcloud signed in)
PROJECT_ID=<your-project-id> ./scripts/gcp-create-vm.sh

# 2. SSH in (IAP) and bootstrap it
gcloud compute ssh t3code-vm --zone us-central1-a --tunnel-through-iap
./scripts/setup-vm.sh

# 3. Sign in to your agents, then link the VM to your phone
claude; codex; agy
t3 up --no-lan && t3 connect
```

This is the short version. Follow the **[full walkthrough](docs/guide-walkthrough.md)** the first time: it covers billing, a budget alert, restricting SSH, signing in, adding your projects and testing from your phone.

## Contents

- [What you get](#what-you-get)
- [Turn the VM on and off](#turn-the-vm-on-and-off-to-save-money)
- [Sizing and cost](#sizing-and-cost)
- [Docs](#docs)
- [Contributing, security and license](#contributing-security-and-license)
- [Layout](#layout)
- [Rules of thumb](#rules-of-thumb)

## What you get

```
phone (T3 Code app) ──► T3 Connect (or Tailscale) ──► GCP VM (t3 service + agents + your repos)
```

- One cloud VM that holds your repos and runs `t3` as a systemd user service.
- Two ways to reach it from your phone: **T3 Connect** (managed, no networking setup) or **Tailscale** (private network).
- No inbound ports needed for phone access. SSH is restricted to Google's Identity-Aware Proxy.
- The VM has no GCP service account, plus a 4 GB swapfile so 8 GB of RAM holds up.

## Turn the VM on and off (to save money)

You pay for compute and the external IP only while the VM is running. The disk is billed even while it is stopped (about $5 a month for 50 GB). Files, installs and logins survive a stop.

| Where | How |
|---|---|
| **Google Cloud mobile app** (iOS, Android) | Open the app, go to Compute Engine, tap your VM, then **Start** or **Stop**. (Check that your app version has these buttons.) |
| **Website** | Open [console.cloud.google.com/compute/instances](https://console.cloud.google.com/compute/instances), tick your VM, then click **Start / Resume** or **Stop**. Works in a phone browser too. |
| **Command line** (laptop or Cloud Shell) | `gcloud compute instances stop t3code-vm --zone us-central1-a` and `... start ...` |

After **Start**, wait a minute or two. The T3 service starts at boot, and the phone app reconnects by itself. The T3 app cannot wake a stopped VM, so start it from Google Cloud first. **Stop it when you are done**: a budget alert only warns you, it does not stop spending.

## Sizing and cost

Prices below come from Google's Cloud Billing Catalog for `us-central1`, on-demand, US dollars, checked 2026-12-12. Prices change, so re-check the [pricing calculator](https://cloud.google.com/products/calculator) before relying on them. They exclude tax and any free-trial credit, which is applied on top.

| Component | Rate |
|---|---|
| E2 vCPU | $0.021812 per vCPU-hour |
| E2 RAM | $0.002924 per GB-hour |
| External IPv4 on a running VM | $0.005 per hour |
| `pd-balanced` disk (SSD-backed) | $0.10 per GB-month (`pd-ssd` $0.17, `pd-standard` $0.04) |

E2 machines get no sustained-use discount, and a stopped VM does not pay for compute or for its ephemeral IP.

**Totals, VM + 50 GB disk + external IP:**

| Machine | Hourly (compute) | 7 days, running 24/7 | 7 days, 8 h/day then stopped | 30.4 days, running 24/7 |
|---|---|---|---|---|
| `e2-standard-2` (2 vCPU, 8 GB) **default** | $0.067 | **~$13.25** | **~$5.18** | ~$57.60 |
| `e2-standard-4` (4 vCPU, 16 GB) | $0.134 | ~$24.51 | ~$8.94 | ~$106.50 |

- **Stopped VM:** only the disk bills, about **$5.00 a month** for 50 GB (about $1.15 a week). 100 GB would be $10 a month.
- **The $50 budget** in the guide is reached in about **3.8 weeks** of 24/7 use, or about **9.6 weeks** at 8 hours a day.
- Network egress, snapshots and API calls are small for this use and not included. Download-heavy work can add to egress.
- A free-trial credit pays these costs until it runs out or expires.

8 GB fits a couple of ordinary projects if you run one heavy job at a time. Resize to 16 GB if the VM starts swapping. The disk can be grown later but never shrunk. Local LLMs need a GPU VM and a different budget. See [docs/measured-usage.md](docs/measured-usage.md).

## Docs

- [docs/guide-walkthrough.md](docs/guide-walkthrough.md): the full walkthrough from zero to a working phone setup.
- [docs/setup.md](docs/setup.md): what the scripts do, defaults and day-to-day commands.
- [docs/projects-on-the-vm.md](docs/projects-on-the-vm.md): how to add projects: clone, install, register with T3, test an agent, plus remove and rename.
- [docs/connect-phone.md](docs/connect-phone.md): T3 Connect, Tailscale, pairing, environments.
- [docs/cost-and-safety.md](docs/cost-and-safety.md): budgets, SSH exposure, credentials, teardown.
- [docs/measured-usage.md](docs/measured-usage.md): how to measure your own workload, with example numbers.
- [docs/troubleshooting.md](docs/troubleshooting.md): common failures.

## Contributing, security and license

- Contributions are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md). Please never include secrets or identifying details.
- Found a security problem? Do not open a public issue. See [SECURITY.md](SECURITY.md).
- Please follow the [code of conduct](CODE_OF_CONDUCT.md).
- Released under the [MIT License](LICENSE).

## Layout

```
scripts/gcp-create-vm.sh   create the VM, disk and (no) firewall changes
scripts/setup-vm.sh        install Node, pnpm, git, gh, Tailscale, t3, agent CLIs, swap, SSH hardening
docs/                      guides
.github/                   CI, issue and pull request templates, link checker
```

## Rules of thumb

- Never run T3 Code as root.
- Treat pairing codes, sign-in links and tokens as passwords. Never paste them into issues or chats.
- Do not copy `.env` files or production credentials to the VM. Give it its own development credentials.
- Stop the VM when you are not using it. A budget alert only warns you.
