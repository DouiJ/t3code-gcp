# Run T3 Code on a Google Cloud VM and control it from your phone

A general, step-by-step guide that anyone can follow. It contains no personal project names, IDs or accounts. Replace anything in `<angle brackets>`.

**What you end up with:** a small cloud computer that holds your code and runs your coding agents. You open the T3 Code app on your phone, pick a project, and work, with your own laptop switched off.

**Time:** about 45–60 minutes the first time. **Cost:** about $13 for a week with an 8 GB VM left on 24/7, or about $5 a week if you run it 8 hours a day and stop it otherwise. That includes the 50 GB disk and the external IP. A stopped VM costs only the disk, about $5 a month. These come from Google's published prices for `us-central1` checked on 2026-12-12; see the README for the breakdown. New Google Cloud accounts usually get free-trial credit that covers this.

## 1. Before you start

You need:
- A Google account, and a Google Cloud account with billing enabled. The free trial asks for a card but does not charge it unless you upgrade to paid billing.
- A **T3 Code** account and the T3 Code app on your phone.
- Your agent accounts (for example Anthropic for Claude Code, OpenAI for Codex, Google for Antigravity).
- Your code in a Git host such as GitHub. Uncommitted work on your own computer will not be on the VM.

## 2. Pick where you will run commands

You need one place with the `gcloud` command-line tool.

**A. Google Cloud Shell (easiest, no install).** In the Google Cloud console, click the terminal icon at the top right. It is a browser terminal with `gcloud` installed and signed in, and it works on a phone.

**B. Install the Google Cloud CLI on your computer.** Use Google's official installer for your system. On Windows, `winget` is not always available; download the installer from Google and check it is signed by Google LLC before running it. Open a **new** terminal afterwards, because windows that were already open do not see the new PATH. Then run `gcloud auth login` and sign in through the browser.

Check: `gcloud --version`, then `gcloud auth list`.

## 3. Choose a project and check billing

```bash
gcloud projects list
gcloud billing accounts list
gcloud billing projects describe <PROJECT_ID>     # look for: billingEnabled: true
gcloud config set project <PROJECT_ID>
```

Use a project where `billingEnabled` is `true`. A VM cannot be created without billing.

## 4. Set a budget alert first

```bash
gcloud services enable billingbudgets.googleapis.com cloudbilling.googleapis.com
gcloud billing budgets create --billing-account=<BILLING_ACCOUNT_ID> \
  --display-name="t3code-budget" --budget-amount=50USD \
  --filter-projects="projects/<PROJECT_ID>" \
  --credit-types-treatment=exclude-all-credits \
  --threshold-rule=percent=0.5 --threshold-rule=percent=0.9 --threshold-rule=percent=1.0
```

- **A budget only sends alerts. It cannot stop spending.** You must stop the VM yourself.
- `exclude-all-credits` does **not** stop you from using your free credit. It makes the alert count gross usage, so you are warned at $25 of use even though the credit pays for it. Without it, a trial account's net spend stays near $0 and the alerts may never fire.

## 5. Create the VM

```bash
gcloud services enable compute.googleapis.com
gcloud compute instances create t3code-vm \
  --zone us-central1-a \
  --machine-type e2-standard-2 \
  --image-family ubuntu-2404-lts-amd64 --image-project ubuntu-os-cloud \
  --boot-disk-size 50GB --boot-disk-type pd-balanced \
  --no-service-account --no-scopes
```

- `e2-standard-2` is 2 vCPUs and 8 GB RAM. Resize to `e2-standard-4` (16 GB) if it feels slow.
- `pd-balanced` is an SSD-backed disk. `pd-standard` is HDD (slow); `pd-ssd` is faster and costs more. You can grow a disk later but never shrink it.
- `--no-service-account --no-scopes` means code on the VM, including agents, cannot get Google Cloud credentials from the VM's metadata server.
- A warning that the disk is larger than the image is normal; Ubuntu grows the filesystem itself.

## 6. Restrict SSH

