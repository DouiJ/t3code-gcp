# Connect your phone

Commands below come from the T3 Code docs (`remote-access.md`, `background-service.md`). Pairing codes and URLs are passwords: never paste them into logs or chats.

## Option A: T3 Connect (recommended)

Managed relay, no router or firewall setup. Free accounts can link up to 3 host machines.

On the VM:

```bash
t3 up
```

`t3 up` installs the background service and prints a sign-in link. Open that link on any device (your phone works) and sign in. Then:

```bash
t3 status          # confirm the host is online
```

For scripts: `t3 up --connect --yes`. Do not add `--lan` unless you use Tailscale: it makes the service listen on every network interface instead of `127.0.0.1` only. If you ran it with `--lan`, switch back with `t3 up --no-lan`.

To add the VM without signing in on it: `t3 connect --for you@example.com`, then check with `t3 connect request status`.

Open the T3 Code app on your phone, sign in to the same account, and the VM appears as a host.

Availability note: T3 Connect has been described as a staged rollout. If it is not enabled for your account, use Option B.

## Option B: Tailscale

Private network; nothing is exposed publicly. The hosted web app (`app.t3.codes`) needs an HTTPS endpoint, which Tailscale HTTPS provides.

1. Create a tailnet with **MagicDNS** and **HTTPS certificates** enabled (Tailscale admin console, DNS page).
2. Install Tailscale on the phone and sign in to the same tailnet.
3. On the VM:
   ```bash
   sudo tailscale up
   sudo tailscale set --operator="$USER"     # already done by setup-vm.sh
   t3 up --lan                               # only for Tailscale: listens on all interfaces (check the upstream docs, as it may not be needed with `--tailscale`)
   t3 pair --tailscale                       # prints a pairing code / QR
   ```
4. In the phone app, add the environment using the pairing code or scan the QR.

Foreground alternative: `t3 serve --tailscale-serve` (use `--tailscale-serve-port` if 443 is taken). Remove the serve rule with `tailscale serve --https=443 --set-path=/ off`.

## Check the service PATH

A systemd user service does not read `~/.profile`, so it may not see tools that setup added to PATH. `setup-vm.sh` symlinks `claude` and `codex` into `/usr/local/bin` for this reason. After `t3 up`, confirm it works end to end:

1. Open the app on your phone, start a thread on a project, and ask the agent to run `pwd` and `node -v`.
2. If it reports a missing command, add `PATH=/usr/local/bin:/usr/bin:/bin:/home/<you>/.local/bin:/home/<you>/.npm-global/bin` to `~/.t3/service.env` and run `t3 service restart`. Verify the generated unit with `systemctl --user cat` on the T3 unit shown by `t3 service status`.

Tools such as `uv` live in `~/.local/bin`. Run project tools by absolute path (for example a venv's `python`) so they do not depend on PATH.

## Approving and revoking devices

```bash
t3 auth connect-device approve <code>
t3 auth connect-device revoke  <code>
```

"Require approval for new devices" can be set in the desktop app.

## Service management

```bash
t3 service status
t3 service restart
t3 service protect        # protect the service from the OOM killer, then restart
t3 service uninstall
```

Configuration lives in `~/.t3/service.env` as `KEY=VALUE` lines (for example `T3CODE_PORT=3773`). Run `t3 service restart` after editing, and `chmod 600 ~/.t3/service.env` if it holds secrets. Do not commit it.
