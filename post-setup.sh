#!/usr/bin/env bash
# Account sign-ins and config, run after install.sh in a NEW terminal.
# Interactive: each step asks first, so you can skip ones you're not ready for
# (e.g. waiting on employer accounts) and re-run later.
set -euo pipefail

step()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
note()  { printf '    %s\n' "$*"; }
ask()   { local r; read -r -p "    $1 [y/N] " r </dev/tty; [[ "$r" =~ ^[Yy] ]]; }
pause() { read -r -p "    $1 (press Enter when done) " _ </dev/tty; }
prompt(){ local r; read -r -p "    $1: " r </dev/tty; printf '%s' "$r"; }

OP_AGENT="$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
OP_SIGN="/Applications/1Password.app/Contents/MacOS/op-ssh-sign"

# ---------------------------------------------------------------- 1Password
step "1Password: sign in, SSH agent, CLI"
if ask "Set up 1Password now?"; then
  open -a "1Password"
  pause "Sign in. Then Settings > Developer: turn on 'Use the SSH agent' and 'Integrate with 1Password CLI'"
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  touch "$HOME/.ssh/config"
  if ! grep -qF "2BUA8C4S2C.com.1password" "$HOME/.ssh/config"; then
    printf '\nHost *\n  IdentityAgent "%s"\n' "$OP_AGENT" >> "$HOME/.ssh/config"
    note "SSH now uses the 1Password agent (~/.ssh/config)"
  fi
  SSH_AUTH_SOCK="$OP_AGENT" ssh-add -l 2>/dev/null || note "No keys in the agent yet: create or import an SSH key item in 1Password"
fi

# ---------------------------------------------------------------- Git
step "Git identity + commit signing"
if ask "Configure git?"; then
  name="$(prompt "Full name for commits")"
  email="$(prompt "Email for commits")"
  git config --global user.name "$name"
  git config --global user.email "$email"
  git config --global init.defaultBranch main
  if [[ -x "$OP_SIGN" ]] && ask "Sign commits with a 1Password SSH key?"; then
    note "Keys in the agent:"
    SSH_AUTH_SOCK="$OP_AGENT" ssh-add -L 2>/dev/null | sed 's/^/      /' || true
    key="$(prompt "Paste the public key to sign with (ssh-ed25519 AAAA...)")"
    git config --global gpg.format ssh
    git config --global gpg.ssh.program "$OP_SIGN"
    git config --global user.signingkey "$key"
    git config --global commit.gpgsign true
    note "Add the same key to GitHub as a *Signing* key (done below via gh if you like)"
  fi
fi

# ---------------------------------------------------------------- GitHub
step "GitHub CLI"
if ask "Log in to GitHub (gh)?"; then
  gh auth status >/dev/null 2>&1 || gh auth login --git-protocol ssh --web
  if [[ -n "$(git config --global user.signingkey || true)" ]] && ask "Upload your signing key to GitHub?"; then
    tmp="$(mktemp)"; git config --global user.signingkey > "$tmp"
    gh auth refresh -s admin:ssh_signing_key
    gh ssh-key add "$tmp" --type signing --title "$(scutil --get ComputerName) signing" || true
    rm -f "$tmp"
  fi
  ssh -T git@github.com 2>&1 | sed 's/^/    /' || true
fi

# ---------------------------------------------------------------- AWS
step "AWS CLI"
if ask "Configure AWS now? (needs your employer account)"; then
  if ask "Does your org use AWS SSO / IAM Identity Center?"; then
    aws configure sso
  else
    aws configure
  fi
  aws sts get-caller-identity || note "Couldn't verify credentials; re-run later"
fi

# ---------------------------------------------------------------- Claude
step "Claude app + Claude Code"
if ask "Sign in to Claude now? (use your employer account)"; then
  open -a "Claude"
  pause "Sign in to the Claude app"
  note "Starting Claude Code: run /login if it doesn't prompt you, then /exit"
  claude </dev/tty || true
fi

# ---------------------------------------------------------------- Codex
step "OpenAI Codex"
if ask "Sign in to Codex?"; then
  codex login </dev/tty || true
fi

# ---------------------------------------------------------------- OrbStack
step "OrbStack (Docker)"
if ask "Finish OrbStack setup?"; then
  open -a "OrbStack"
  pause "Complete OrbStack's first-run setup"
  if docker run --rm hello-world >/dev/null 2>&1; then
    note "docker works"
  else
    note "docker run failed; check OrbStack is running"
  fi
fi

# ---------------------------------------------------------------- Obsidian
step "Obsidian Sync"
if ask "Set up Obsidian now?"; then
  mkdir -p "$HOME/Documents"
  open -a "Obsidian"
  pause "Sign in, open a remote vault (Settings > Sync), connect 'Musings' at ~/Documents/Musings"
  [[ -d "$HOME/Documents/Musings" ]] && note "vault found at ~/Documents/Musings" \
    || note "~/Documents/Musings not found; Claude's project setup expects the vault there"
fi

# ---------------------------------------------------------------- Orca
step "Orca (StablyAI)"
if [[ -d /Applications/Orca.app ]]; then
  note "already installed"
else
  note "No Homebrew cask (the 'orca' cask is an unrelated Plotly tool). Download it from StablyAI's site."
fi

step "Done. Re-run this script any time to finish skipped steps."
