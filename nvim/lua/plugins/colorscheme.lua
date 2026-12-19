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
