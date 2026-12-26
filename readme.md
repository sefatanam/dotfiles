# Dotfiles

My Mac setup. The configs live in this repo, and `setup.sh` links them into place.

| I want to… | Go to |
|---|---|
| Set up a new Mac | [New Mac](#new-mac) |
| Change a config or sync another Mac | [Everyday use](#everyday-use) |
| Add or remove a tool | [Add or remove a tool](#add-or-remove-a-tool) |
| Look up a key | [docs/keybindings.html](docs/keybindings.html) |
| Read about each tool | [docs/index.html](docs/index.html) |

Open the two `docs/` pages in a browser.

## New Mac

### 1. Clone

```bash
git clone --recurse-submodules https://github.com/sefatanam/dotfiles ~/.dotfiles
cd ~/.dotfiles
```

If macOS offers to install the command line tools for `git`, accept and run it again.

### 2. Run setup

```bash
./setup.sh --dry-run   # shows what would happen, changes nothing
./setup.sh             # does it
```

Setup asks before it installs anything from the [Brewfile](brew/Brewfile). It then:

1. Installs Homebrew if it's missing, and the packages in the Brewfile.
2. Turns on this repo's git hooks.
3. Makes every link listed in [`links.sh`](links.sh).
4. Rebuilds bat's theme cache, adds the Claude Code status line, and copies omp's settings.
5. Creates `local.zsh` if it's missing, and offers to open it if `$EDITOR` is set.
6. Prints the steps it can't do for you.

It never overwrites a real file. If it says `Existing ~/.gitconfig left alone`, move that file
away and run setup again.

### 3. Add your private files

- **`zsh/.local/share/zsh/local.zsh`** is for private addresses, VPN routes and company names. Setup
  creates it for you, and git ignores it. It's fine to leave it as is.
- **`zsh/private`** is for API keys. Fill in the values, then follow [Secrets](#secrets).

### 4. Install what the Brewfile doesn't cover

- **Apps:** Rex, AeroSpace, Alacritty, WezTerm and tuicr. Their configs are linked already, so
  install only the ones you use.
- **Node:** run `volta install node`, then `./setup.sh` again. The Claude Code status line needs it.
- **trail:** after Node, run `npm install -g @trailhq/trail-code`. Update it with `trail upgrade`.
  Keep npm packages out of the Brewfile: Homebrew hides Volta's folder from npm, which causes a false
  "cannot find command" warning.

### 5. Finish the manual steps

Work through what setup printed at the end. [Manual steps on a new machine](#manual-steps-on-a-new-machine)
explains each one. Do the SSH signing key first, because **every commit fails without it**.

### 6. Check

```bash
./setup-validate.sh
```

Open a new terminal and you're done.

### Optional

- **macOS settings** (key repeat and similar): `zsh macos/system-override`
- **Rex:**
  1. Run `rex config reload`, then **Apply Ghostty Look** from its command palette.
  2. Set Settings › Interface › Panes › Pane header behavior to *Always show*.
  3. Turn on Settings › Rex Server › Remote Control, so workmux can switch sessions.

## Everyday use

**Change a config:** edit the file in this repo. Because it's linked, there is nothing to copy.
Then commit and push.

**Sync another Mac:**

```bash
cd ~/.dotfiles
git pull
./setup.sh
./setup-validate.sh
```

A few changes need one more command:

| After changing… | Run |
|---|---|
| `links.sh` or `setup.sh` | `./setup.sh`, then `./setup-validate.sh` |
| A keybinding | `./update-keybindings.sh` |
| zsh config | `./zsh-optimize.sh` |
| `bat/themes/` | `bat cache --build` |
| `rex/init.lua` | `rex config check && rex config reload` |
| `claude/settings.json` | `./setup.sh` |
| omp's settings, in omp | `cp ~/.omp/agent/config.yml omp/config.yml` |

## Add or remove a tool

**Add:**

1. Put its config in a folder here, such as `foo/`.
2. Add a line to `all_links` in [`links.sh`](links.sh):

   ```bash
   symlink foo ~/.config/foo
   ```

3. If it installs with Homebrew, add it to [`brew/Brewfile`](brew/Brewfile).
4. Run `./setup.sh`, then `./setup-validate.sh`.

If it needs a command run after linking, add that to `post_install` in the same file.

**Remove:** delete its folder, its line in `links.sh`, its Brewfile entry, and the old link in
your home folder.

## Secrets

API keys go in `zsh/private` as `export KEY="value"` lines. Git tracks this file, but only with
empty values: a hook blanks them before a commit, and another puts them back after.

**After every edit to `zsh/private`, save a backup from the repo root:**

```bash
cp zsh/private private.original
```

The hook restores from `private.original`, which git ignores. If you skip this, your next commit
can replace your edit with the old backup. If a failed commit leaves your keys blank, copy it
back the other way:

```bash
cp private.original zsh/private
```

More in [git/README.md](git/README.md#6-hooks).

## Manual steps on a new machine

Setup checks these every time and prints only what's missing.

| Missing | Fix |
|---|---|
| SSH signing key | Copy both halves from your old Mac (private key with mode `600`), or run `ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519` and add the `.pub` to GitHub or GitLab |
| `~/.ssh/allowed_signers` | Add one `email ssh-ed25519 AAAA...` line per signing key. Only needed to verify signatures |
| Keys in ssh-agent | `ssh-add --apple-use-keychain ~/.ssh/id_ed25519`, once per key |
| A folder named in an `includeIf` | Create it by cloning your work repos there, or change the path in `git/gitconfig` |
| `zsh/private` | See [step 3](#3-add-your-private-files) |

**Don't ignore the `includeIf` one.** Git gives no error when that folder is missing. It just
uses your personal email on work commits.

More about signing in [git/SIGNING.md](git/SIGNING.md).

## Reference

### Theme

Ghostty, Neovim, lazygit, tuicr and git diffs all use Rosé Pine. To switch to
`rose-pine-moon` or `rose-pine-dawn`, change:

| Tool | File | Setting |
|---|---|---|
| Git diffs (delta) | `git/gitconfig` | `[delta] features` |
| lazygit | `lazygit/config.yml` | `--features` and `--syntax-theme` |
| tuicr | `tuicr/config.toml` | `theme_dark` |

`transparency on|off|toggle` switches the see-through background for Ghostty, tmux and Neovim.
Restart Ghostty afterwards.

### Keybinding docs

`./update-keybindings.sh` builds the tables in `docs/` from the real configs. It needs `nvim`.
Add `--check` to see whether they are out of date. [CONTEXT.md](CONTEXT.md) explains the terms
used there.

### Tests

| Script | Checks |
|---|---|
| `./setup-validate.sh` | Setup, links and docs |
| `./tmux-validate.sh` | tmux config |
| `./transparency-test.sh` | The `transparency` command |
| `./update-keybindings-test.sh` | The keybinding extractors |

### Not handled by setup

- **Linux dev container:** see [devcontainer/README.md](devcontainer/README.md).
- **Command-line options:** `./setup.sh --help`. Use `--yes` to install packages without being asked.
