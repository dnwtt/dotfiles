return {
  "folke/snacks.nvim",
  priority = 1000,
  lazy = false,
  opts = {
    indent = { enabled = true },
    input = { enabled = true },
    notifier = { enabled = true },
    scope = { enabled = true },
    scroll = { enabled = true },
    -- statuscolumn = { enabled = false }, -- we set this in options.lua
    -- toggle = { map = LazyVim.safe_keymap_set },
    -- words = { enabled = true },
  },
  config = function(_, opts)
    local notify = vim.notify
    require("snacks").setup(opts)
    -- HACK: restore vim.notify after snacks setup and let noice.nvim take over
    -- this is needed to have early notifications show up in noice history
    if Exzo.has("noice.nvim") then
      vim.notify = notify
    end
  end,
}