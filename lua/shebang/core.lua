local Util = require('shebang.util')

local langs_dict = {
  bash = 'bash',
  csh = 'csh',
  fish = 'fish',
  julia = 'julia',
  lua = 'lua',
  ['lua5.1'] = 'lua',
  ['lua5.2'] = 'lua',
  ['lua5.3'] = 'lua',
  ['lua5.4'] = 'lua',
  ['lua5.5'] = 'lua',
  luajit = 'lua',
  node = 'javascript',
  perl = 'perl',
  python = 'python',
  python2 = 'python2',
  python3 = 'python',
  ruby = 'ruby',
  sh = 'sh',
  tclsh = 'tcl',
  vim = 'vim',
  yash = 'sh',
  zsh = 'zsh',
}

---@generic T: table, F
---@param t T
---@param k any
---@param fallback F
---@return F fallback
local function get(t, k, fallback)
  return Util.get(t, k, function()
    return Util.rawset(t, k, fallback)
  end, true)
end

---@class Shebang.Core
---@field langs_dict table<string, string>
local M = {}

setmetatable(M, {
  __index = function(self, k) ---@param self Shebang.Core
    local raw = Util.get(self, k)
    if raw ~= nil then
      return raw
    end

    if type(k) ~= 'string' then
      return
    end

    ---@cast k string
    if k == 'langs_dict' then
      return get(self, k, langs_dict)
    end
  end,
})

---@param bufnr integer
---@param prog string
---@param ft string
---@param lines string[]
function M.shebang_lines_write(bufnr, prog, ft, lines)
  Util.validate({
    bufnr = { bufnr, { 'number' } },
    prog = { prog, { 'string' } },
    ft = { ft, { 'string' } },
    lines = { lines, { 'table' } },
  })
  bufnr = Util.is_int(bufnr, bufnr >= 0) and bufnr or 0

  vim.bo[bufnr].filetype = ft
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, true, lines)
end

---@param path string
---@param mode string
---@overload fun(path: string)
local function chmod(path, mode)
  Util.validate({
    path = { path, { 'string' } },
    mode = { mode, { 'string', 'nil' }, true },
  })

  local Config = require('shebang.config')
  assert(
    vim.uv.fs_chmod(path, tonumber(Config.check_mode(mode or Config.get().file_mode), 8)),
    'Failed to make file executable'
  )
  vim.cmd.edit()
end

---@param prog string
---@param env boolean
---@return string shebang
---@overload fun(prog: string): shebang: string
function M.gen_shebang(prog, env)
  Util.validate({
    prog = { prog, { 'string' } },
    env = { env, { 'boolean', 'nil' }, true },
  })
  if env == nil then
    local Config = require('shebang.config')
    env = Config.get().env or Config.get_defaults().env
  end

  return env and ('#!%s %s'):format(Util.exe_path('env'), prog) or ('#!%s'):format(Util.exe_path(prog))
end

---@param bufnr integer
---@param prog string[]
---@param opts { auto_save?: boolean, env?: boolean, mode?: string }
---@overload fun(bufnr: integer, prog: string[])
function M.write_shebang(bufnr, prog, opts)
  Util.validate({
    bufnr = { bufnr, { 'number' } },
    prog = { prog, { 'table' } },
    opts = { opts, { 'table', 'nil' }, true },
  })
  bufnr = Util.is_int(bufnr, bufnr >= 0) and bufnr or 0
  opts = opts or {}

  Util.validate({
    ['opts.auto_save'] = { opts.auto_save, { 'boolean', 'nil' }, true },
    ['opts.env'] = { opts.env, { 'boolean', 'nil' }, true },
    ['opts.mode'] = { opts.mode, { 'string', 'nil' }, true },
  })
  local config = require('shebang.config').get()
  if opts.env == nil then
    opts.env = config.env
  end
  if opts.auto_save == nil then
    opts.auto_save = false
  end

  local ft = nil ---@type string|nil|?
  for _, pos in ipairs(prog) do
    if vim.list_contains(vim.tbl_keys(langs_dict), pos) then
      ft = langs_dict[pos]
      break
    end
  end

  assert(ft ~= nil, 'Unavailable filetype')
  assert(Util.mod_exists('Comment.api'), '`Comment.nvim` is not installed!')
  assert(Util.optget('modifiable', 'buf', bufnr), 'Current buffer is not modifiable')
  assert(vim.list_contains({ '', 'acwrite' }, Util.optget('buftype', 'buf', bufnr)), 'Current buftype is not valid')

  local shebang = assert(M.gen_shebang(table.concat(prog, ' '), opts.env), '(shebang.nvim): Unable to generate shebang')
  local win = vim.api.nvim_get_current_win()
  local pos = vim.api.nvim_win_get_cursor(win)
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, true)
  if lines[1]:find('^%#%!.*$') then
    lines[1] = shebang
  else
    table.insert(lines, 1, shebang)
    pos[1] = pos[1] + 1
  end

  M.shebang_lines_write(bufnr, table.concat(prog, ' '), ft, lines)
  pcall(vim.cmd.undojoin)

  vim.api.nvim_win_set_cursor(win, pos)

  if opts.auto_save then
    pcall(vim.cmd.write, { bang = true, mods = { noautocmd = true } })
  end

  if config.auto_make_executable and pcall(vim.cmd.write, { bang = true, mods = { noautocmd = true } }) then
    chmod(Util.strip_slash(vim.api.nvim_buf_get_name(bufnr)), opts.mode or config.file_mode)
  end
end

return M
-- vim: set ts=2 sts=2 sw=2 et ai si sta:
