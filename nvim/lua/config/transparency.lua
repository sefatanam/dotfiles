-- Transparent mode (see CONTEXT.md): follow the on/off state written by the
-- `transparency` command. When on, the editor background and gutter stop being painted
-- so Ghostty's blur shows through; floats and the completion menu stay solid so they
-- remain readable. The snacks explorer is the sidebar, so it follows the editor
-- background, not the float panels. The state file is watched, so switching applies to
-- running sessions without a restart.
--
-- This works on top of whatever colorscheme is active (normally `terminal`, see
-- config/termtheme.lua): it runs after every ColorScheme and clears backgrounds there.

local M = {}

function M.state_file()
  local state_home = os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")
  return state_home .. "/transparent-mode"
end

-- Mirrors the command: anything but a first line of exactly "on" is off.
function M.enabled()
  local f = io.open(M.state_file(), "r")
  if not f then
    return false
  end
  local first = f:read("*l")
  f:close()
  return first == "on"
end

-- The gutter is painted a shade off the editor background; it goes clear too.
local gutter_groups = {
  "SignColumn", "LineNr", "LineNrAbove", "LineNrBelow", "CursorLineNr",
  "CursorLineSign", "CursorLineFold", "FoldColumn",
  "StatusLine", "StatusLineNC", "TabLineFill", "WinBar", "WinBarNC", "WinSeparator", "VertSplit",
}
local gutter_patterns = { "Sign", "^GitSigns", "^MiniDiff" }

local function is_gutter(name)
  if vim.tbl_contains(gutter_groups, name) then
    return true
  end
  for _, p in ipairs(gutter_patterns) do
    if name:find(p) then
      return true
    end
  end
  return false
end

local function clear_backgrounds()
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local editor_bg = normal.bg
  local gutter_bg = vim.api.nvim_get_hl(0, { name = "SignColumn", link = false }).bg
  for name, hl in pairs(vim.api.nvim_get_hl(0, {})) do
    if not hl.link and hl.bg and (hl.bg == editor_bg or (hl.bg == gutter_bg and is_gutter(name))) then
      hl.bg = nil
      hl.ctermbg = nil
      vim.api.nvim_set_hl(0, name, hl)
    end
  end
end

local function on_colorscheme()
  if M.enabled() then
    clear_backgrounds()
  end
  vim.api.nvim_set_hl(0, "SnacksSidebar", M.enabled() and { bg = "NONE" } or { link = "NormalFloat" })
end

-- Re-run the colorscheme so turning transparency off brings the backgrounds back.
function M.apply()
  local current = vim.g.colors_name
  if current then
    vim.cmd.colorscheme(current)
  end
end

-- Point a window's background groups at SnacksSidebar, keeping its other mappings.
function M.sidebar_winhl(winhl)
  local out = winhl:gsub("(Normal%a*):[%w_]+", function(group)
    if group == "Normal" or group == "NormalNC" or group == "NormalFloat" then
      return group .. ":SnacksSidebar"
    end
  end)
  return out
end

-- Called from the explorer's on_show: snacks builds the windows' highlights itself
-- and ignores a configured winhighlight, so rewrite them once they exist.
function M.sidebar(picker)
  local wins = vim.tbl_values(picker.layout.box_wins)
  vim.list_extend(wins, { picker.list.win, picker.input.win })
  for _, win in ipairs(wins) do
    if win:valid() then
      vim.wo[win.win].winhighlight = M.sidebar_winhl(vim.wo[win.win].winhighlight)
    end
  end
end

-- The command replaces the file with a rename, so watch the directory, not the file.
local function watch()
  local file = M.state_file()
  local dir, name = vim.fs.dirname(file), vim.fs.basename(file)
  vim.fn.mkdir(dir, "p")
  local handle = vim.uv.new_fs_event()
  if not handle then
    return
  end
  handle:start(dir, {}, function(err, changed)
    if not err and changed == name then
      vim.schedule(M.apply)
    end
  end)
end

function M.setup()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("TransparentMode", { clear = true }),
    callback = on_colorscheme,
  })
  on_colorscheme()
  watch()
end

return M
