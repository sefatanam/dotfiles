return {
  "folke/snacks.nvim",
  init = function()
    -- snacks still pads an empty right slot with 2 spaces unless this buffer var is false.
    -- It must be set before the first draw: Neovim measures the gutter once and won't
    -- shrink it later, so cover buffers that already exist (argv files) and every new one.
    local function slim(buf)
      vim.b[buf].snacks_statuscolumn_right = false
    end
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      slim(buf)
    end
    vim.api.nvim_create_autocmd("BufNew", {
      callback = function(ev)
        slim(ev.buf)
      end,
    })
  end,
  opts = {
    -- image        = { enabled = true, force = false, env = { SNACKS_GHOSTTY = true } },
    -- scroll       = { enabled = false }, -- scroll animation causes lag on large files
    -- statuscolumn = { enabled = false }, -- redraws on every scroll
    -- animate      = { enabled = false }, -- stops all snacks animations
    -- indent       = { enabled = false }, -- indent guides redraw on every scroll
    -- bigfile      = { enabled = true, size = 1.5 * 1024 * 1024, notify = true },
    words        = { enabled = false }, -- stops textDocument/documentHighlight requests firing on every CursorHold
    -- Slim gutter: by default snacks reserves 2 cols left (mark/sign) + 2 cols right
    -- (fold/git) around the number. Merge everything into the left slot (highest
    -- priority wins per line) and drop the right slot via the autocmd in `init`.
    statuscolumn = {
      left = { "mark", "sign", "git", "fold" },
      right = {},
    },
    -- explorer     = {
    --   open = true,
    --   follow = true,
    -- },
    picker       = {
      -- enabled = true,
      -- win = {
      --   input = {
      --     keys = {
      --       ["<a-o>"] = { "opencode_send", mode = { "n", "i" } },
      --     },
      --   },
      -- },
      sources = {
        explorer = {
          layout = {
            layout = { position = "right" },
          },
          -- Transparent mode: the explorer is the sidebar, so it follows the editor
          -- background rather than the solid float panels (config/transparency.lua).
          on_show = function(picker)
            require("config.transparency").sidebar(picker)
          end,
        },
      },
    },
  },
  -- actions = {
  --   opencode_send = function(picker) ---@param picker snacks.Picker
  --     local items = vim.tbl_map(function(item) ---@param item snacks.picker.Item
  --       return item.file
  --           and require("opencode").format({ path = item.file, from = item.pos, to = item.end_pos })
  --           or item.text
  --     end, picker:selected({ fallback = true }))
  --
  --     require("opencode").prompt(table.concat(items, ", ") .. " ")
  --   end,
  -- },
  -- config = function(_, opts)
  --   require("snacks").setup(opts)
  --   vim.ui.select = require("snacks").picker.select
  -- end,
  -- keys = {
  --   -- {
  --   --   "<C-n>",
  --   --   function()
  --   --     local p = Snacks.picker.get({ source = "explorer" })[1]
  --   --     if p == nil then
  --   --       Snacks.picker.explorer()
  --   --     elseif p:is_focused() then
  --   --       Snacks.picker.explorer()
  --   --     else
  --   --       p:focus()
  --   --     end
  --   --   end,
  --   -- },
  --   -- {
  --   --   "<leader>e",
  --   --   function()
  --   --     local explorer_pickers = Snacks.picker.get({ source = "explorer" })
  --   --     for _, v in pairs(explorer_pickers) do
  --   --       if v:is_focused() then
  --   --         v:close()
  --   --       else
  --   --         v:focus()
  --   --       end
  --   --     end
  --   --     if #explorer_pickers == 0 then
  --   --       Snacks.picker.explorer()
  --   --     end
  --   --   end,
  --   -- },
  -- },
}
