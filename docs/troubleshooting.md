# Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `t3: command not found` | `~/.local/bin` not on PATH | `source ~/.profile` or open a new shell |
| `claude` / `codex` not found | npm prefix not on PATH | Ensure `~/.npm-global/bin` is in PATH (`setup-vm.sh` adds it to `~/.profile`) |
| Service stops after you log out | systemd lingering is off | `sudo loginctl enable-linger "$(id -un)"`, then `t3 service restart` |
| Setup refuses to run | Running as root | Run as your normal user |
| "server is already running" | Another `t3` is active | Use `t3 pair`, or pass a separate `--base-dir` |
| Phone cannot reach the VM | VM stopped, or service down | `gcloud compute instances start ...`, then `t3 service status` |
| Tailscale HTTPS fails | MagicDNS/HTTPS certs not enabled, or no operator permission | Enable both in the Tailscale admin console; `sudo tailscale set --operator="$USER"` |
| Agent killed mid-task, VM sluggish (check `free -h`, swap should show 4 GB) | Out of memory | Run one heavy job at a time, resize to `e2-standard-4` (16 GB) with `gcloud compute instances set-machine-type` (VM must be stopped), or `t3 service protect` then `t3 service restart` |
| Browser features fail on Ubuntu 24.04 | Browser sandbox not set up | `sudo t3 browser setup` |
| Disk full | Caches, `node_modules`, old database | `pnpm store prune`, `t3 doctor` (large databases can take over an hour) |
| Phone shows the long hostname instead of the name set with `t3 environment name` | The phone keeps its own label for the host | Rename it on the phone: Settings → Environments → the host's menu → Rename |
| VM not in the phone's environment list | Phone signed in to a different T3 account, or host switched off | Sign in to the same account; check Settings → Environments and Details; `t3 service restart` on the VM |
| `t3 pair` link does not work from the phone | It points at the VM's internal address | Use T3 Connect, or Tailscale with `t3 pair --tailscale` |
| `agy` installed and signed in but not offered in T3 | Provider not configured on this host | Enable Antigravity from the app's provider settings; see [projects-on-the-vm.md](projects-on-the-vm.md) |
| `gcloud compute ssh` sends an empty script on Windows | stdin is not forwarded | Send the script as base64 in `--command`, or use Cloud Shell |
| `gcloud` not found right after installing | Open terminals keep the old PATH | Open a new terminal |
| SSH stops working after deleting the SSH firewall rule | IAP rule missing or untested | Add `allow-ssh-iap` and connect with `--tunnel-through-iap` |
| T3 Connect unavailable | Rollout not enabled for your account | Use Tailscale ([connect-phone.md](connect-phone.md)) |

## Useful checks

```bash
t3 status
t3 service status
free -h && df -h /
tailscale status
```

## Still stuck

Read the official docs in the T3 Code repo (`docs/user/`) and open an issue there. Do not paste pairing codes or tokens into issues.