By default, GCP's default network lets anyone on the internet try port 22, and also port 3389 (RDP, useless on Linux). Allow SSH only through Google's Identity-Aware Proxy (IAP), and **test it before deleting the open rule**:

```bash
gcloud services enable iap.googleapis.com
gcloud compute firewall-rules create allow-ssh-iap --network default --direction INGRESS \
  --allow tcp:22 --source-ranges 35.235.240.0/20
gcloud compute ssh t3code-vm --zone us-central1-a --tunnel-through-iap --command "echo IAP-OK"
# only if that printed IAP-OK:
gcloud compute firewall-rules delete default-allow-ssh default-allow-rdp
```

From now on, add `--tunnel-through-iap` to every `gcloud compute ssh`. The browser **SSH** button in the console also still works.

## 7. Connect and bootstrap

```bash
gcloud compute ssh t3code-vm --zone us-central1-a --tunnel-through-iap
```

The first time, gcloud creates an SSH key for you. On the VM, run the setup script from this repo (clone the repo, or send the script as described in [setup.md](setup.md) if you are on Windows):

```bash
./scripts/setup-vm.sh
```

It installs Node 24, pnpm, Tailscale, the `t3` command, Claude Code, Codex and the Antigravity CLI `agy`, adds a 4 GB swapfile (GCP Ubuntu images have none), and enables systemd lingering so the service survives logout. It refuses to run as root, because T3 Code must not run as root. It takes about 3–4 minutes.

**Windows gotcha:** `gcloud compute ssh` on Windows does not forward piped input, so `ssh ... < script.sh` sends an empty file, and `gcloud compute scp` can fail on `~` paths. Send the script as base64 inside the command (see [setup.md](setup.md)), or do this step from Cloud Shell.

Verify:

```bash
node -v && pnpm -v && t3 --version && claude --version && codex --version && agy --version && swapon --show
```

## 8. Sign in to your agents and GitHub on the VM

These logins are interactive and personal; nobody else can do them for you.

```bash
claude        # follow the login prompt
codex         # follow the login prompt
agy           # choose "Google OAuth"; open the printed URL on any device and paste the code back
gh auth login --web --git-protocol https   # prints a one-time code; enter it at github.com/login/device
gh auth setup-git
```

Codex's browser login uses a localhost callback that a headless VM cannot complete, so use a device-code login if offered, or forward the port with `ssh -L`. `setup-vm.sh` installs `gh` from GitHub's official apt repository.

**Tradeoff:** `gh auth login` gives every agent on the VM your GitHub access, including pushes. A narrower option is a read-only deploy key per repo, which the repo owner must add.

## 9. Put your projects on the VM and register them

```bash
mkdir -p ~/work && cd ~/work
git clone <your-repo-url>
t3 project add --title "My project" ~/work/<your-repo>
```

Install each project's dependencies as the project documents. Details, Python and Node specifics, and branch pitfalls are in [projects-on-the-vm.md](projects-on-the-vm.md).

Never copy `.env` files, production credentials or personal tokens to the VM. Create development-only credentials. If a project has rules about private data or secrets, those rules apply on the VM too, and if a repo belongs to someone else, ask them first.

## 10. Test an agent from the VM before touching your phone

```bash
t3 thread start --provider claudeAgent --model claude-haiku-5-5 --option effort=low --wait \
  ~/work/<your-repo> "Read-only connectivity test. Run exactly: pwd, node -v. Reply with only their output. Do not edit anything."
```

If it replies with the folder path and the Node version, the service, PATH and agent login all work. This is much faster to debug than starting from the phone.

## 11. Connect your phone

### Option A: T3 Connect (easiest)

On the VM:

```bash
t3 up            # installs and starts the background service
t3 connect       # prints a sign-in link and code
```

Open the printed link on any device, sign in to your **T3 account**, and approve it. Check with `t3 status` (it should say `T3 Connect on`). Give the machine a short name, because its default name is the long internal hostname:

```bash
t3 environment name "GCP VM"
```

