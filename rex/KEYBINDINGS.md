# tmux → Rex

The full generated key table is on the [keybindings page](../docs/keybindings.html#layer-2b) and the [wiki](../docs/index.html#rex).

[`init.lua`](./init.lua) turns your tmux setup (`tmux/.tmux.conf`) and the Ghostty keys that drove it into Rex bindings. It's on now: `~/.config/rex` is a symlink to this folder.

After changing it, run `rex config check && rex config reload`, or press `Ctrl+A r`.

The prefix is **`Ctrl+A`**, the same as in tmux. Press it, let go, then press the key. `Ctrl+A Ctrl+A` sends a literal `Ctrl+A` to the shell. `Escape` cancels a half-typed prefix.

Rex terms: tmux *window* = **tab**, *pane* = **pane**, *session* = **session**, *popup* = **floating pane**.

## Sessions

| Key | Does | tmux original |
|---|---|---|
| `Ctrl+A Ctrl+N` | Asks for a name, creates the session, switches to it | `C-n` popup |
| `Ctrl+A Ctrl+J`, `Ctrl+↓` | Session switcher | `C-j` fzf popup, `C-Down` |
| `Ctrl+A w`, `Ctrl+↑` | Go to anything (tree of sessions, tabs and panes) | `w` / `C-Up` choose-tree |
| `Ctrl+A (` / `)` | Previous / next session | same |
| `Ctrl+A $` | Rename session | same |
| `Ctrl+A d` | Sends Ctrl+C twice to the `vpn` session, then hides Rex | `d` (vpn stop + detach) |
| `Ctrl+A Ctrl+B` | `workmux sidebar` | same |

## Tabs (tmux windows)

| Key | Does |
|---|---|
| `Ctrl+A c` | New tab |
| `Ctrl+A n` / `p`, `Ctrl+→` / `Ctrl+←` | Next / previous tab |
| `Ctrl+A 1`…`9` | Go to tab 1–9 |
| `Ctrl+A 0` | Go to tab 10 |
| `Ctrl+A '` | Numbered list of every tab. Type a number (`11`, `12`…) or a name, then `Enter` |
| `Ctrl+A ,` | Rename tab |
| `Ctrl+A &` | Close tab |
| `Ctrl+A <` / `>` | Move tab left / right |

## Panes

| Key | Does | Note |
|---|---|---|
| `Ctrl+A v` or `%` | Split side by side | opens in the same directory |
| `Ctrl+A s` or `"`, `Cmd+S` | Split stacked | `Cmd+S` came from Ghostty |
| `Ctrl+A h` / `k` / `l`, `Ctrl+A ↓` | Focus left / up / right / down | |
| `Shift+Arrows` | Focus in that direction | no prefix |
| `Ctrl+H/J/K/L` | Focus in that direction, like vim-tmux-navigator | in nvim it moves between nvim splits first, then out to Rex panes at the edge |
| `Ctrl+A o` | Next pane | |
| `Ctrl+A j` / `J` | Move pane to another tab (chooser) | join-pane. In your tmux, `j` was join, not focus down |
| `Ctrl+A b` or `!` | Move pane to a new tab | break-pane |
| `Ctrl+A {` / `}` | Move pane up / down, then keep pressing `{` / `}` without the prefix (resize mode) | `bind -r swap-pane` |
| `Ctrl+A z`, `Cmd+B` | Zoom | `Cmd+B` came from Ghostty |
| `Ctrl+A x` | Close pane | |
| `Ctrl+A Space` | Balance splits | closest Rex has to `select-layout -n` |
| `Ctrl+A f` | Undock the current pane into a floating pane; press again in it to dock it back where it was. Does nothing in a tab's only pane | Rex's own Float Pane only undocks |
| `Alt+Cmd+Enter` | Float the pane (Rex default) | |
| `Alt+Cmd+M` | Minimize the floating window, or show it again (Rex default) | |
| `Ctrl+A Shift+M` | Minimize the floating pane you're in, then focus the next open floating pane (the tiled pane only when none are left). Press it again outside a floating pane to reopen the one you minimized last | |
| `Ctrl+A m`, `Alt+Shift+Cmd+Enter` | Minimize all floating panes | |

### Floating panes by number

Rex shows minimized floating panes as pills along the bottom of the tab, with no numbers and no keys. These keys number the floating panes in the current tab, **in the order you opened them**. Opening a pane restores it if it's minimized and focuses it.

| Key | Does |
|---|---|
| `Alt+Cmd+1`…`9` | Open floating pane 1–9 |
| `Ctrl+A Tab` / `Ctrl+A Shift+Tab` | Next / previous floating pane. Keep pressing to go round them |
| `Ctrl+A Shift+F`, `Alt+Cmd+0` | Numbered list of the floating panes, showing each one's program, folder and whether it's minimized. Type a number (10 and up work too) or a name, then `Enter` |
| `Ctrl+A Shift+M` | Minimize the one you're in. Focus moves to the next open floating pane. Press it again from the background pane to reopen the last one you minimized |

The numbers don't change when you minimize, restore or move panes. When you close one, the panes after it move down a number. The list's order can differ from the pills, so use the list when you're unsure which number is which.

### Resizing

Rex has no default resize keys. These come from `init.lua`, and they repeat like tmux's `bind -r`.

1. Press `Ctrl+A Shift+Arrow` (or `Ctrl+A {` / `}`). The pane resizes (or moves) and you're now in **resize mode**.
2. Keep pressing `Shift+Arrow`, plain arrows or `h j k l` to resize by 5%, exactly like tmux's repeat. `Shift+h j k l` resize by 15%. `{` / `}` keep swapping panes. Press `=` to balance.
3. Press `Enter` or `Escape` to leave.

Resize mode ignores every other key, so you can't type into the terminal by mistake while you're in it. Unlike tmux, it doesn't end after a timeout. You leave it yourself.

## Popups (floating panes)

Each popup is a floating pane in the middle of the window. It closes when its program quits, like `display-popup -E`.

| Key | Opens | Size |
|---|---|---|
| `Ctrl+A Ctrl+Y` | lazygit, in the pane's directory | 90% |
| `Ctrl+A Ctrl+R` | yazi, in the pane's directory | 90% |
| `Ctrl+A Ctrl+T` | zsh, in the pane's directory | 75% |
| `Ctrl+A Ctrl+Z` | `nvim ~/.zshrc` | 80% |

To add one, copy a line under `-- Popups` in `init.lua`:

```lua
rex.bind(P .. "ctrl+g", "popup", { command = { "btop" }, w = 0.8, h = 0.8, here = true })
```

`here = true` starts the program in the focused pane's directory. You can also run any popup from the shell: `rex do popup --args '{"command":["lazygit"],"here":true}'`.

### Ctrl+H/J/K/L in Claude, the shell and nvim

Rex catches these keys before the program sees them and moves to the next pane. The one exception is nvim (or vim): Rex lets nvim have the key. nvim moves between its own splits, and when there's no split left in that direction it runs `rex focus` to jump to the next Rex pane. Restart nvim once to load this.

Because Rex takes these keys, programs no longer get them, as with vim-tmux-navigator in tmux. In Claude Code, use `Shift+Enter` for a new line instead of `Ctrl+J`. In the shell, use `clear` instead of `Ctrl+L`. To send one of these keys anyway, run `rex send-key`, or remove its binding in `init.lua`.

## Copy mode and misc

| Key | Does |
|---|---|
| `Ctrl+A [` | Copy mode, Rex's built-in vi-style copy mode |
| `Ctrl+A ]` | Paste |
| `Ctrl+A /` | Find |
| `Ctrl+A :` or `?` | Command palette |
| `Ctrl+A r` | Reload config |

## Ghostty settings

Rex keeps its look in the app's own settings. `init.lua` can't set those directly, so it has an action that applies your Ghostty values to them. Run it once from the palette (**Apply Ghostty Look**) or with `rex do apply_ghostty_look`. It sets the following:

- Font JetBrainsMono Nerd Font Propo (Ghostty calls it `JetBrainsMono NFP`; Rex needs the full name) at 15, ligatures off, font smoothing on
- No theme. Rex keeps its built-in silver-point themes, which give its native frosted glass look. Ghostty's Rose Pine would replace that
- Block cursor that doesn't blink, copy on select, Display P3
- Prefer generated titles: each tab and pane is named after the program running in it (nvim, lazygit, claude…), like tmux's `automatic-rename`
- Inactive panes not faded. Focus follows mouse is turned **off**, so moving the trackpad never changes the focused pane

One setting isn't in the action: pane headers. Set Settings › Interface › Panes › **Pane header behavior** to *Always show* to get a title bar on every pane with its running program.

`Cmd+C`/`Cmd+V` are already Rex defaults. Pane padding is set to 0 by `apply_ghostty_look`. Line height, transparency and scrollback size aren't included. Set those in Rex Settings if you want them.

## workmux

workmux finds Rex on its own through `$REX_BLOCK`, and `zsh/.zshrc` sets `REX_SESSION`. `workmux/config.yaml` works with either backend, so nothing in it needed changing. To let workmux switch you to another session, for example after `workmux add` or from the dashboard, turn on **Settings › Rex Server › Remote Control**.

## Not carried over

- **Status bar and choose-tree format.** Rex draws its own tabs, sidebar and agent status.
- **tmux-resurrect and continuum.** The Rex server keeps sessions alive. `workmux resurrect` covers worktree windows.
- **Marked panes, pane numbers, last-pane and last-window, refresh-client (`R`).** Rex has no equivalents.

Sources: [Configuration](https://www.superlogical.com/rex/docs/customize/config), [Key Sequences](https://www.superlogical.com/rex/docs/customize/key-sequences), [Key Modes](https://www.superlogical.com/rex/docs/customize/key-modes), [Custom Actions](https://www.superlogical.com/rex/docs/customize/actions), [Lua API](https://www.superlogical.com/rex/docs/reference/lua), [workmux Rex guide](https://workmux.dev/guide/rex/).
