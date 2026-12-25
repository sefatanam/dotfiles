return {
  "coder/claudecode.nvim",
  dependencies = { "folke/snacks.nvim" },
  lazy = true,
  opts = {
    -- Neovim automatically pickup the opened claude code session.
    terminal = {
      provider = "none",
    },
  },
}

