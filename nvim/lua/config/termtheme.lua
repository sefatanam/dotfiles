-- Terminal theme: Neovim's colours come from the terminal it runs in. The terminal is
-- asked for its 16 ANSI colours (OSC 4) and its foreground/background (OSC 10/11);
-- those are turned into a base16 palette and handed to mini.base16. Whatever theme
-- Ghostty or Rex shows, light or dark, Neovim matches it.
--
-- The last palette is cached so startup paints the right colours before the terminal
-- has answered. The terminal is asked again on focus and when Neovim notices the
-- background change (e.g. Ghostty following the system's light/dark switch), and
-- :TermTheme asks on demand.
--
-- A terminal that answers OSC 4 but not OSC 10/11 gets ANSI 0 and 7 as bg and fg.

local M = {}

local cache_file = vim.fn.stdpath("state") .. "/termtheme.json"

-- Used only on a first run before the terminal has ever answered (Rose Pine).
local fallback = {
  bg = "#191724",
  fg = "#e0def4",
  ansi = {
    "#26233a", "#eb6f92", "#31748f", "#f6c177", "#9ccfd8", "#c4a7e7", "#ebbcba", "#e0def4",
    "#6e6a86", "#eb6f92", "#31748f", "#f6c177", "#9ccfd8", "#c4a7e7", "#ebbcba", "#e0def4",
  },
}

---------------------------------------------------------------------------
-- Colour maths
---------------------------------------------------------------------------

local function to_rgb(hex)
  return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
end

local function to_hex(r, g, b)
  local function c(v)
    return math.max(0, math.min(255, math.floor(v + 0.5)))
  end
  return string.format("#%02x%02x%02x", c(r), c(g), c(b))
end

-- a mixed toward b by t (0 = a, 1 = b)
local function mix(a, b, t)
  local r1, g1, b1 = to_rgb(a)
  local r2, g2, b2 = to_rgb(b)
  return to_hex(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)
end

local function luminance(hex)
  local function ch(v)
    v = v / 255
    return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
  end
  local r, g, b = to_rgb(hex)
  return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)
end

local function contrast(a, b)
  local la, lb = luminance(a), luminance(b)
  if la < lb then
    la, lb = lb, la
  end
  return (la + 0.05) / (lb + 0.05)
end

-- Pull an accent away from the background until it is readable on it.
local function readable(color, bg, fg, min)
  local out = color
  for i = 1, 10 do
    if contrast(out, bg) >= min then
      break
    end
    out = mix(color, fg, i * 0.1)
  end
  return out
end

---------------------------------------------------------------------------
-- Palette
---------------------------------------------------------------------------

function M.is_dark(theme)
  return luminance(theme.bg) < 0.18
end

-- ANSI colours (1-indexed: ansi[1] is colour 0) -> base16 roles.
function M.base16(theme)
  local bg, fg, a = theme.bg, theme.fg, theme.ansi
  local function accent(c)
    return readable(c, bg, fg, 3)
  end
  -- ANSI 8 (bright black) is the theme's own comment grey when it is readable.
  local comment = contrast(a[9], bg) >= 2.5 and a[9] or mix(bg, fg, 0.45)
  return {
    base00 = bg,
    base01 = mix(bg, fg, 0.07), -- floats, statusline, cursorline
    base02 = mix(bg, fg, 0.16), -- selection
    base03 = comment,
    base04 = mix(bg, fg, 0.6), -- line numbers, dim text
    base05 = fg,
    base06 = mix(fg, M.is_dark(theme) and "#ffffff" or "#000000", 0.1),
    base07 = mix(fg, M.is_dark(theme) and "#ffffff" or "#000000", 0.2),
    base08 = accent(a[2]), -- red: variables, tags, errors
    base09 = accent(mix(a[2], a[4], 0.5)), -- orange: numbers, constants
    base0A = accent(a[4]), -- yellow: types, search
    base0B = accent(a[3]), -- green: strings
    base0C = accent(a[7]), -- cyan: regex, escapes
    base0D = accent(a[5]), -- blue: functions
    base0E = accent(a[6]), -- magenta: keywords
    base0F = accent(a[10]), -- bright red: delimiters, deprecated
  }
end

---------------------------------------------------------------------------
-- Cache
---------------------------------------------------------------------------

