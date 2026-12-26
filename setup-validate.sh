#!/bin/bash
# Checks setup.sh and links.sh. Run this after editing either. Writes only to a
# throwaway sandbox $HOME. The real one is read, to check that its links and
# state still match the repo.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$ROOT/setup.sh"  # safe: main() only runs when setup.sh is executed directly

fail=0
ok()   { echo "✅ $1"; }
bad()  { echo "❌ $1"; fail=1; }

# Goes through the list in links.sh, but checks each link in $HOME instead of
# making it. Runs in a subshell so the real symlink function is untouched.
check_links() (
    fail=0
    symlink() {
        local src="$DOTFILES_ROOT/$1" dest="$2" target
        [ -e "$src" ] || bad "links.sh points at missing $src"
        if [ -L "$dest" ]; then
            target="$(readlink "$dest")"
            [ "$target" = "$src" ] || bad "$dest points at $target, not $src - run ./setup.sh"
        elif [ -e "$dest" ]; then
            bad "$dest is a real file, so $src is unused - back it up and run ./setup.sh"
        else
            bad "$dest is not linked - run ./setup.sh"
        fi
    }
    all_links
    exit "$fail"
)

real_home="$HOME"
sandbox="$(mktemp -d)"
fixtures="$(mktemp -d)"
trap 'rm -rf "$sandbox" "$fixtures"' EXIT

# --- 1. symlink's rules, against a small fixture repo -----------------------
mkdir -p "$fixtures/app"
echo "payload" > "$fixtures/app/config"
echo "mine" > "$sandbox/keepme"
DOTFILES_ROOT="$fixtures"

symlink app/config "$sandbox/a b/config" >/dev/null
if [ "$(readlink "$sandbox/a b/config")" = "$fixtures/app/config" ]; then
    ok "symlink links a file, creating parent folders (path with a space)"
else
    bad "symlink did not create the expected link"
fi

# Twice: without ln -n the second run would put a link inside the folder.
symlink app "$sandbox/app" >/dev/null
symlink app "$sandbox/app" >/dev/null
if [ "$(readlink "$sandbox/app")" = "$fixtures/app" ] && [ ! -e "$fixtures/app/app" ]; then
    ok "symlink links a folder and can be re-run"
else
    bad "symlink did not link the folder cleanly on a re-run"
fi

symlink app/config "$sandbox/keepme" >/dev/null
if [ ! -L "$sandbox/keepme" ] && [ "$(cat "$sandbox/keepme")" = "mine" ]; then
    ok "symlink leaves an existing real file alone"
else
    bad "symlink clobbered an existing real file"
fi

missing_out="$(symlink app/nope "$sandbox/nope")"
if [ ! -L "$sandbox/nope" ] && [[ "$missing_out" == *"missing"* ]]; then
    ok "symlink warns about a missing source and carries on"
else
    bad "symlink mishandled a missing source"
fi

# ensure_local_zsh, in the same fixture repo. The fake editor leaves a marker,
# so a test can tell whether it was opened.
local_zsh="$fixtures/zsh/.local/share/zsh/local.zsh"
mkdir -p "$(dirname "$local_zsh")"
echo "# template" > "$local_zsh.example"
real_editor="${EDITOR:-}"
EDITOR="touch '$fixtures/editor-opened'; :"

DRY_RUN=1
ensure_local_zsh "$fixtures" >/dev/null
DRY_RUN=0
if [ ! -e "$local_zsh" ]; then
    ok "ensure_local_zsh creates nothing in a dry run"
else
    bad "ensure_local_zsh created local.zsh in a dry run"
fi

ensure_local_zsh "$fixtures" </dev/null >/dev/null
if cmp -s "$local_zsh" "$local_zsh.example"; then
    ok "ensure_local_zsh creates local.zsh from its template"
else
    bad "ensure_local_zsh did not create local.zsh from its template"
fi

echo "mine" > "$local_zsh"
ensure_local_zsh "$fixtures" </dev/null >/dev/null
if [ "$(cat "$local_zsh")" = "mine" ]; then
    ok "ensure_local_zsh leaves an existing local.zsh alone"
