return {
  "catppuccin/nvim",
  name = "catppuccin",
  priority = 1000,
  lazy = false,
  opts = {
    lsp_styles = {
      underlines = {
        errors = { "undercurl" },
        hints = { "undercurl" },
        warnings = { "undercurl" },
        information = { "undercurl" },
      },
      integrations = {
        navic = { enabled = true, custom_bg = "lualine" },
        noice = true,
        snacks = true,
        which_key = true,
      },
    }
  }
}
