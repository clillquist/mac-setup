# mac-setup

New Mac bootstrap. Works on Apple Silicon and Intel.

## 1. Install

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/clillquist/mac-setup/main/install.sh)"
```

This installs Homebrew, everything in the `Brewfile` (CLIs, Postgres 18, OrbStack and the apps), and the latest Node, Go, Python and Ruby through asdf. It also installs Playwright with its Chromium and Claude Code, starts Postgres at login, and creates a `chad` role and database.

Safe to re-run. Overrides: `PG_USER`, `MAC_SETUP_DIR`, `MAC_SETUP_REPO`.

## 2. Accounts and config

Open a new terminal, then run:

```sh
~/mac-setup/post-setup.sh
```

This walks through 1Password (SSH agent and git signing), git identity, `gh`, AWS, Claude, Codex, OrbStack and Obsidian Sync. Every step asks first, so you can skip the ones that need employer accounts and re-run later.

## Manual

- Orca (StablyAI): no Homebrew cask, so download it from StablyAI's site.