else
    bad "ensure_local_zsh overwrote an existing local.zsh"
fi

# script(1) gives each run a real terminal, so only the flag or the answer
# decides whether the editor opens. Never fails, so a broken run still reaches the
# check after it. Usage: on_terminal <answer> <FORCE_YES> <EDITOR> [command]
on_terminal() {
    rm -f "$local_zsh" "$fixtures/editor-opened"
    # The sleep holds input open: script sends end-of-file the moment it closes,
    # which can reach the prompt before the answer does.
    { printf '%s\n' "$1"; sleep 1; } | EDITOR="$3" script -q /dev/null /bin/bash -c \
        'source "$1/setup.sh"; FORCE_YES="$3"; eval "$4"; echo carried-on' \
        _ "$ROOT" "$fixtures" "$2" "${4:-ensure_local_zsh "\$2"}" 2>&1 || true
}

on_terminal y 0 "$EDITOR" >/dev/null
if [ -e "$fixtures/editor-opened" ]; then
    ok "ensure_local_zsh opens the editor on yes"
else
    bad "ensure_local_zsh did not open the editor on yes"
fi

on_terminal n 0 "$EDITOR" >/dev/null
if [ -e "$local_zsh" ] && [ ! -e "$fixtures/editor-opened" ]; then
    ok "ensure_local_zsh does not open the editor on no"
else
    bad "ensure_local_zsh mishandled a no"
fi

on_terminal y 1 "$EDITOR" >/dev/null
if [ -e "$local_zsh" ] && [ ! -e "$fixtures/editor-opened" ]; then
    ok "ensure_local_zsh never opens an editor with --yes"
else
    bad "ensure_local_zsh opened an editor with --yes"
fi

# One end at a time, so each of the two terminal checks is tested by itself.
on_terminal y 0 "$EDITOR" 'echo y | ensure_local_zsh "$2"' >/dev/null
if [ -e "$local_zsh" ] && [ ! -e "$fixtures/editor-opened" ]; then
    ok "ensure_local_zsh does not open the editor when input is piped"
else
    bad "ensure_local_zsh opened an editor with piped input"
fi

on_terminal y 0 "$EDITOR" 'ensure_local_zsh "$2" >/dev/null' >/dev/null
if [ -e "$local_zsh" ] && [ ! -e "$fixtures/editor-opened" ]; then
    ok "ensure_local_zsh does not open the editor when output is redirected"
else
    bad "ensure_local_zsh opened an editor with redirected output"
fi

no_editor_out="$(on_terminal y 0 "")"
if [ -e "$local_zsh" ] && [[ "$no_editor_out" == *"any time"* ]]; then
    ok "ensure_local_zsh skips the question when EDITOR is not set"
else
    bad "ensure_local_zsh mishandled an unset EDITOR"
fi

editor_out="$(on_terminal y 0 false)"
if [[ "$editor_out" == *"Editor failed"*"carried-on"* ]]; then
    ok "ensure_local_zsh carries on when the editor fails"
else
    bad "ensure_local_zsh stopped when the editor failed"
fi

rm -f "$local_zsh" "$local_zsh.example" "$fixtures/editor-opened"
if template_out="$(ensure_local_zsh "$fixtures" 2>/dev/null </dev/null)" && [[ "$template_out" == *"Could not create"* ]]; then
    ok "ensure_local_zsh warns about a missing template and carries on"
else
    bad "ensure_local_zsh mishandled a missing template"
fi
EDITOR="$real_editor"

DOTFILES_ROOT="$ROOT"
rm -rf "$sandbox"
mkdir -p "$sandbox"

# --- 2. The real list and post-install steps, in the sandbox $HOME ----------
HOME="$sandbox"

DRY_RUN=1
all_links >/dev/null
post_install >/dev/null
DRY_RUN=0
if [ -z "$(ls -A "$sandbox")" ]; then
    ok "--dry-run makes no links and runs no post-install steps"
else
    bad "--dry-run still made a real change"
fi

all_links >/dev/null
if check_links; then
    ok "every link in links.sh can be made on a fresh machine"
else
    bad "links.sh does not link cleanly into an empty home folder"
