vim.uv = vim.uv or vim.loop

local M = {}

local function ensure_lazy()
  local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
  if not (vim.uv or vim.loop).fs_stat(lazypath) then
    local lazyrepo = "https://github.com/folke/lazy.nvim.git"
    local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
    if vim.v.shell_error ~= 0 then
      vim.api.nvim_echo({
        { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
        { out, "WarningMsg" },
        { "\nPress any key to exit..." },
      }, true, {})
      vim.fn.getchar()
      os.exit(1)
    end
  end
  vim.opt.rtp:prepend(lazypath)
end

function M.setup(opts)
  ensure_lazy()

  local config = require("exzo.config").setup(opts)
  require("exzo.config.options").setup(config)

  _G.Exzo = require("exzo.utils")

  require("lazy").setup({
    spec = { { import = "exzo.plugins" } },
    install = { colorscheme = { "habamax" } },
    rocks = { enabled = false }
  })

  require("exzo.config.autocmds").setup(config)

  if config.colorscheme then
    local ok = pcall(vim.cmd.colorscheme, config.colorscheme)
    if not ok then
      pcall(vim.cmd.colorscheme, "habamax")
    end
  end
end

return M
