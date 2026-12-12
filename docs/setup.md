# Setup reference

The ordered walkthrough is in [guide-walkthrough.md](guide-walkthrough.md). This page is the reference for the scripts, the defaults and daily use.

## Prerequisites

- A GCP project with billing enabled (free-trial credit counts).
- `gcloud` installed and signed in (`gcloud auth login`), or use Cloud Shell.
- A T3 Code account if you plan to use T3 Connect (free accounts link up to 3 host machines).
- Accounts for the agents you use (for example Anthropic for Claude Code, OpenAI for Codex, Google for Antigravity).

## `scripts/gcp-create-vm.sh`

```bash
PROJECT_ID=<your-project-id> ./scripts/gcp-create-vm.sh
```

Defaults: `e2-standard-2` (8 GB), 50 GB `pd-balanced` (SSD-backed), Ubuntu 24.04, zone `us-central1-a`, **no service account and no scopes**. Override with `MACHINE`, `DISK_GB`, `ZONE`, `NAME`.

The script adds no firewall rules. The VM still has an external IP and, on the default network, an SSH rule open to the internet. Restrict that: see [cost-and-safety.md](cost-and-safety.md#network-exposure). Phone access uses outbound connections only.

## `scripts/setup-vm.sh`

Run it on the VM as your normal user, never root.

```bash
./scripts/setup-vm.sh
```

It installs, in order:
- build tools, git, curl, jq, `time`, and the GitHub CLI `gh` (from GitHub's apt repository);
- a **4 GB swapfile** (GCP Ubuntu images have none; set `SWAP_GB=0` to skip);
- **Node 24** from NodeSource (`NODE_MAJOR` overrides) and **pnpm** via corepack (`PNPM_VERSION`, default 10);
- **Tailscale**, and sets you as its operator;
- the **`t3` CLI** (`curl -fsSL https://t3.codes/install.sh | sh`, installs to `~/.local/bin`);
- **Claude Code** and **Codex** (npm, into `~/.npm-global`) and the **Antigravity CLI** `agy` (into `~/.local/bin`);
- symlinks for `claude`, `codex` and `agy` into `/usr/local/bin`, because a systemd user service does not read `~/.profile`;
- systemd **lingering**, so the T3 service survives logout.

It is safe to re-run. It takes about 3–4 minutes.

**Read what you run.** The script downloads and runs vendor install scripts straight from their websites (NodeSource, Tailscale, T3 Code, Antigravity, `uv`). That is how those tools document installing, but it means you are trusting those sites. Open the URLs in a browser first if you want to review them.

### Sending the script to the VM from Windows

`gcloud compute ssh` on Windows does not forward piped stdin, so `ssh ... < script.sh` sends an empty file, and `gcloud compute scp` can fail on `~` paths. Send the script inside the command as base64:

```bash
B64=$(base64 -w0 scripts/setup-vm.sh)
gcloud compute ssh t3code-vm --zone us-central1-a --tunnel-through-iap \
  --command "echo $B64 | base64 -d > setup-vm.sh && chmod +x setup-vm.sh && (nohup bash setup-vm.sh > setup.log 2>&1 &)"
```

Then watch `setup.log` with another `gcloud compute ssh ... --command "tail -5 setup.log"`. Cloud Shell does not have this limitation.

## Sign in to your agents

Run these interactively on the VM, one at a time:

```bash
claude      # follow the login prompt
codex       # follow the login prompt
agy         # choose "Google OAuth"; it prints a URL, sign in on any device, paste the code back
gh auth login --web --git-protocol https     # prints a one-time code; enter it at github.com/login/device
gh auth setup-git
```

Codex's browser login uses a localhost callback that a headless VM cannot complete. Use a device-code login if offered, or forward the port with `ssh -L`.

## Projects and phone

- Clone and register projects: [projects-on-the-vm.md](projects-on-the-vm.md).
- Link the VM to your phone: [connect-phone.md](connect-phone.md).

## Daily use

```bash
gcloud compute instances start t3code-vm --zone us-central1-a      # morning
gcloud compute instances stop  t3code-vm --zone us-central1-a      # when done
```

You can also do this from the Google Cloud mobile app, or from [console.cloud.google.com/compute/instances](https://console.cloud.google.com/compute/instances) in a phone browser (tick the VM, then Start or Stop). The T3 service starts at boot, so after a start the phone app reconnects on its own within a minute or two. The T3 app cannot wake a stopped VM.

Connect to the VM (SSH is IAP-only once you have restricted it):

```bash
gcloud compute ssh t3code-vm --zone us-central1-a --tunnel-through-iap
```

## Updating

```bash
t3 update
t3 service restart
```
