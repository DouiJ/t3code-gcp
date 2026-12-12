# Projects on the VM

How to get your own repositories onto the VM, register them with T3 Code, and prove an agent can work in them. Replace anything in `<angle brackets>`.

## Quick checklist: add a project

1. **Connect to the VM** (a terminal on your computer, Cloud Shell, or the browser SSH button): `gcloud compute ssh t3code-vm --zone us-central1-a --tunnel-through-iap`
2. **Get the code:** `cd ~/work && git clone <repo-url>`. For a brand-new project instead: `mkdir ~/work/<name> && cd ~/work/<name> && git init`.
3. **Install dependencies** the way the project documents (see below).
4. **Register it with T3:** `t3 project add --title "My project" ~/work/<name>`
5. **Test an agent in it** (see "Prove it works from the VM" below).
6. **Open it on your phone:** in the T3 app, choose the VM, open the project, and start a thread. Menu names differ between app versions, and starting a thread on a remote host from the phone was not tested end to end here, so if you do not see the project, pull to refresh and check Settings → Environments.

Manage registered projects from the VM:

```bash
t3 project rename <project-id> "New title"     # ids are printed by `t3 project add`
t3 project remove <project-id>                 # removes it from T3 only; the folder stays on disk
t3 thread list ~/work/<name>                   # threads in a project, newest first
```

Check each command's flags with `--help` (for example `t3 project add --help`), since they can change between T3 versions.

## Rules that carry over

- **Read each project's own agent rules first** (`AGENTS.md`, `CLAUDE.md`, a contributing guide). They apply on the VM exactly as they do elsewhere, including off-limits paths and "no commits by agents" rules.
- **Never copy `.env` files, production credentials or personal tokens to the VM.** If a project needs a database or API key to run something, create development-only credentials that exist only there. If you only need to type-check or run unit tests, a placeholder value set in the shell for one command is often enough, which is what many CI setups do. Do not create or edit `.env` files unless the project says to.
- **Private or gated data stays off the VM** unless its owner agrees. Git-ignored data folders do not arrive with a clone, which is usually what you want.
- If a repo belongs to someone else, ask them before putting it on a cloud VM. T3 Connect also passes agent traffic through T3's relay; use Tailscale instead if that is a concern.

## Credentials for cloning

The simplest option is GitHub CLI with a device-code login on the VM:

```bash
gh auth login --web --git-protocol https     # note the one-time code, enter it at github.com/login/device
gh auth setup-git
```

**Tradeoff:** this gives every agent on the VM your GitHub access, including write access to every repo that account can reach. A narrower option is a **deploy key per repository** (the repo owner adds it; use a read-only key if you do not want pushes from the VM). A fine-grained token usually cannot reach a repo owned by a different personal account.

## Clone and install

```bash
mkdir -p ~/work && cd ~/work
git clone <repo-url>
```

Install dependencies the way the project documents:

- **Node projects:** `pnpm install --frozen-lockfile` (pnpm 10 is installed by `setup-vm.sh`; check the project's CI for its pin).
- **Python projects:** Ubuntu 24.04 ships Python 3.12 and has no `python` command. Use [`uv`](https://docs.astral.sh/uv/) for a newer interpreter and a venv:
  ```bash
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
  uv python install 3.14
  uv venv --python 3.14 .venv && uv pip install --python .venv/bin/python -r requirements.txt
  ```
  Run tools by absolute path (`.venv/bin/python -m pytest`) so agent shells do not depend on an activated venv. Do not install `python-is-python3`.

**Check out the right branch.** A fresh clone lands on the default branch, which may be behind the branch you actually work on. Compare `git branch -vv` on your computer with the VM before trusting test counts.

## Register projects with T3

T3 projects live on the host. Add each folder to the VM's server:

```bash
t3 project add --title "My project" ~/work/<repo>
```

An "active project already exists" error just means it is already registered. Registered projects then appear under the VM in the app on your phone.

## Prove it works from the VM (no phone needed)

Start a read-only thread and wait for the reply. This checks the service, PATH and agent login in one step:

```bash
t3 thread start --provider claudeAgent --model claude-haiku-5-5 --option effort=low --wait \
  ~/work/<repo> "Read-only connectivity test. Run exactly: pwd, node -v. Reply with only their output. Do not edit anything."
```

Substitute `--provider codex --model <codex-model> --option reasoningEffort=low` to test Codex. List valid model slugs in the T3 app, or in `~/.t3/userdata/model-manifest.json`. If the reply shows the folder path and the Node version, the agent can run commands through the service. If it says a command is missing, see the PATH section in [connect-phone.md](connect-phone.md).

## Antigravity (`agy`)

`agy` can be installed and signed in on the VM and still not show up in T3. T3 only offers providers that are configured on that host, and the VM's `~/.t3/userdata/settings.json` starts with just Claude and Codex. Enable Antigravity from the app (Settings → Providers or similar, with the VM selected). Hand-editing `settings.json` with a minimal entry was tried and T3 still reported the provider as disabled, so do not rely on it. A usage limit on the Google side is a separate matter and does not stop the provider from being listed.

## Checks and measurements

Run each project's own checks on the VM and note the time and memory: [measured-usage.md](measured-usage.md). Some tests assume a case-insensitive filesystem or Windows paths, so a single platform-related failure on Linux is possible. Report it to the project owner instead of weakening the test.
