# Cost and safety

## Budget alert

In the GCP console: Billing → Budgets & alerts → Create budget. Set it to about $50 with alerts at 50%, 90% and 100%.

**Credits caveat:** by default a budget subtracts credits from cost, so on a free trial the net spend can stay near $0 and the alerts may never fire. Untick the credits option, or use `--credit-types-treatment=exclude-all-credits` in gcloud, so the budget tracks gross spend. Confirm in the Billing console.

Alerts do not stop spending; they only notify. Stop the VM yourself.

```bash
gcloud billing budgets create --billing-account=<ID> \
  --display-name="t3code" --budget-amount=50USD \
  --credit-types-treatment=exclude-all-credits \
  --threshold-rule=percent=0.5 --threshold-rule=percent=0.9 --threshold-rule=percent=1.0
```

## What costs money

| Item | Rate (us-central1, checked 2026-12-12) | Billed while the VM is stopped? |
|---|---|---|
| vCPU (E2) | $0.021812 per vCPU-hour | No |
| RAM (E2) | $0.002924 per GB-hour | No |
| External IPv4 on a running VM | $0.005 per hour | No (an ephemeral IP is released when the VM stops) |
| Boot disk, `pd-balanced` | $0.10 per GB-month | **Yes** |
| Network egress | small for this use | n/a |

