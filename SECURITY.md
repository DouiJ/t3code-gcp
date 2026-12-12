# Security policy

## Reporting a vulnerability

Please **do not open a public issue** for a security problem. Use GitHub's private reporting instead: go to the **Security** tab of this repository and choose **Report a vulnerability** (or open <https://github.com/DouiJ/t3code-gcp/security/advisories/new>).

Include what the problem is, which file and line, and how a reader could be harmed. Do not include real secrets in your report.

## What is in scope

- Scripts in `scripts/` that could weaken a reader's VM, leak credentials or open ports.
- Documentation that tells readers to do something unsafe, such as exposing a service or storing a credential insecurely.
- Anything in the repo or its history that exposes a secret or private detail.

## What is out of scope

- Vulnerabilities in T3 Code, Google Cloud, Tailscale, Claude Code, Codex, Antigravity or other third-party tools. Report those to their maintainers.
- Choices that are documented tradeoffs, for example that agents on the VM can use the GitHub token you give them.

## If you find a leaked secret

Treat it as compromised: revoke it at the provider first, then tell the maintainer privately so it can be removed from the repository.

## Responses

This is a small, volunteer-maintained repo. Reports are handled on a best-effort basis.
