return {
  "nvim-treesitter/nvim-treesitter",
  build = ':TSUpdate',
  lazy = false,
  cmd = { "TSUpdate", "TSInstall", "TSLog", "TSUninstall" },
  config = function(_, opts)
    local ts = require("nvim-treesitter")
    ts.setup(opts)
    ts.install {
      "lua",
      "bash",
      "json",
      "python"
    }
    
    Exzo.treesitter.refresh()

    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("exzo_treesitter", { clear = true }),
      callback = function(ev)
        if not Exzo.treesitter.supports(ev.match) then
          return
        end
        pcall(vim.treesitter.start, ev.buf)
        
        if Exzo.treesitter.supports(ev.match, "indents") then
          Exzo.set_opt("indentexpr", "v:lua.Exzo.treesitter.indentexpr()")
        end

        if Exzo.treesitter.supports(ev.match, "folds") then
          Exzo.set_opt("foldmethod", "expr")
          Exzo.set_opt("foldexpr", "v:lua.Exzo.treesitter.foldexpr()")
        end
      end
    })
  end
}