`e2-standard-2` with a 50 GB disk is about **$13.25 per week** running 24/7 and about **$5.18 per week** at 8 hours a day. Totals and the budget math are in the [README](../README.md#sizing-and-cost). Re-check prices in the pricing calculator, and note that free-trial credit usually expires after about 90 days.

## Network exposure

Be accurate about what is open:

- The VM has an ephemeral external IPv4 address.
- The default network's `default-allow-ssh` rule allows port 22 from anywhere.
- `gcp-create-vm.sh` adds no rules, and T3 Connect and Tailscale are outbound connections, so nothing else needs to be open.

Reduce exposure by allowing SSH only through Identity-Aware Proxy:

```bash
# 1. add the IAP rule
gcloud compute firewall-rules create allow-ssh-iap \
  --network default --direction INGRESS --allow tcp:22 \
  --source-ranges 35.235.240.0/20
# 2. prove it works BEFORE deleting anything (this must print IAP-OK)
gcloud compute ssh t3code-vm --zone us-central1-a --tunnel-through-iap --command "echo IAP-OK"
# 3. only if step 2 printed IAP-OK:
gcloud compute firewall-rules delete default-allow-ssh default-allow-rdp
```

IAP also needs your account to have the IAP-secured Tunnel User role. Once Tailscale works, you can also delete the SSH rules entirely and use Tailscale SSH (`sudo tailscale up --ssh`) or plain SSH over the tailnet. Test that before deleting the IAP rule, so you always keep one working way in.

## Hardening applied (and what was left alone)

GCP secures its data centres and hypervisor. **Everything inside the VM is yours to secure**, and it is not automatic. What this setup does:

| Measure | Why |
|---|---|
| No inbound ports for phone access; SSH only through IAP (see above) | The internet cannot reach port 22 at all |
| No service account, no scopes | Code on the VM cannot fetch GCP tokens |
| Key-only SSH, no root login, no X11, 3 auth attempts, 30 s grace (`setup-vm.sh`) | Shrinks the SSH attack surface |
| `t3 up --no-lan` so the T3 service listens on `127.0.0.1` only | With `--lan` it listens on every interface and is reachable by other machines in the same VPC |
| Credential folders (`~/.claude`, `~/.codex`, `~/.gemini`, `~/.config/gh`, `~/.t3`) set to `700` (re-run `setup-vm.sh`, or `chmod 700` them, **after** you sign in, because the script only changes folders that already exist) | Other local users cannot read tokens |
| Ubuntu unattended security updates (on by default on the image) | Patches land automatically |
| vTPM and integrity monitoring (on by default for this image) | Boot-time tamper detection |

**Deliberately not added:**
- **fail2ban.** With SSH reachable only through IAP, nobody on the internet can fail a login to ban, and all attempts would appear to come from Google's proxy range, so it would only risk banning IAP itself.
- **A host firewall (ufw).** The VPC firewall already allows only IAP and internal traffic. A second layer adds lockout risk for little gain.
- **Anything that restricts the agents.** No sandboxing, egress filtering, sudo removal or permission prompts were added, so agents work as they would on your own machine. The tradeoff is on you: **an agent can read any credential on the VM, use your GitHub token and reach the internet.** Keep the VM free of secrets you would not hand to an agent.

**Optional extras if you want more:**
- Turn on **Secure Boot** (stop the VM, then `gcloud compute instances update t3code-vm --zone <zone> --shielded-secure-boot`).
- Turn on **Require approval for new devices** in T3's sharing settings, so a new phone or browser needs your approval.
- Switch SSH to **OS Login** (IAM-managed SSH keys) instead of metadata keys. Do this deliberately, because it changes who can sign in.
- Use a **read-only deploy key** instead of `gh auth login`, so a leaked or misused token cannot push.
- Review and rotate: revoke the agent and GitHub sessions when you are done (see the teardown checklist).

## VM identity and sudo

- The VM is created with **no service account and no scopes**, so processes on it cannot fetch GCP tokens from the metadata server. If you later need GCP APIs from the VM, create a dedicated service account with the minimum roles instead of the default Editor account.
- The `gcloud compute ssh` user has passwordless `sudo`. "Not root" therefore limits mistakes, not a determined or compromised agent. Treat anything running on the VM as able to administer it.

## Hard cost cap (optional)

A blunt guard against forgetting the VM is on. It is a fixed timer, **not** an idle detector: it stops the VM 10 hours after every boot, mid-task if need be, and the timer restarts on each reboot. Install it in root's crontab (`sudo crontab -e`):

```cron
@reboot sleep 35700 && /usr/sbin/shutdown -h +5 "Cost cap: shutting down in 5 minutes"
```

Shutting down from inside leaves the VM in `TERMINATED`, the same as `gcloud compute instances stop`. A scheduled stop through a Compute Engine instance schedule is the cleaner option if you want fixed daily hours; it needs a resource policy and extra IAM, so it is not scripted here.

## Secrets and credentials

- Never copy `.env` files, production credentials or personal tokens to the VM. Create dev-only credentials.
- The Claude, Codex and Antigravity logins live in plain text under `~/.claude`, `~/.codex` and `~/.gemini`, and disk snapshots copy them. `gh auth login` stores a token under `~/.config/gh`. Treat the disk and any snapshot as sensitive.
- Pairing codes and T3 Connect links are passwords.
- Prefer a repo-scoped deploy key per repository (the repo owner has to add it). Any credential with write access also lets an agent push, even if a project's rules say agents must not. That rule depends on the agent following it, not on the credentials; use read-only deploy keys if you do not want pushes from the VM.
- Never run T3 Code as root.

## Databases

Do not point test suites at a shared or production database from the VM. Honour any restrictions a project puts on its database, and let database-backed suites skip rather than pointing them at a real database. If you later provision a throwaway Postgres on the VM, use credentials that exist only there.

## Backups

The boot disk is the only copy of uncommitted work. Commit and push before stopping the VM for a long time, or take a snapshot:

```bash
gcloud compute disks snapshot t3code-vm --zone us-central1-a --snapshot-names=t3code-$(date +%F)
```

## End-of-week teardown checklist

- [ ] Commit and push any work you want to keep.
- [ ] Sign out of Claude and Codex on the VM, and revoke those sessions in their account settings.
- [ ] Run `gh auth logout`, and remove the VM's deploy keys or tokens from GitHub.
- [ ] Remove the VM from T3 Connect (`t3 connect unlink`) and from your tailnet (Tailscale admin console).
- [ ] Delete snapshots, then the VM and its disk:
  ```bash
  gcloud compute instances delete t3code-vm --zone us-central1-a
  ```
- [ ] Delete the budget if you no longer need it.
