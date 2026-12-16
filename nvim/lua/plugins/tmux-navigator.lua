-- Ctrl+H/J/K/L moves between nvim splits, then out into the multiplexer's panes.
-- tmux: vim-tmux-navigator does it. Rex: move inside nvim, and at the edge split
-- ask Rex to move focus (rex/init.lua passes these keys to nvim when it's focused).
local in_rex = vim.env.REX_BLOCK ~= nil and vim.env.TMUX == nil

local function nav(wincmd, dir, tmux_cmd)
  return function()
    if not in_rex then
      vim.cmd(tmux_cmd)
      return
    end
    local before = vim.fn.winnr()
    vim.cmd("wincmd " .. wincmd)
    if vim.fn.winnr() == before then
      vim.fn.jobstart({ "rex", "focus", dir }, { detach = true })
    end
  end
end

return {
  "christoomey/vim-tmux-navigator",
  event = "VeryLazy",
  cmd = {
    "TmuxNavigateLeft",
    "TmuxNavigateDown",
    "TmuxNavigateUp",
    "TmuxNavigateRight",
    "TmuxNavigatePrevious",
  },
  keys = {
    { "<c-h>", nav("h", "left", "TmuxNavigateLeft"), desc = "Navigate LEFT" },
    { "<c-j>", nav("j", "down", "TmuxNavigateDown"), desc = "Navigate DOWN" },
    { "<c-k>", nav("k", "up", "TmuxNavigateUp"), desc = "Navigate UP" },
    { "<c-l>", nav("l", "right", "TmuxNavigateRight"), desc = "Navigate RIGHT" },
  },
}
