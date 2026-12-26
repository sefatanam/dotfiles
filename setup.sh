#!/bin/bash

set -euo pipefail

BREWFILE="brew/Brewfile"
GIT_HOOKS_DIR="git/hooks"

DRY_RUN=0
FORCE_YES=0

BLUE='\033[0;34m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'
info()    { echo -e "${BLUE}➜${NC} $1"; }
success() { echo -e "${GREEN}✔${NC} $1"; }
warn()    { echo -e "${YELLOW}⚠${NC} $1"; }

# Gate for anything that reaches outside the repo (installs/upgrades
# packages, mainly). Dry-run always passes without running the command;
# --yes/-y always passes; otherwise it prompts, and — critically — refuses
# by default when stdin isn't a terminal, so a non-interactive invocation
# (a script, a copy-pasted one-liner piped in, an agent) can't silently
# trigger a real package sync.
confirm_or_abort() {
    local prompt="$1"
    [ "$DRY_RUN" -eq 1 ] && return 0
    [ "$FORCE_YES" -eq 1 ] && return 0
    if [ ! -t 0 ]; then
        warn "Not an interactive terminal — skipping: $prompt (pass --yes to run non-interactively, or --dry-run to preview)"
        return 1
    fi
    local reply
    read -r -p "$prompt [y/N] " reply
    [[ "$reply" =~ ^[Yy]$ ]]
}

ensure_homebrew() {
    if ! command -v brew >/dev/null 2>&1; then
        if [ "$DRY_RUN" -eq 1 ]; then
            info "[dry-run] Would install Homebrew."
            return
        fi
        info "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        eval "$(/opt/homebrew/bin/brew shellenv)"
    fi
    success "Homebrew ready."
}

apply_brew_bundle() {
    local path="$1"
    [ -f "$path" ] || return

    if [ "$DRY_RUN" -eq 1 ]; then
        info "[dry-run] Would sync Brewfile: $path"
        command -v brew >/dev/null 2>&1 && brew bundle check --file="$path" --verbose || true
        return
    fi
    if ! confirm_or_abort "Install/upgrade Homebrew packages from $path?"; then
        return
    fi

    info "Syncing Brewfile: $path"
    brew bundle --file="$path" --verbose
    success "Brew bundle synced."
}

ensure_git_hooks() {
    local root="$1"
    local hooks="$GIT_HOOKS_DIR"

    # core.hooksPath lives in .git/config, which is never version-controlled —
    # so a fresh clone has to be re-pointed at git/hooks here.
    if [ ! -d "$root/$hooks" ]; then
        return
    fi
    if ! git -C "$root" rev-parse --git-dir >/dev/null 2>&1; then
        warn "Not a git repo: $root (skipping hooks)"
        return
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
        info "[dry-run] Would wire git hooks to $hooks"
        return
    fi

    info "Wiring git hooks..."
    chmod +x "$root/$hooks"/* 2>/dev/null || true
    git -C "$root" config core.hooksPath "$hooks"
    success "Git hooks wired to $hooks"
}

# --- Links ------------------------------------------------------------------
#
# links.sh holds the list of links and the post-install steps.

DOTFILES_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DOTFILES_ROOT/links.sh"

# symlink <path in this repo> <destination>
# Not named "link": macOS ships /bin/link, which makes hard links.
symlink() {
    local src="$DOTFILES_ROOT/$1" dest="$2"

    if [ ! -e "$src" ]; then
        warn "links.sh points at missing $src"
        return
    fi
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        warn "Existing $dest left alone (back it up and re-run)"
        return
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
        info "[dry-run] Would link $dest -> $src"
        return
    fi

    mkdir -p "$(dirname "$dest")"
    ln -sfn "$src" "$dest"
    success "Linked $dest"
}

# --- Private local file -----------------------------------------------------

# Creates the gitignored local.zsh from its template (all comments, so it's
# safe as is) and offers to open it. Called from main, not post_install:
# setup-validate.sh runs post_install against the real repo.
ensure_local_zsh() {
    local file="$1/zsh/.local/share/zsh/local.zsh" reply=""

    if [ -e "$file" ] || [ -L "$file" ]; then
        return 0
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
        info "[dry-run] Would create $file from its template"
        return 0
    fi
    if ! cp "$file.example" "$file"; then
        warn "Could not create $file"
        return 0
    fi
    success "Created $file"

    # Not confirm_or_abort: that answers yes for --yes, which would open an
    # editor in an unattended run.
    if [ "$FORCE_YES" -eq 1 ] || [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${EDITOR:-}" ]; then
        info "Add your private aliases there any time."
        return 0
    fi
    read -r -p "Add your private aliases to local.zsh now? [y/N] " reply || true
    if [[ "$reply" =~ ^[Yy]$ ]]; then
        # Through sh, as git does, so EDITOR can hold arguments ("code --wait").
        sh -c "$EDITOR \"\$1\"" sh "$file" || warn "Editor failed. Edit $file yourself."
    fi
}

# --- Post-setup reminders ---------------------------------------------------
#
# The steps setup.sh deliberately cannot do: anything that is a secret (SSH
# keys are never committed) or a path that only exists on one machine. Rather
# than a static checklist that rots, each check reads the *current* config and
# reports only what is actually missing on THIS machine — so a fully set-up
# box prints nothing but a clean bill of health.

REMINDERS=()
remind() { REMINDERS+=("$1"); }

# Every signingkey referenced by the git configs (the global one plus any
# conditional include, e.g. git/gitconfig.gitlab), with ~ expanded.
_declared_signing_keys() {
    local root="$1"
    grep -h '^[[:space:]]*signingkey' "$root"/git/gitconfig "$root"/git/gitconfig.* 2>/dev/null \
        | sed -e 's/.*=[[:space:]]*//' -e "s|^~|$HOME|" \
        | sort -u
}

