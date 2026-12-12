# Measured usage

Example numbers from one real run, plus how to measure your own workload. Your projects will differ, so treat these as a baseline, not a guarantee.

## Example results on the VM

Ubuntu 24.04, `e2-standard-2` (2 vCPU, 8 GB), measured once each with `/usr/bin/time`. Peak is the **largest single process**, not the sum.

| Task | Wall time | Peak RAM (one process) | Exit |
|---|---|---|---|
| TypeScript front-end type-check | 38.5 s | ~1.16 GB | 0 |
| TypeScript back-end type-check (`tsc`, placeholder DB URL) | 17.3 s | ~0.68 GB | 0 |
| Node unit tests (`node --test`, concurrency 1) | 181 s | ~0.59 GB | 0 |
| Python test suite, small (510 tests) | 67 s | ~0.46 GB | 0 |
| Python test suite, larger (1,150 tests) | 233 s | ~0.49 GB | one failure caused by Linux case-sensitive paths |

At idle, with the T3 service, Tailscale and three agent CLIs installed but not working, `free -h` showed about 1 GB in use and the 4 GB swapfile untouched.

## Disk

| Item | Size |
|---|---|
| A JS/TS project's `node_modules` | ~0.4–0.5 GB each |
| A Python venv with common scientific packages | ~0.2–0.3 GB |
| OS, build tools, caches, agent state | ~10 GB |

A 50 GB disk was about 20% used with two projects, their dependencies and all tools installed. A 10 GB model download would change that, so size the disk for your data.

## Rough concurrent budget (estimate, not measured)

| Component | Estimate |
|---|---|
| OS, systemd, Tailscale | 0.5 GB |
| T3 service | 0.3–0.5 GB |
| Two agent CLIs active | 0.6–1.5 GB |
| A dev server for a web app | 0.6–1 GB |
| A small local Postgres | 0.2–0.5 GB |
| One heavy check at a time | ~1.1 GB |
| **Worst realistic overlap** | **~4–6 GB** |

## What was not measured

- Dev servers and a database under load.
- Several agent threads working at once. This is the number that most changes the sizing.
- Browser or Playwright runs, which can add hundreds of MB per browser.

## The measurement that matters most

Total memory for the whole user session during a realistic phone session: about three agent threads active, with a type-check and a test run going at the same time. Afterwards:

```bash
cat /sys/fs/cgroup/user.slice/user-$(id -u).slice/memory.peak
```

If the peak stays under about 5 GB, 8 GB is comfortable. If it goes over about 7 GB, resize to 16 GB (`e2-standard-4`). Resizing needs the VM stopped, then `gcloud compute instances set-machine-type`.

## Measure your own

```bash
/usr/bin/time -f "exit=%x elapsed=%es maxRSS=%MKB" <your command>
free -h; ps -eo pid,rss,comm --sort=-rss | head -10
```

`maxRSS` is in kilobytes and is the largest single process, so also watch `free -h` and the cgroup peak above during real use. `setup-vm.sh` installs the `time` package that provides `/usr/bin/time`. On Windows, a run that reports a tiny peak may have sampled a launcher stub instead of the real process.
