local M = {}

---@type table<string,boolean>
M._installed = {}
---@type table<string,boolean>
M._queries = {}

function M.refresh()
  M._installed = {}
  for _, lang in ipairs(require("nvim-treesitter").get_installed("parsers")) do
      M._installed[lang] = true
  end
end

---@param what string|number|nil
---@return boolean
function M.supports(what, query)
  what = what or vim.api.nvim_get_current_buf()
  what = type(what) == "number" and vim.bo[what].filetype or what
  local lang = vim.treesitter.language.get_lang(what)
  if lang == nil or M._installed[lang] == nil then
    return false
  end
  if query then
    local key = lang .. ":" .. query
    if M._queries[key] == nil then
      M._queries[key] = vim.treesitter.query.get(lang, query) ~= nil
    end
    return M._queries[key]
  end
  return true
end

function M.foldexpr()
  return vim.treesitter.foldexpr() or "0"
end

function M.indentexpr()
  return require("nvim-treesitter").indentexpr() or -1
end

return M