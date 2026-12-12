# Contributing

Thanks for helping. This repo is a set of setup docs and two shell scripts for running [T3 Code](https://github.com/pingdotgg/t3code) on a Google Compute Engine VM. Small, accurate fixes are the most useful.

## Ground rules

- **No secrets or identifying details, ever.** Never commit tokens, API keys, pairing codes, sign-in links, GCP project or billing IDs, IP addresses, emails, or the names of private projects. Use placeholders such as `<PROJECT_ID>`.
- **Label what you did not test.** If you could not run a step, say so in the docs. The walkthrough has a "verified / not verified" section for this.
- **Keep prices and flags sourced.** Prices come from Google's billing catalog and tool flags from each tool's own docs. Include a link and a date when you change them.
- **No attribution or marketing text** in commits or docs.

## Making a change

1. Fork the repo and create a branch.
2. Edit the docs or scripts.
3. Run the checks locally:
   ```bash
   for f in scripts/*.sh; do bash -n "$f"; done
   shellcheck -x scripts/*.sh
   python3 .github/scripts/check-links.py
   ```
4. Open a pull request using the template. CI runs the same checks.

## Style

- Markdown: short paragraphs, tables for comparisons, fenced code blocks with a language, relative links between docs.
- Shell: `set -euo pipefail`, quote variables, no `sudo` for things that do not need it, and idempotent where possible.
- Line endings are LF (see `.gitattributes` and `.editorconfig`).

## Reporting problems

Use the issue templates. For anything security-related, follow [SECURITY.md](SECURITY.md) instead of opening a public issue.

By contributing you agree that your work is released under the [MIT License](LICENSE).
