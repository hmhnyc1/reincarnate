#!/usr/bin/env bash
# Reincarnate -- Henry's machine bootstrap (macOS)
# Idempotent. Safe to re-run. POSIX-clean bash, no zsh-isms.

set -e
set -u
set -o pipefail

# -- helpers ---------------------------------------------------------------
section() { printf '\n==> %s\n' "$1"; }
ok()      { printf '    [ok] %s\n' "$1"; }
skip()    { printf '    [skip] %s\n' "$1"; }
step()    { printf '    %s\n' "$1"; }
fail()    { printf '\n[fail] %s\n' "$1" >&2; exit 1; }

has_cmd() {
  command -v "$1" >/dev/null 2>&1
}

brew_install() {
  pkg="$1"
  if brew list --formula --versions "$pkg" >/dev/null 2>&1 || brew list --cask --versions "$pkg" >/dev/null 2>&1; then
    skip "$pkg already installed"
    return
  fi
  step "brew install $pkg"
  if ! brew install "$pkg"; then
    fail "brew install $pkg failed"
  fi
}

# -- banner ----------------------------------------------------------------
printf '\nREINCARNATE -- Henry'\''s machine bootstrap (macOS)\n'
printf '==================================================\n'

# -- step 1: Homebrew ------------------------------------------------------
section "Checking Homebrew"
if ! has_cmd brew; then
  step "Homebrew not found -- installing via official one-liner"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
    || fail "Homebrew install failed"
  # On Apple Silicon, brew lives at /opt/homebrew; on Intel, /usr/local. Add to PATH for this run.
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
  ok "Homebrew installed"
else
  ok "Homebrew present"
fi

# -- step 2: install CLIs via brew -----------------------------------------
section "Installing CLIs via brew (idempotent)"
brew_install git
brew_install node
brew_install gh
brew_install vercel/tap/vercel
brew_install supabase/tap/supabase
ok "brew packages installed (or already present)"

# -- step 3: install Claude Code via npm -----------------------------------
section "Installing Claude Code (npm)"
if ! has_cmd npm; then
  fail "npm is not on PATH after Node install. Open a new shell and re-run."
fi
if has_cmd claude; then
  skip "claude already installed"
else
  step "npm install -g @anthropic-ai/claude-code"
  npm install -g @anthropic-ai/claude-code \
    || fail "npm install -g @anthropic-ai/claude-code failed"
fi
ok "Claude Code installed"

# -- step 4: interactive auth prompts --------------------------------------
section "Interactive auth (you must run these by hand)"
printf '\n  Open a new Terminal window and run, in order:\n\n'
printf '    gh auth login\n'
printf '    vercel login\n'
printf '    supabase login\n'
printf '    claude login\n'
printf '\n  These open browsers / prompt for codes -- they cannot be scripted.\n\n'
printf "  When all four are signed in, type 'done' and press Enter: "
read -r REPLY
unset REPLY

# -- step 5: confirm gh is authed before proceeding ------------------------
section "Verifying gh auth"
if ! has_cmd gh; then
  fail "gh is not on PATH. Open a new shell so the new PATH is picked up, then re-run."
fi
if ! gh auth status >/dev/null 2>&1; then
  gh auth status || true
  fail "gh is not authenticated. Run 'gh auth login' and re-run this script."
fi
ok "gh authenticated"

# -- step 6: ensure ~/code exists ------------------------------------------
section "Preparing $HOME/code"
CODE_ROOT="$HOME/code"
if [ ! -d "$CODE_ROOT" ]; then
  mkdir -p "$CODE_ROOT"
  ok "created $CODE_ROOT"
else
  skip "$CODE_ROOT already exists"
fi

# -- step 7: clone every hmhnyc1 repo not yet present ----------------------
section "Cloning hmhnyc1 repos into $CODE_ROOT"
REPOS=$(gh repo list hmhnyc1 --limit 100 --json name --jq '.[].name') \
  || fail "gh repo list failed"
for name in $REPOS; do
  if [ "$name" = "reincarnate" ]; then
    continue
  fi
  dst="$CODE_ROOT/$name"
  if [ -d "$dst" ]; then
    skip "$name already cloned"
    continue
  fi
  step "cloning $name"
  if ! gh repo clone "hmhnyc1/$name" "$dst"; then
    printf '    [warn] clone failed for %s -- continuing\n' "$name"
  fi
done
ok "repo clone pass complete"

# -- step 8: Obsidian (manual) ---------------------------------------------
section "Obsidian vault (manual -- Sync is GUI-only)"
printf '\n  1. Install Obsidian from https://obsidian.md\n'
printf '  2. Sign into the same Obsidian account you sync from\n'
printf '  3. Open the existing remote vault and point local to:\n'
printf '       %s/vault\n' "$HOME"
printf '\n'
printf "  When the vault is synced and ~/vault is populated, type 'done' and press Enter: "
read -r REPLY
unset REPLY

# -- step 9: drop in parent CLAUDE.md --------------------------------------
section "Installing parent CLAUDE.md into ~/code"
TPL="$HOME/vault/reincarnate/code-claude-md.template"
DST="$CODE_ROOT/CLAUDE.md"
if [ ! -f "$TPL" ]; then
  fail "Vault template not found at $TPL. Confirm Obsidian Sync pulled the vault."
fi
cp "$TPL" "$DST"
ok "wrote $DST"

# -- done ------------------------------------------------------------------
printf '\nReincarnation complete.\n\n'
printf '  Sit down at any project: cd %s/<project-name>\n' "$CODE_ROOT"
printf '  Open Claude Code:        claude\n'
printf '  Vault context auto-loads via parent CLAUDE.md.\n\n'
