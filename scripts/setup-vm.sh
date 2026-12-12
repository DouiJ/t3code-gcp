#!/usr/bin/env bash
# Bootstrap an Ubuntu 24.04 VM for T3 Code. Run as your normal user (not root).
# Installs: build tools, GitHub CLI, a 4 GB swapfile, Node 24, pnpm (corepack), Tailscale, t3, Claude Code, Codex, Antigravity (agy).
# Safe to re-run.
#
# Overrides: NODE_MAJOR (default 24),
#            PNPM_VERSION (default 10; match your project's CI pin),
#            SWAP_GB (default 4; set 0 to skip).
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
  echo "Do not run this as root. T3 Code must not run as root." >&2
  exit 1
fi

NODE_MAJOR="${NODE_MAJOR:-24}"
PNPM_VERSION="${PNPM_VERSION:-10}"
SWAP_GB="${SWAP_GB:-4}"

# Avoid needrestart prompts and wait out the first-boot unattended-upgrades lock.
APT="sudo env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o DPkg::Lock::Timeout=300 -y"

echo "==> System packages"
$APT update
$APT install build-essential git curl ca-certificates unzip jq time

echo "==> GitHub CLI (gh)"
if ! command -v gh >/dev/null; then
  sudo mkdir -p -m 755 /etc/apt/keyrings
  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
  sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null
  $APT update
  $APT install gh
fi

echo "==> Swap (${SWAP_GB} GB) - GCE Ubuntu images have none, and 8 GB RAM is tight with several agents"
if [ "$SWAP_GB" -gt 0 ] && ! swapon --show | grep -q '/swapfile'; then
  sudo fallocate -l "${SWAP_GB}G" /swapfile
  sudo chmod 600 /swapfile
  sudo mkswap /swapfile >/dev/null
  sudo swapon /swapfile
  grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab >/dev/null
fi

echo "==> Node ${NODE_MAJOR}"
if ! command -v node >/dev/null || [ "$(node -p 'process.versions.node.split(".")[0]')" != "$NODE_MAJOR" ]; then
  curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | sudo bash -
  $APT install nodejs
fi
if command -v corepack >/dev/null; then
  sudo corepack enable
  corepack prepare "pnpm@${PNPM_VERSION}" --activate
else
  echo "corepack not found (removed in Node 25+). Installing pnpm with npm instead."
  sudo npm install -g "pnpm@${PNPM_VERSION}"
fi

echo "==> Tailscale"
if ! command -v tailscale >/dev/null; then
  curl -fsSL https://tailscale.com/install.sh | sh
fi
# Lets t3 use `tailscale serve` without sudo (needed for HTTPS on Linux). Requires the daemon to be up.
if ! sudo tailscale set --operator="$USER"; then
  echo "WARNING: could not set the Tailscale operator. Run 'sudo tailscale up' and then 'sudo tailscale set --operator=\$USER'." >&2
fi

echo "==> T3 Code (t3 CLI)"
if ! command -v t3 >/dev/null && [ ! -x "$HOME/.local/bin/t3" ]; then
  curl -fsSL https://t3.codes/install.sh | sh
fi
# shellcheck disable=SC2016  # the single quotes are intentional: $PATH must stay literal in ~/.profile
grep -q '.local/bin' "$HOME/.profile" || echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.profile"
export PATH="$HOME/.local/bin:$PATH"

echo "==> Agent CLIs"
mkdir -p "$HOME/.npm-global"
npm config set prefix "$HOME/.npm-global"
# shellcheck disable=SC2016  # intentional literal $PATH
grep -q '.npm-global/bin' "$HOME/.profile" || echo 'export PATH="$HOME/.npm-global/bin:$PATH"' >> "$HOME/.profile"
export PATH="$HOME/.npm-global/bin:$PATH"
npm install -g @anthropic-ai/claude-code @openai/codex

echo "==> Antigravity CLI (agy)"
if [ ! -x "$HOME/.local/bin/agy" ]; then
  curl -fsSL https://antigravity.google/cli/install.sh | bash || echo "WARNING: agy install failed; install it manually." >&2
fi

# A systemd user service does not read ~/.profile, so the T3 service may not see these PATH
# additions. Symlink the agent CLIs into /usr/local/bin so it can always find them.
for bin in claude codex; do
  if [ -x "$HOME/.npm-global/bin/$bin" ]; then
    sudo ln -sf "$HOME/.npm-global/bin/$bin" "/usr/local/bin/$bin"
  fi
done
[ -x "$HOME/.local/bin/agy" ] && sudo ln -sf "$HOME/.local/bin/agy" /usr/local/bin/agy

echo "==> SSH hardening (key-only, no root login) and private credential folders"
sudo tee /etc/ssh/sshd_config.d/10-hardening.conf >/dev/null <<'CONF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitEmptyPasswords no
X11Forwarding no
MaxAuthTries 3
LoginGraceTime 30
ClientAliveInterval 300
ClientAliveCountMax 2
CONF
if sudo sshd -t; then sudo systemctl reload ssh || sudo systemctl restart ssh.socket || true; else echo "WARNING: sshd config invalid; removing hardening file" >&2; sudo rm -f /etc/ssh/sshd_config.d/10-hardening.conf; fi
# Only folders that already exist can be changed. Re-run this script after signing in to the agents.
for d in "$HOME/.claude" "$HOME/.codex" "$HOME/.gemini" "$HOME/.config/gh" "$HOME/.t3"; do
  if [ -d "$d" ]; then chmod 700 "$d"; fi
done

echo "==> Keep the user service alive after logout"
sudo loginctl enable-linger "$(id -un)"

mkdir -p "$HOME/work"

cat <<'EOF'

Bootstrap complete. Open a new shell (or `source ~/.profile`), then:

  1. Sign in to agents:        claude     codex     agy
  2. Join the tailnet:         sudo tailscale up        (optional, for Tailscale access)
  3. Sign in to GitHub:        gh auth login --web --git-protocol https && gh auth setup-git
  3b. Clone projects:          cd ~/work && git clone <repo-url>
  4. Start T3 as a service:    t3 up --no-lan  (see docs/connect-phone.md; --lan only if you use Tailscale)
  5. Verify the service can launch an agent from the phone (docs/connect-phone.md, "Check the service PATH").
EOF
