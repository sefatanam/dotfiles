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

-- tmux "bind -r Prefix { / }": swap once, then stay in resize mode so { and } keep
-- swapping without the prefix (and arrows keep resizing), like tmux's repeat.
rex.action{
  name  = "move_repeat",
  title = "Move Pane (repeatable)",
  category = "Pane",
  args  = { direction = "string" },
  run   = function(ctx, args)
    rex.client.queue("pane.move", { direction = args.direction })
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
    -- 2px inset so text doesn't touch the pane edge (compact panes have no frame)
    q("client.setting.interface.pane_padding.horizontal", { value = 2 })
    q("client.setting.interface.pane_padding.vertical", { value = 2 })
    q("client.setting.interface.pane_padding.color", { value = "always" })  -- any leftover sub-cell gap takes the program's bg
    q("client.setting.interface.active_panes.active_border", { value = false })
    -- Compact pane surfaces: drops the inset frame/gap Rex draws around each pane
    q("client.setting.interface.panes.density", { value = "compact" })
    -- tmux automatic-rename (#{pane_current_command}): name tabs/panes after the running program
    q("client.setting.terminal.titles.prefer_generated", { value = true })
  end,
}

-- Floating panes by number -----------------------------------------------------
-- Rex shows minimized floating panes as unnumbered pills with no keys. These number the
-- floating panes in the current tab in the order they were made (layer IDs are
-- time-ordered), so a number doesn't change when panes are raised or minimized.

-- The current tab's window and its floating layers, numbered 1..n.
-- The tab (window) the action runs in and the layer of the focused pane. Rex doesn't
-- always pass the focused pane (ctx.block_id is nil then), so fall back to the session's
-- active tab and the pane focused in it, or floating-pane keys did nothing in that tab.
local function current_tab(ctx)
  local v = rex.session.view{}
  local windows = v and v.windows or {}
  local function layer_of(w, block_id)
    for _, layer in ipairs(w.layers or {}) do
      for _, b in ipairs(layer.blocks or {}) do
        if b.block_id == block_id then return layer end
      end
    end
  end
  if ctx.block_id then
    for _, w in ipairs(windows) do
      local layer = layer_of(w, ctx.block_id)
      if layer then return w, layer end
    end
  end
  for _, w in ipairs(windows) do
    if w.window_id == (ctx.window_id or v.active_window_id) then
      return w, layer_of(w, w.focused_block_id)
    end
  end
  if #windows == 1 then return windows[1], layer_of(windows[1], windows[1].focused_block_id) end
end

local function floating_layers(ctx)
  local w, current = current_tab(ctx)
  if not w then return {}, nil end
  local list = {}
  for _, layer in ipairs(w.layers or {}) do
    if layer.kind == "floating" then list[#list + 1] = layer end
  end
  table.sort(list, function(a, b) return a.layer_id < b.layer_id end)
  return list, current and current.layer_id
end

-- Alt+Cmd+Enter: dock / undock, like Rex's own Float Pane but both ways. A tiled pane
-- floats out of its split; pressing it again in that floating pane docks it back where
-- it was (beside its old neighbour, same side and direction). Rex has no "dock" action,
-- so this uses session.move_block. In a tab with only one pane it opens a new floating
-- pane instead, as the old float-or-new binding did.
local undocked_from = {}   -- block_id -> { anchor, direction, side, ratio }

local function first_block(node)
  if node.block_id then return node.block_id end
  if node.split then return first_block(node.split.before) end
end

-- Where block_id sits in a layout tree: its sibling's first block, and how to put it back.
local function dock_spot(node, block_id)
  local sp = node and node.split
  if not sp then return nil end
  if sp.before.block_id == block_id then
    return { anchor = first_block(sp.after), direction = sp.direction, side = "before", ratio = sp.ratio }
  elseif sp.after.block_id == block_id then
    return { anchor = first_block(sp.before), direction = sp.direction, side = "after", ratio = sp.ratio }
  end
  return dock_spot(sp.before, block_id) or dock_spot(sp.after, block_id)
end

rex.action{
  name  = "float_toggle",
  title = "Float / Dock Pane",
  category = "Pane",
  run   = function(ctx, args)
    local w, layer = current_tab(ctx)
    if not (w and layer) then return end
    local block_id = ctx.block_id or w.focused_block_id
    if layer.kind == "tiled" then
      -- A lone pane has nothing to dock back beside, so open a new floating pane instead.
      if #layer.blocks < 2 then
        rex.client.queue("pane.new_floating")
        return
      end
      undocked_from[block_id] = dock_spot(layer.layout, block_id)
      rex.client.queue("pane.float")
      return
    end
    -- Floating: dock beside the old neighbour if it is still tiled here, else any tiled pane.
    local tiled = {}
    for _, l in ipairs(w.layers or {}) do
      if l.kind == "tiled" then
        for _, b in ipairs(l.blocks or {}) do tiled[b.block_id] = true end
      end
    end
    local spot = undocked_from[block_id]
    if not (spot and tiled[spot.anchor]) then
      spot = { anchor = next(tiled) }
      for _, l in ipairs(w.layers or {}) do
        if l.kind == "tiled" then spot.anchor = first_block(l.layout) or spot.anchor end
      end
    end
    if not spot.anchor then return end
    local _, err = rex.session.move_block{
      block_id = block_id, anchor_block_id = spot.anchor,
      direction = spot.direction, side = spot.side,
      ratio = spot.ratio,
    }
    if err then error(tostring(err)) end
    undocked_from[block_id] = nil
  end,
}

-- "lazygit ~/.dotfiles": the program and folder of a floating pane, like Rex's own pills.
local function layer_title(layer)
  local b = layer.blocks and layer.blocks[1]
  if not b then return "empty" end
  local proc = rex.block.call(TERMINAL, "process", { block_id = b.block_id })
  local fg = proc and proc.foreground
  if not fg then return b.label or "pane" end
  local dir = (fg.cwd or ""):gsub("^" .. HOME:gsub("%p", "%%%0"), "~")
  return fg.name .. "  " .. dir
end

local function show_layer(layer)
  local _, err = rex.session.set_layer_state{ layer_id = layer.layer_id, state = "normal", focus = true }
  if err ~= nil then error(err, 0) end
end

-- After a rex.ui.pick list closes, the app puts focus back on the pane it was opened
-- from, undoing show_layer's focus. Focus the pane again a moment later, from a detached
-- `rex focus` that outlives the action.
local REX_CLI = HOME .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
local function focus_after_pick(ctx, layer)
  local b = layer.blocks and layer.blocks[1]
  if not b then return end
  local fh, cli = io.open(REX_CLI, "r"), "rex"
  if fh then fh:close(); cli = REX_CLI end
  rex.exec.start({ "/bin/sh", "-c", 'sleep 0.3; exec "$0" focus -s "$1" "$2"', cli, ctx.session_id, b.block_id },
                 { detach = true, stdout = false, stderr = false })
end

-- Alt+Cmd+M: Rex's own minimize sends focus back to the tiled pane even when other
-- floating panes are still open. Minimize, then focus the top visible floating pane
-- (session.view lists a window's layers back to front), and only fall back to the
-- tiled pane when none is left open.
rex.action{
  name  = "float_minimize",
  title = "Minimize / Reopen Floating Pane",
  category = "Pane",
  run   = function(ctx, args)
    local w, current = current_tab(ctx)
    if not w then return end
    -- The last pane minimized in each tab, so pressing the key again outside a floating
    -- pane brings that one back (a toggle).
    local memo = (os.getenv("TMPDIR") or "/tmp/") .. "rex-last-minimized-" .. w.window_id:gsub("%W", "")
    if not current or current.kind ~= "floating" then
      local f = io.open(memo); local last = f and f:read("*l"); if f then f:close() end
      local pick
      for _, layer in ipairs(w.layers or {}) do
        if layer.kind == "floating" and layer.state == "minimized" then
          if layer.layer_id == last or not (pick and pick.layer_id == last) then pick = layer end
        end
      end
      if pick then show_layer(pick) end
      return
    end
    local _, err = rex.session.set_layer_state{ layer_id = current.layer_id, state = "minimized" }
    if err ~= nil then error(err, 0) end
    local f = io.open(memo, "w"); if f then f:write(current.layer_id); f:close() end
    local top
    for _, layer in ipairs(w.layers) do
      if layer.kind == "floating" and layer.layer_id ~= current.layer_id
         and layer.state ~= "minimized" then top = layer end
    end
    if top then show_layer(top) end
  end,
}

rex.action{
  name  = "float_goto",
  title = "Go to Floating Pane N",
  category = "Pane",
  args  = { index = "integer" },
  run   = function(ctx, args)
    local list = floating_layers(ctx)
    local layer = list[args.index]
    if not layer then error("no floating pane " .. args.index .. " in this tab (" .. #list .. " open)", 0) end
    show_layer(layer)
  end,
}

rex.action{
  name  = "float_cycle",
  title = "Next / Previous Floating Pane",
  category = "Pane",
  args  = { step = "integer" },
  run   = function(ctx, args)
    local list, current = floating_layers(ctx)
    if #list == 0 then error("no floating panes in this tab", 0) end
    local at = 0
    for i, layer in ipairs(list) do if layer.layer_id == current then at = i end end
    if at == 0 and args.step < 0 then at = 1 end
    show_layer(list[(at - 1 + args.step) % #list + 1])
  end,
}

rex.action{
  name  = "float_pick",
  title = "Pick a Floating Pane…",
  category = "Pane",
  run   = function(ctx, args)
    local list = floating_layers(ctx)
    if #list == 0 then error("no floating panes in this tab", 0) end
    local items = {}
    for i, layer in ipairs(list) do
      items[i] = { id = layer.layer_id, title = i .. "   " .. layer_title(layer), icon = "terminal",
                   detail = layer.state == "minimized" and "minimized" or "open" }
    end
    local id = rex.ui.pick{ title = "Floating panes", placeholder = "Type a number or name", items = items }
    if id == nil then return end
    for _, layer in ipairs(list) do
      if layer.layer_id == id then show_layer(layer); focus_after_pick(ctx, layer) end
    end
  end,
}

-- Tabs past 9: a numbered list of every tab in the session (tmux: prefix ').
rex.action{
  name  = "tab_pick",
  title = "Pick a Tab by Number…",
  category = "Tab",
  run   = function(ctx, args)
    local v = rex.session.view{}
    local items = {}
    for i, w in ipairs(v and v.windows or {}) do
      local name = w.label or ""
      local fb = w.focused_block_id
      if fb then
        local proc = rex.block.call(TERMINAL, "process", { block_id = fb })
        local fg = proc and proc.foreground
        if fg then name = fg.name .. "  " .. (fg.cwd or ""):gsub("^" .. HOME:gsub("%p", "%%%0"), "~") end
      end
      items[i] = { id = tostring(i), title = i .. "   " .. name, icon = "terminal" }
    end
    local id = rex.ui.pick{ title = "Tabs", placeholder = "Type a number or name", items = items }
    if id == nil then return end
    rex.client.queue("client.tab.goto", { index = tonumber(id) })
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
rex.bind(P .. "0", "client.tab.goto", { index = 10 })  -- tab 10
rex.bind(P .. "'", "tab_pick")                        -- tmux select-window prompt: any tab by number
-- rex.bind("ctrl+left", "client.tab.previous")          -- bind -n C-Left
rex.bind("ctrl+left", "client.tab.previous")  -- migrated: ~/.tmux.conf:40
-- rex.bind("ctrl+right", "client.tab.next")             -- bind -n C-Right
rex.bind("ctrl+right", "client.tab.next")  -- migrated: ~/.tmux.conf:41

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

-- rex.bind("shift+left", "pane.focus.left")      -- bind -n S-Arrows
rex.bind("shift+left", "pane.focus", { direction = "left" })  -- migrated: ~/.tmux.conf:44
-- rex.bind("shift+down", "pane.focus.down")
rex.bind("shift+down", "pane.focus", { direction = "down" })  -- migrated: ~/.tmux.conf:45
-- rex.bind("shift+up", "pane.focus.up")
rex.bind("shift+up", "pane.focus", { direction = "up" })  -- migrated: ~/.tmux.conf:46
-- rex.bind("shift+right", "pane.focus.right")
rex.bind("shift+right", "pane.focus", { direction = "right" })  -- migrated: ~/.tmux.conf:47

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
rex.bind(P .. "shift+[", "move_repeat", { direction = "up" })    -- {  bind -r swap-pane -U
rex.bind(P .. "shift+]", "move_repeat", { direction = "down" })  -- }  bind -r swap-pane -D
rex.bind(P .. "b", "pane.move_to_new_tab")     -- break-pane
rex.bind(P .. "shift+1", "pane.move_to_new_tab") -- !
rex.bind(P .. "f", "float_toggle")            -- float / dock the pane
-- alt+cmd+enter: Rex default (Float Pane). Ctrl+A f is the float/dock toggle.
rex.bind(P .. "m", "pane.minimize_all_floating")
rex.bind(P .. "tab", "float_cycle", { step = 1 })         -- next floating pane (restores it)
rex.bind(P .. "shift+tab", "float_cycle", { step = -1 })  -- previous floating pane
rex.bind(P .. "shift+f", "float_pick")                    -- numbered list, for 10 and up
for i = 1, 9 do                                           -- floating pane 1-9, restored and focused
  rex.bind("alt+cmd+" .. i, "float_goto", { index = i })
end
rex.bind("alt+cmd+0", "float_pick")
-- alt+cmd+m and alt+shift+cmd+enter: Rex defaults (minimize one / all floating panes).
rex.bind(P .. "shift+m", "float_minimize")  -- minimize, focus next floating pane; again reopens the last one

-- Resize mode, also tmux's bind -r repeat: after Ctrl+A Shift+Arrow or Ctrl+A { / },
-- keep pressing the same keys without the prefix. Arrows, h j k l and Shift+Arrow resize
-- by 5 (Shift+Arrow is exactly the tmux key), Shift+h j k l by 15, { } swap, = balances.
for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("resize/" .. key, "pane.resize", { direction = dir, amount = 5 })
  rex.bind("resize/shift+" .. key, "pane.resize", { direction = dir, amount = 15 })
end
for _, dir in ipairs({ "left", "down", "up", "right" }) do
  rex.bind("resize/" .. dir, "pane.resize", { direction = dir, amount = 5 })
  rex.bind("resize/shift+" .. dir, "pane.resize", { direction = dir, amount = 5 })
end
rex.bind("resize/shift+[", "pane.move", { direction = "up" })
rex.bind("resize/shift+]", "pane.move", { direction = "down" })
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
-- rex.bind("ctrl+down", "session.switch")         -- bind -n C-Down choose-session
rex.bind("ctrl+down", "session.switch")  -- migrated: ~/.tmux.conf:187
-- rex.bind("ctrl+up", "pane.go_to")               -- bind -n C-Up choose-tree
rex.bind("ctrl+up", "session.switch")  -- migrated: ~/.tmux.conf:188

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

-- =============================================================================
-- Migrated from Ghostty (~/.config/ghostty/config) — 2026-12-12
-- =============================================================================
rex.bind("cmd+c", "pane.copy")   -- :54 super+c=copy_to_clipboard
rex.bind("cmd+v", "pane.paste")  -- :55 super+v=paste_from_clipboard

-- WezTerm (~/.wezterm.lua): no key bindings to migrate.
-- Alacritty (~/.config/alacritty/alacritty.toml): its two bindings have no Rex counterpart.
