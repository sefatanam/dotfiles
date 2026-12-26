return {
  {
    "colomb8/rambo.nvim",
    lazy = true,
    event = "VeryLazy",
    config = function()
      require("rambo").setup({
        -- c_right_mode = 'bow', -- 'bow' or 'eow'
        -- op_prefix = '', -- '' or '<C-q>' or '<C-g>'
        -- hl_select_spec = { -- hl_spec or false
        --   bg = '#732BF5', -- Neon Violet
        -- },
      })
    end,
  },

  -- rambo uses <C-f> to search in insert and select mode. noice maps it there too
  -- (scroll docs), and whichever loaded last won. Normal mode keeps noice's.
  {
    "folke/noice.nvim",
    keys = {
      { "<c-f>", false, mode = { "i", "s" } },
    },
  },
}
