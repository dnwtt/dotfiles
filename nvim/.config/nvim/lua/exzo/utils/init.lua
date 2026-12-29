local M = {}

setmetatable(M, {
  __index = function(t, k)
    t[k] = require("exzo.utils." .. k)
    return t[k]
  end,
})

---@param name string
local function get_plugin(name)
  return require("lazy.core.config").spec.plugins[name]
end

---@param plugin string
function M.has(plugin)
  return get_plugin(plugin) ~= nil
end

function M.set_opt(key, value, opts)
  vim.api.nvim_set_option_value(
    key,
    value,
    opts or { scope = "local" }
  )
end

return M
