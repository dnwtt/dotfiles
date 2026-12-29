return {
  "akinsho/bufferline.nvim",
  event = "VeryLazy",
  keys = {},
  opts = {
    options = {
      close_command = function(n) Snacks.bufdelete(n) end,
      right_mouse_command = function(n) Snacks.bufdelete(n) end,
      offsets = {
        {
          filetype = "snacks_layout_box",
        }
      }
    }
  },
  config = function(_, opts)
    if (vim.g.colors_name or ""):find("catppuccin") then
      opts.highlights = require("catppuccin.special.bufferline").get_theme()
    end
    require("bufferline").setup(opts)
  end,
}
