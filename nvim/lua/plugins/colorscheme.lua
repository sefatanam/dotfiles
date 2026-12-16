-- The colorscheme follows the terminal: `terminal` (colors/terminal.lua) builds a
-- base16 palette from the terminal's own colours and paints it with mini.base16.
-- See config/termtheme.lua. Transparent mode sits on top (config/transparency.lua).
return {
  {
    "nvim-mini/mini.base16",
    lazy = true, -- loaded by colors/terminal.lua
  },
  { "folke/tokyonight.nvim", enabled = false },
  { "catppuccin/nvim", name = "catppuccin", enabled = false },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = function()
        require("config.transparency").setup()
        vim.cmd.colorscheme("terminal")
        require("config.termtheme").setup()
      end,
    },
  },
}