On your **phone**, sign in to the **same T3 Connect account**. Every environment on the account is added automatically. Manage them under **Settings → Environments**: switch a host on, rename it, or open **Details** for diagnostics. A removed environment stays removed on that device until you add it again or sign out. The phone keeps its own saved label for a host, so a host renamed with `t3 environment name` can keep showing its original long hostname there. That is normal. Rename it on the phone instead: **Settings → Environments →** the host's menu **→ Rename**. Free accounts can link up to 3 host machines.

### Option B: Tailscale (private network, no relay)

1. Create a Tailscale account and enable **MagicDNS** and **HTTPS certificates** in its admin console.
2. Install Tailscale on your phone and sign in.
3. On the VM: `sudo tailscale up`, then `t3 up --lan` (listens on all interfaces, so use it only for Tailscale), then `t3 pair --tailscale`.
4. In the T3 app, add the environment with the pairing code or QR.

A plain `t3 pair` code points at the VM's **internal** address, which a phone on the internet cannot reach. It only helps on the same network or tailnet. Treat pairing codes and sign-in links like passwords.

### Check it from the phone

Open the VM's project, start a thread, and ask the agent to run `pwd` and `node -v`. If a command is missing, the service has a different PATH from your shell: see [connect-phone.md](connect-phone.md).

## 12. Enable the other agents in the app

T3 only offers providers that are configured on that host. A fresh host has Claude and Codex but may not list Antigravity even though `agy` is installed and signed in. Enable it from the app (Settings → Providers or similar, with the VM selected). Editing T3's `settings.json` by hand did not work. A usage limit on the agent's side is a separate matter.

## 13. Turn the VM on and off from your phone

You pay for compute and the external IP only while the VM runs. The disk (about $5 a month for 50 GB) is billed even when stopped.

- **Google Cloud mobile app (iOS and Android):** lists your Compute Engine VMs with Start and Stop. Confirm once you install it.
- **Console in a phone browser:** Compute Engine → VM instances → Start or Stop.
- **Cloud Shell:** `gcloud compute instances start t3code-vm --zone us-central1-a` (or `stop`).

The T3 service starts at boot, so after Start the phone app reconnects in a minute or two. The T3 app cannot wake a stopped VM.

## 14. Safety checklist

- Stop the VM when idle. A budget alert only warns you.
- SSH is IAP-only (step 6), key-only, no root login (`setup-vm.sh`), and the T3 service listens on localhost only unless you used `--lan`. fail2ban and a host firewall are deliberately not added; see [cost-and-safety.md](cost-and-safety.md#hardening-applied-and-what-was-left-alone). The default SSH user has passwordless `sudo`, so "not root" limits mistakes, not a determined or compromised agent.
- The VM has no service account, so agents cannot get GCP tokens from it.
- Agent logins sit in plain text under `~/.claude`, `~/.codex` and `~/.gemini`, and disk snapshots copy them.
- Do not put private or gated data on the VM without the owner's agreement.
- See [cost-and-safety.md](cost-and-safety.md).

## 15. When you are done

- Commit and push anything you want to keep.
- Sign out of the agents and revoke those sessions in their account settings.
- Run `gh auth logout`, and remove any deploy keys or tokens from GitHub.
- Remove the VM from T3 Connect (`t3 connect unlink`) and from your tailnet.
- Delete snapshots, then the VM and its disk: `gcloud compute instances delete t3code-vm --zone us-central1-a`.

## What was verified, and what was not

Verified on a real run: installing the Google Cloud CLI, creating the budget, the VM, the IAP-only firewall change, the bootstrap, GitHub login on the VM, cloning, a Claude thread and a Codex thread started on the VM with `t3 thread start`, projects registered with `t3 project add`, and the T3 Connect tunnel being up with the phone showing the host as connected.

Not verified: the Google Cloud mobile app's start/stop buttons, the exact menu names in the phone app, enabling Antigravity from the app, and the cost figures (estimates only).

## Related pages

[setup.md](setup.md) · [projects-on-the-vm.md](projects-on-the-vm.md) · [connect-phone.md](connect-phone.md) · [cost-and-safety.md](cost-and-safety.md) · [troubleshooting.md](troubleshooting.md) · [measured-usage.md](measured-usage.md)