# Every gitdir: path a live (non-commented) includeIf is scoped to.
_declared_includeif_dirs() {
    local root="$1"
    grep -h '^[[:space:]]*\[includeIf' "$root"/git/gitconfig 2>/dev/null \
        | grep -o 'gitdir:[^"]*' \
        | sed -e 's/^gitdir://' -e "s|^~|$HOME|" \
        | sort -u
}

collect_reminders() {
    local root="$1"
    local key dir loaded=0

    # SSH signing keys: referenced by gitconfig, never committed. Without
    # them every commit fails outright, since commit.gpgsign is global.
    while IFS= read -r key; do
        [ -z "$key" ] && continue
        if [ ! -f "$key" ]; then
            remind "Missing SSH signing key: $key
      Referenced by git/gitconfig*. commit.gpgsign is on globally, so commits
      will fail until it exists. Copy it (and its private half) from the old
      machine, or: ssh-keygen -t ed25519 -f ${key%.pub} && add the .pub to GitHub/GitLab"
        elif [ ! -f "${key%.pub}" ]; then
            remind "Public key present but private half missing: ${key%.pub}
      Signing needs both. Copy the private key over with mode 600."
        fi
    done <<EOF
$(_declared_signing_keys "$root")
EOF

    # allowed_signers: only affects verification, not signing, so it warns
    # separately rather than as part of the key check above.
    if [ ! -f "$HOME/.ssh/allowed_signers" ]; then
        remind "Missing ~/.ssh/allowed_signers (gpg.ssh.allowedSignersFile)
      Signing still works; 'git log --show-signature' can't verify without it.
      One 'email ssh-ed25519 AAAA...' line per key you sign with."
    fi

    # An agent with no identities means a passphrase prompt on every commit,
    # which is also what lazygit's overrideGpg assumes away.
    if ssh-add -l >/dev/null 2>&1; then loaded=1; fi
    if [ "$loaded" -eq 0 ] && [ -n "$(_declared_signing_keys "$root")" ]; then
        remind "No keys loaded in ssh-agent
      Load each signing key once so there's no passphrase prompt per commit:
      ssh-add --apple-use-keychain ~/.ssh/id_ed25519"
    fi

    # A conditional identity scoped to a directory that doesn't exist here is
    # the silent failure mode: no error, commits just use the wrong identity.
    while IFS= read -r dir; do
        [ -z "$dir" ] && continue
        if [ ! -d "$dir" ]; then
            remind "includeIf path does not exist: $dir
      git/gitconfig switches identity for repos under it. Until it exists (or
      you repoint the includeIf), repos there silently use the default identity."
        fi
    done <<EOF
$(_declared_includeif_dirs "$root")
EOF

    if [ ! -f "$root/zsh/private" ]; then
        remind "Missing zsh/private (secrets/API keys, scrubbed by the commit hooks)
      Create it with 'export KEY=value' lines. See git/README.md §6."
    fi
}

print_reminders() {
    local root="$1"
    collect_reminders "$root"

    echo
    if [ "${#REMINDERS[@]}" -eq 0 ]; then
        success "Manual steps: nothing outstanding."
        return
    fi

    warn "Manual steps setup.sh can't do (secrets and machine-specific paths):"
    local item
    for item in "${REMINDERS[@]}"; do
        echo -e "    ${YELLOW}•${NC} $item"
        echo
    done
    info "See readme.md \"Manual steps on a new machine\" and git/SIGNING.md."
}

usage() {
    cat <<EOF
Usage: setup.sh [--dry-run] [--yes]

  --dry-run, -n   Show what would change without changing anything
                  (links are only reported; the Brewfile sync is replaced by
                  a read-only 'brew bundle check').
  --yes, -y       Skip the confirmation before installing/upgrading
                  Homebrew packages (for non-interactive runs).
  --help, -h      Show this message.
EOF
}

main() {
    local arg
    for arg in "$@"; do
        case "$arg" in
            --dry-run|-n) DRY_RUN=1 ;;
            --yes|-y) FORCE_YES=1 ;;
            --help|-h) usage; exit 0 ;;
            *) warn "Unknown argument: $arg (see --help)"; exit 1 ;;
        esac
    done

    local root="$DOTFILES_ROOT"

    ensure_homebrew
    apply_brew_bundle "$root/$BREWFILE"
    ensure_git_hooks "$root"
    all_links
    post_install
    ensure_local_zsh "$root"

    if [ "$DRY_RUN" -eq 1 ]; then
        echo -e "\n${BLUE}🔍 Dry run complete — nothing was changed.${NC}"
    else
        echo -e "\n${GREEN}✨ Setup complete!${NC}"
        info "Restart terminal or run 'source ~/.zshrc'"
    fi

    # Read-only checks, so they run in dry-run too — this is the one part of
    # setup.sh whose whole job is to tell you what it *didn't* do.
    print_reminders "$root"
}

# Sourceable (see setup-validate.sh) without running main — only executes
# when the script is run directly, not when it's sourced for its functions.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