local function valid(theme)
  if type(theme) ~= "table" or type(theme.bg) ~= "string" or type(theme.fg) ~= "string" then
    return false
  end
  if type(theme.ansi) ~= "table" or #theme.ansi ~= 16 then
    return false
  end
  return true
end

local function read_cache()
  local f = io.open(cache_file, "r")
  if not f then
    return nil
  end
  local ok, theme = pcall(vim.json.decode, f:read("*a"))
  f:close()
  return ok and valid(theme) and theme or nil
end

local function write_cache(theme)
  vim.fn.mkdir(vim.fs.dirname(cache_file), "p")
  local f = io.open(cache_file, "w")
  if f then
    f:write(vim.json.encode(theme))
    f:close()
  end
end

M.current = read_cache() or fallback

---------------------------------------------------------------------------
-- Apply
---------------------------------------------------------------------------

-- Called from colors/terminal.lua, so `:colorscheme terminal` and LazyVim's
-- colorscheme option both land here.
local applying = false
function M.apply()
  if applying then
    return
  end
  applying = true
  local theme = M.current
  local bg = M.is_dark(theme) and "dark" or "light"
  if vim.o.background ~= bg then
    -- Setting 'background' re-sources the current colorscheme; the guard stops that
    -- from recursing back in here.
    vim.o.background = bg
  end
  require("mini.base16").setup({ palette = M.base16(theme), use_cterm = false })
  vim.g.colors_name = "terminal"
  applying = false
end

local function reapply()
  if vim.g.colors_name == "terminal" then
    vim.cmd.colorscheme("terminal")
  end
end

---------------------------------------------------------------------------
-- Query the terminal
---------------------------------------------------------------------------

-- "rgb:RRRR/GGGG/BBBB" (1-4 hex digits per channel) -> "#rrggbb"
local function parse_rgb(spec)
  local r, g, b = spec:match("rgba?:(%x+)/(%x+)/(%x+)")
  if not r then
    return nil
  end
  local function scale(h)
    return tonumber(h, 16) / (16 ^ #h - 1) * 255
  end
  return to_hex(scale(r), scale(g), scale(b))
end

local querying = false
function M.query()
  if querying or #vim.api.nvim_list_uis() == 0 then
    return
  end
  querying = true
  local got = { ansi = {} }

  local group = vim.api.nvim_create_augroup("TermThemeQuery", { clear = true })
  vim.api.nvim_create_autocmd("TermResponse", {
    group = group,
    callback = function(ev)
      local seq = ev.data and ev.data.sequence or ev.data or vim.v.termresponse
      if type(seq) ~= "string" then
        return
      end
      local idx, spec = seq:match("^\27%]4;(%d+);(.-)$")
      if idx then
        got.ansi[tonumber(idx) + 1] = parse_rgb(spec)
        return
      end
      local which, spec2 = seq:match("^\27%](1[01]);(.-)$")
      if which == "10" then
        got.fg = parse_rgb(spec2)
      elseif which == "11" then
        got.bg = parse_rgb(spec2)
      end
    end,
  })

  local q = {}
  for i = 0, 15 do
    q[#q + 1] = ("\27]4;%d;?\27\\"):format(i)
  end
  q[#q + 1] = "\27]10;?\27\\"
  q[#q + 1] = "\27]11;?\27\\"
  vim.api.nvim_ui_send(table.concat(q))

  vim.defer_fn(function()
    pcall(vim.api.nvim_del_augroup_by_id, group)
    querying = false
    for i = 1, 16 do
      if not got.ansi[i] then
        return -- terminal doesn't report its palette; keep what we have
      end
    end
    local theme = {
      ansi = got.ansi,
      bg = got.bg or got.ansi[1],
      fg = got.fg or got.ansi[8],
    }
    if not vim.deep_equal(theme, M.current) then
      M.current = theme
      write_cache(theme)
      reapply()
    end
  end, 300)
end

function M.setup()
  local group = vim.api.nvim_create_augroup("TermTheme", { clear = true })
  -- FocusGained: you may have switched the terminal theme while away.
  -- OptionSet background: Neovim saw the terminal change background (light/dark).
  vim.api.nvim_create_autocmd("FocusGained", { group = group, callback = M.query })
  vim.api.nvim_create_autocmd("OptionSet", {
    group = group,
    pattern = "background",
    callback = function()
      if not applying then
        M.query()
      end
    end,
  })
  vim.api.nvim_create_user_command("TermTheme", M.query, { desc = "Re-read the terminal's colours" })
  M.query()
end

return M
