#!/usr/bin/env bash
# New Mac bootstrap. Safe to re-run: each step skips what's already done.
#
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/clillquist/mac-setup/main/install.sh)"
#
# Then open a new terminal and run:  ~/mac-setup/post-setup.sh
set -euo pipefail

REPO_URL="${MAC_SETUP_REPO:-https://github.com/clillquist/mac-setup.git}"
REPO_DIR="${MAC_SETUP_DIR:-$HOME/mac-setup}"
PG_USER="${PG_USER:-chad}"
ASDF_LANGS="nodejs golang python ruby"

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
note() { printf '    %s\n' "$*"; }

# Append a block to a file once, keyed by a marker comment.
append_once() {
  local file="$1" marker="$2" block="$3"
  touch "$file"
  grep -qF "$marker" "$file" || printf '\n%s\n%s\n' "$marker" "$block" >> "$file"
}

# ---------------------------------------------------------------- Homebrew
step "Homebrew"
if ! command -v brew >/dev/null 2>&1; then
  note "Installing Homebrew (also installs Xcode Command Line Tools; asks for your password)"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
if [[ -x /opt/homebrew/bin/brew ]]; then BREW=/opt/homebrew/bin/brew   # Apple Silicon
else BREW=/usr/local/bin/brew; fi                                      # Intel
eval "$("$BREW" shellenv)"
append_once "$HOME/.zprofile" "# mac-setup: homebrew" "eval \"\$($BREW shellenv)\""
note "brew $(brew --version | head -1 | awk '{print $2}') at $(brew --prefix)"

# ---------------------------------------------------------------- Repo
step "mac-setup repo"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/Brewfile" ]]; then
  REPO_DIR="$SCRIPT_DIR"
elif [[ -d "$REPO_DIR/.git" ]]; then
  git -C "$REPO_DIR" pull --ff-only
else
  git clone "$REPO_URL" "$REPO_DIR"
fi
note "using $REPO_DIR"

# ---------------------------------------------------------------- Packages
step "brew bundle (CLIs, Postgres 18, apps)"
brew bundle --file="$REPO_DIR/Brewfile"

# ---------------------------------------------------------------- Shell
step "Shell config (~/.zprofile)"
append_once "$HOME/.zprofile" "# mac-setup: asdf" \
  'export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$PATH"'
append_once "$HOME/.zprofile" "# mac-setup: postgres" \
  "export PATH=\"$(brew --prefix)/opt/postgresql@18/bin:\$PATH\""
export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$(brew --prefix)/opt/postgresql@18/bin:$PATH"

# ---------------------------------------------------------------- Languages
step "asdf languages: $ASDF_LANGS"
export RUBY_CONFIGURE_OPTS="--with-openssl-dir=$(brew --prefix openssl@3) --enable-yjit"

latest_stable() {  # plain X.Y.Z only: skips rc/dev, jruby, pypy, miniconda, etc.
  asdf list all "$1" | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1
}

for lang in $ASDF_LANGS; do
  asdf plugin list 2>/dev/null | grep -qx "$lang" || asdf plugin add "$lang"
  version="$(latest_stable "$lang")"
  note "$lang $version"
  asdf install "$lang" "$version"
  (cd "$HOME" && asdf set --home "$lang" "$version")
done
asdf reshim

# ---------------------------------------------------------------- Node globals
step "Playwright (global) + its Chromium"
npm install -g playwright
asdf reshim nodejs
playwright install chromium   # includes chromium-headless-shell

# ---------------------------------------------------------------- Claude Code
step "Claude Code (native installer)"
if command -v claude >/dev/null 2>&1 || [[ -x "$HOME/.local/bin/claude" ]]; then
  note "already installed"
else
  curl -fsSL https://claude.ai/install.sh | bash
fi
append_once "$HOME/.zprofile" "# mac-setup: local bin" 'export PATH="$HOME/.local/bin:$PATH"'

# ---------------------------------------------------------------- Postgres
step "Postgres 18 service + '$PG_USER' role"
brew services start postgresql@18 >/dev/null 2>&1 || true   # starts now and at login
for _ in $(seq 1 20); do pg_isready -q && break; sleep 1; done
if ! pg_isready -q; then
  note "Postgres didn't come up; check: brew services info postgresql@18"
else
  if [[ "$(psql -d postgres -tAc "SELECT 1 FROM pg_roles WHERE rolname='$PG_USER'")" != "1" ]]; then
    createuser --superuser "$PG_USER"
  fi
  if [[ "$(psql -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='$PG_USER'")" != "1" ]]; then
    createdb --owner="$PG_USER" "$PG_USER"
  fi
  note "role and database '$PG_USER' ready"
fi

# ---------------------------------------------------------------- Done
step "Done"
cat <<EOF
    Installed. Not installed by this script:
      - Orca (StablyAI): no Homebrew cask; download it manually
    Next: open a NEW terminal (to load ~/.zprofile), then run
      $REPO_DIR/post-setup.sh
EOF