fi

rm "$sandbox/.zshrc"
if check_links >/dev/null; then
    bad "check_links missed a removed link"
else
    ok "check_links reports a removed link"
fi

echo "mine" > "$sandbox/.omp/agent/config.yml"
post_install >/dev/null
if [ "$(cat "$sandbox/.omp/agent/config.yml")" = "mine" ]; then
    ok "post_install leaves an existing omp config alone"
else
    bad "post_install overwrote an existing omp config"
fi

HOME="$real_home"

# --- 3. Non-interactive runs refuse to sync Homebrew packages without --yes -
if ! (echo | FORCE_YES=0 confirm_or_abort "test prompt" >/dev/null 2>&1); then
    ok "confirm_or_abort refuses on a non-interactive stdin without --yes"
else
    bad "confirm_or_abort proceeded on a non-interactive stdin without --yes"
fi

# --- 4. The docs/ pages are not stale w.r.t. the configs they document --------------
# The generated regions of docs/keybindings.html and docs/index.html come from the tracked configs. --check
# regenerates in memory and diffs, so this never modifies the repo. ----------------

# `set -e` would abort on the failing command substitution, so capture the status
# with an explicit `||` guard instead of a plain `; rc=$?`.
keybindings_check_exit=0
keybindings_check_out="$("$ROOT/update-keybindings.sh" --check 2>&1)" || keybindings_check_exit=$?

if [ "$keybindings_check_exit" -eq 0 ]; then
    ok "docs/ pages match the configs they document"
else
    bad "docs/ pages are stale - run ./update-keybindings.sh"
    # grep exits 1 when the stale source printed no warning, which under `set -e`
    # + pipefail would abort the run before the summary. Guard both ends.
    printf '%s\n' "$keybindings_check_out" | { grep '⚠️' || true; } | sed 's/^/     /'
fi

# --- 5. Transparent mode is wired up (see CONTEXT.md) ------------------------------
# Read-only: checks the Ghostty include, the command on PATH, and that the real state
# file (if any) holds a valid value and Ghostty's generated include agrees with it.
if grep -qx 'config-file = ?transparent-mode.conf' "$ROOT/ghostty/config"; then
    ok "ghostty/config includes the transparent-mode file"
else
    bad "ghostty/config is missing 'config-file = ?transparent-mode.conf'"
fi

if [ "$(command -v transparency 2>/dev/null)" = "$HOME/.local/bin/transparency" ]; then
    ok "transparency is on PATH"
else
    bad "transparency is not on PATH as ~/.local/bin/transparency - run ./setup.sh to link it"
fi

state_file="$(TRANSPARENCY_TESTING=1; . "$ROOT/zsh/.local/bin/transparency"; transparency_state_file)"
if [ ! -e "$state_file" ]; then
    ok "transparent mode has no state yet (defaults to off)"
else
    state_now="$(head -n 1 "$state_file")"
    case "$state_now" in
        on|off)
            expected_conf="$(TRANSPARENCY_TESTING=1; . "$ROOT/zsh/.local/bin/transparency"; transparency_render_ghostty "$state_now")"
            ghostty_conf="$(TRANSPARENCY_TESTING=1; . "$ROOT/zsh/.local/bin/transparency"; transparency_ghostty_file)"
            if [ "$(cat "$ghostty_conf" 2>/dev/null)" = "$expected_conf" ]; then
                ok "transparent mode is '$state_now' and Ghostty's include agrees"
            else
                bad "Ghostty's include doesn't match transparent mode '$state_now' - run: transparency $state_now"
            fi
            ;;
        *) bad "$state_file holds '$state_now' - expected on or off" ;;
    esac
fi

# --- 6. Every link is in place in the real $HOME -------------------------------------
# Read-only. setup.sh leaves an existing real file alone with only a warning, so
# without this the repo's copy can sit unused.
if check_links; then
    ok "every link is in place"
else
    fail=1
fi

echo
if [ "$fail" -eq 0 ]; then
    echo "✨ setup-validate.sh: all checks passed."
else
    echo "setup-validate.sh: failures above."
    exit 1
fi
