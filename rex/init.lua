-- Rex config: my tmux + Ghostty setup, converted.
-- Source of truth for the keys: tmux/.tmux.conf (prefix Ctrl+A) and ghostty/config.
-- ~/.config/rex is a symlink to this directory, so after editing run:
--   rex config check && rex config reload
-- Cheat sheet: KEYBINDINGS.md

local P        = "ctrl+a>"                 -- tmux: set -g prefix C-a
local TERMINAL = "com.superlogical.terminal"
local SHELL    = "com.superlogical.terminal.shell"
local HOME     = os.getenv("HOME") or ""

-- Helpers ---------------------------------------------------------------------

-- Working directory of the focused pane (tmux: #{pane_current_path}).
-- pwd needs the shell to report it (OSC 7); the foreground process's cwd is the fallback.
local function pane_cwd(ctx)
  if not ctx.block_id then return nil end
  local p = rex.block.call(TERMINAL, "pwd", { block_id = ctx.block_id })
  if p and (p.path or p.pwd or p.cwd) then return p.path or p.pwd or p.cwd end
  local proc = rex.block.call(TERMINAL, "process", { block_id = ctx.block_id })
  return proc and proc.foreground and proc.foreground.cwd or nil
end

-- tmux display-popup: a centred floating pane. It closes when the program exits (-E).
rex.action{
  name  = "popup",
  title = "Popup: Run in Floating Pane",
  category = "Popups",
  args  = { command = "array?", w = "number?", h = "number?", here = "boolean?", label = "string?" },
  run   = function(ctx, args)
    local w, h = args.w or 0.8, args.h or 0.8
    local options = {}
    if args.command then options.command = args.command end
    if args.here then options.cwd = pane_cwd(ctx) end
    local r, err = rex.session.new_layer{
      bounds = { (1 - w) / 2, (1 - h) / 2, w, h },
      focus  = true,
      layout = rex.layout.block{ flavor = SHELL, label = args.label, options = options },
    }
    if err ~= nil then error(err, 0) end
    return r
  end,
}

-- tmux "Prefix C-n": prompt for a name, create the session, switch to it.
rex.action{
  name  = "session_new_named",
  title = "New Named Session…",
  category = "Session",
  run   = function(ctx, args)
    local name = rex.ui.input{ title = "New session name", confirm = "Create session" }
    if name == nil or name:match("^%s*$") then return end
    local s, err = rex.call("session.create", {
      label = name,
      initial_windows = { { layout = rex.layout.block{ flavor = SHELL } } },
    })
    if err ~= nil then error(err, 0) end
    rex.client.queue("session.select", { session_id = s.session_id })
  end,
}

-- tmux "Prefix C-b": workmux sidebar. workmux finds Rex through REX_BLOCK/REX_SESSION.
rex.action{
  name  = "workmux_sidebar",
  title = "workmux: Toggle Sidebar",
  category = "workmux",
  run   = function(ctx, args)
    local r, err = rex.exec({ "workmux", "sidebar" }, {
      env = { REX_BLOCK = ctx.block_id, REX_SESSION = ctx.session_id,
              PATH = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin" },
      timeout = 20,
    })
    if r == nil then error(err, 0) end
    if not r.ok then error(r.stderr ~= "" and r.stderr or r.stdout, 0) end
  end,
}

-- tmux "Prefix d": stop the VPN running in the session labelled "vpn" (two Ctrl+C),
-- then hide Rex. There is no detach: the Rex server keeps every session alive anyway.
rex.action{
  name  = "vpn_stop_and_hide",
  title = "Stop VPN and Hide Rex",
  category = "Session",
  run   = function(ctx, args)
    local list = rex.call("session.list") or { sessions = {} }
    for _, s in ipairs(list.sessions or {}) do
      if s.label == "vpn" then
        local blocks = rex.call("session.list_blocks", { session_id = s.session_id }) or {}
        for _, b in ipairs(blocks.blocks or {}) do
          rex.block.call(TERMINAL, "write", { block_id = b.block_id, data = "\3" })
        end
      end
    end
    rex.client.queue("client.visibility.toggle")
  end,
}

-- tmux "bind -r Prefix S-Arrow": resize once, then stay in resize mode so the next
-- arrows keep resizing without the prefix. Enter/Escape (or any prefix key) leaves.
rex.mode("resize", { exclusive = true })
rex.action{
  name  = "resize_repeat",
  title = "Resize Pane (repeatable)",
  category = "Pane",
  args  = { direction = "string", amount = "number?" },
  run   = function(ctx, args)
    rex.client.queue("pane.resize", { direction = args.direction, amount = args.amount or 5 })
    rex.client.queue("client.mode.enter", { name = "resize" })
  end,
}

-- Ghostty look (ghostty/config) applied to Rex's own settings. Run once from the
-- palette ("Apply Ghostty Look") or `rex do apply_ghostty_look`.
rex.action{
  name  = "apply_ghostty_look",
  title = "Apply Ghostty Look",
  category = "Appearance",
  run   = function(ctx, args)
    local q = rex.client.queue
    q("client.setting.terminal.typography.font", { value = "JetBrainsMono Nerd Font Propo" })  -- ghostty: JetBrainsMono NFP
    q("client.setting.terminal.typography.size", { value = 15 })
    q("client.setting.terminal.advanced_fonts.ligatures", { value = false })  -- font-feature = -liga
    q("client.setting.terminal.advanced_fonts.smoothing", { value = true })   -- font-thicken
    -- No theme on purpose: Rex's built-in silver-point themes give its native frosted
    -- glass look, and setting Ghostty's Rose Pine here replaced it.
    q("client.setting.terminal.cursor.style", { value = "block" })
    q("client.setting.terminal.cursor.blink", { value = "off" })
    q("client.setting.terminal.selection.copy_on_select", { value = true })
    q("client.setting.terminal.colors.display_p3", { value = true })        -- window-colorspace
    -- Ghostty had focus-follows-mouse on; off here on purpose (no focus change on trackpad move)
    q("client.setting.interface.splits_focus.focus_follows_mouse", { value = false })
    q("client.setting.interface.active_panes.fade", { value = "off" })      -- unfocused-split-opacity = 1
    -- tmux automatic-rename (#{pane_current_command}): name tabs/panes after the running program
    q("client.setting.terminal.titles.prefer_generated", { value = true })
  end,
}

-- Alt+Cmd+Enter: Rex's default is Float Pane, which moves the current pane out of its
-- split. In a tab with only one pane there is nothing to float and the key seems dead,
-- so with a single tiled pane (or when already floating) open a new floating pane instead.
rex.action{
  name  = "float_or_new",
  title = "Float Pane, or New Floating Pane",
  category = "Pane",
  run   = function(ctx, args)
    local v = rex.session.view{}
    for _, w in ipairs(v and v.windows or {}) do
      for _, layer in ipairs(w.layers or {}) do
        for _, b in ipairs(layer.blocks or {}) do
          if b.block_id == ctx.block_id then
            if layer.kind == "tiled" and #layer.blocks > 1 then
              rex.client.queue("pane.float")
            else
              rex.client.queue("pane.new_floating")
            end
            return
          end
        end
      end
    end
    rex.client.queue("pane.new_floating")
  end,
}

-- Prefix ----------------------------------------------------------------------

-- Ctrl+A Ctrl+A sends a literal Ctrl+A (readline: start of line)
rex.bind(P .. "ctrl+a", "pane.send_key", { key = "ctrl+a" })

-- Config / misc ---------------------------------------------------------------
rex.bind(P .. "r", "client.config.reload")          -- tmux: source-file ~/.tmux.conf
rex.bind(P .. "shift+;", "client.palette.toggle")   -- :  command prompt
rex.bind(P .. "shift+/", "client.palette.toggle")   -- ?  list keys
rex.bind(P .. "d", "vpn_stop_and_hide")             -- detach (+ stop vpn)

-- Windows (Rex: tabs) ---------------------------------------------------------
rex.bind(P .. "c", "client.tab.new")
rex.bind(P .. "n", "client.tab.next")
rex.bind(P .. "p", "client.tab.previous")
rex.bind(P .. ",", "client.tab.rename")
rex.bind(P .. "shift+7", "client.tab.close")          -- &
rex.bind(P .. "shift+,", "client.tab.move.backward")  -- <  swap-window -t -1
rex.bind(P .. "shift+.", "client.tab.move.forward")   -- >  swap-window -t +1
for i = 1, 9 do                                       -- base-index 1
  rex.bind(P .. tostring(i), "client.tab.goto", { index = i })
end
rex.bind("ctrl+left", "client.tab.previous")          -- bind -n C-Left
rex.bind("ctrl+right", "client.tab.next")             -- bind -n C-Right

-- Panes -----------------------------------------------------------------------
-- Rex splits already start in the current pane's directory (tmux -c pane_current_path)
rex.bind(P .. "v", "pane.split.right")
rex.bind(P .. "s", "pane.split.down")
rex.bind(P .. "shift+5", "pane.split.right")   -- %
rex.bind(P .. "shift+'", "pane.split.down")    -- "

rex.bind(P .. "h", "pane.focus.left")
rex.bind(P .. "k", "pane.focus.up")
rex.bind(P .. "l", "pane.focus.right")
-- Prefix j is join-pane in your tmux (its later bind overrides select-pane -D).
rex.bind(P .. "j", "pane.move_to_tab")         -- join-pane -h via chooser
rex.bind(P .. "shift+j", "pane.move_to_tab")   -- join-pane -v via chooser
rex.bind(P .. "down", "pane.focus.down")       -- focus down still on Prefix ↓
rex.bind(P .. "o", "pane.focus_next")
rex.bind(P .. "shift+left", "resize_repeat", { direction = "left" })
rex.bind(P .. "shift+down", "resize_repeat", { direction = "down" })
rex.bind(P .. "shift+up", "resize_repeat", { direction = "up" })
rex.bind(P .. "shift+right", "resize_repeat", { direction = "right" })

rex.bind("shift+left", "pane.focus.left")      -- bind -n S-Arrows
rex.bind("shift+down", "pane.focus.down")
rex.bind("shift+up", "pane.focus.up")
rex.bind("shift+right", "pane.focus.right")

rex.bind(P .. "x", "pane.close")
-- vim-tmux-navigator: Ctrl+H/J/K/L moves between Rex panes from anywhere (Claude,
-- shell, lazygit...). When (n)vim is focused the key goes to vim instead, and vim
-- calls `rex focus <dir>` itself when it's already at its edge split
-- (nvim/lua/plugins/tmux-navigator.lua).
local VIM = { nvim = true, vim = true, vi = true, view = true }
for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("ctrl+" .. key, function(ctx, ev)
    if ctx.block_id then
      local proc = rex.block.call(TERMINAL, "process", { block_id = ctx.block_id })
      local fg = proc and proc.foreground
      if fg and VIM[fg.name] then return false end   -- let vim have the key
    end
    rex.session.focus_direction{ direction = dir }
    return true
  end)
end

rex.bind(P .. "z", "pane.zoom")
rex.bind(P .. "space", "pane.balance")         -- select-layout -n (closest match)
rex.bind(P .. "shift+[", "pane.move.up")       -- {  swap-pane -U
rex.bind(P .. "shift+]", "pane.move.down")     -- }  swap-pane -D
rex.bind(P .. "b", "pane.move_to_new_tab")     -- break-pane
rex.bind(P .. "shift+1", "pane.move_to_new_tab") -- !
rex.bind(P .. "f", "float_or_new")            -- float the pane (or open a new floating one)
rex.bind("alt+cmd+enter", "float_or_new")      -- Rex default key, made to work in a one-pane tab
rex.bind(P .. "m", "pane.minimize_all_floating")

-- Resize mode: arrows / hjkl, Shift for bigger steps, = balances
for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right",
                        left = "left", down = "down", up = "up", right = "right" }) do
  rex.bind("resize/" .. key, "pane.resize", { direction = dir, amount = 5 })
  rex.bind("resize/shift+" .. key, "pane.resize", { direction = dir, amount = 15 })
end
rex.bind("resize/=", "pane.balance")
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/escape", "client.mode.exit")

-- Sessions --------------------------------------------------------------------
rex.bind(P .. "ctrl+n", "session_new_named")    -- popup: new session name
rex.bind(P .. "ctrl+j", "session.switch")       -- popup: fzf session switcher
rex.bind(P .. "shift+9", "session.previous")    -- (
rex.bind(P .. "shift+0", "session.next")        -- )
rex.bind(P .. "shift+4", "session.rename")      -- $
rex.bind(P .. "w", "pane.go_to")                -- choose-tree
rex.bind(P .. "ctrl+b", "workmux_sidebar")      -- run-shell "workmux sidebar"
rex.bind("ctrl+down", "session.switch")         -- bind -n C-Down choose-session
rex.bind("ctrl+up", "pane.go_to")               -- bind -n C-Up choose-tree

-- Popups (display-popup) ------------------------------------------------------
rex.bind(P .. "ctrl+y", "popup", { command = { "lazygit" }, w = 0.9, h = 0.9, here = true, label = "lazygit" })
rex.bind(P .. "ctrl+r", "popup", { command = { "yazi" }, w = 0.9, h = 0.9, here = true, label = "yazi" })
rex.bind(P .. "ctrl+t", "popup", { w = 0.75, h = 0.75, here = true, label = "shell" })
rex.bind(P .. "ctrl+z", "popup", { command = { "nvim", HOME .. "/.zshrc" }, w = 0.8, h = 0.8, label = "zshrc" })

-- Copy mode (mode-keys vi) ----------------------------------------------------
rex.bind(P .. "[", "pane.copy_mode.enter")
rex.bind(P .. "]", "pane.paste")
rex.bind(P .. "/", "client.find.open")

-- Ghostty keybinds that drove tmux --------------------------------------------
rex.bind("cmd+b", "pane.zoom")        -- ghostty: cmd+b sent C-a z
rex.bind("cmd+s", "pane.split.down")  -- ghostty: cmd+s sent C-a s
