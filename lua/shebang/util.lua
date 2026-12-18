---@module 'shebang._meta'

---@class Shebang.Util
local M = {}

---@param nums number[]|number
---@param cond boolean
---@return boolean int
---@overload fun(nums: number[]|number): int: boolean
---@nodiscard
function M.is_int(nums, cond)
  M.validate({
    nums = { nums, { 'number', 'table' } },
    cond = { cond, { 'boolean', 'nil' }, true },
  })
  if cond == nil then
    cond = true
  end

  if type(nums) == 'number' then
    return nums == math.floor(nums) and nums == math.ceil(nums) and cond
  end

  for _, num in ipairs(nums) do
    if not M.is_int(num, cond) then
      return false
    end
  end
  return cond
end

---@overload fun(option: string|vim.wo|vim.bo): value: any
---@overload fun(option: string|vim.wo|vim.bo, param: 'scope', param_value: 'local'|'global'): value: any
---@overload fun(option: string|vim.wo|vim.bo, param: 'ft', param_value: string): value: any
---@overload fun(option: string|vim.wo|vim.bo, param: 'buf'|'win', param_value: integer): value: any
function M.optget(option, param, param_value)
  M.validate({
    option = { option, { 'string' } },
    param = { param, { 'string', 'nil' }, true },
    param_value = { param_value, { 'string', 'number', 'nil' }, true },
  })
  param = param or 'buf'
  if not vim.list_contains({ 'scope', 'ft', 'buf', 'win' }, param) then
    error(('Bad parameter: `%s`\nCan only accept `scope`, `ft`, `buf` or `win`!'):format(vim.inspect(param)))
  end
  if param == 'scope' then
    param_value = param_value or 'local'
    assert(
      vim.list_contains({ 'global', 'local' }, param_value),
      ('Bad param value `%s`\nCan only accept `global` or `local`!'):format(vim.inspect(param_value))
    )
  end
  if param == 'ft' then
    assert(param_value and type(param_value) == 'string', 'Missing/bad value for `ft` parameter')
  end
  if vim.list_contains({ 'win', 'buf' }, param) then
    assert(
      param_value and type(param_value) == 'number' and M.is_int(param_value, param_value >= 0),
      'Missing/bad value for `win`/`buf` parameter!'
    )
  end

  return vim.api.nvim_get_option_value(option, { [param] = param_value })
end

---@overload fun(option: string|vim.wo|vim.bo, value: any)
---@overload fun(option: string|vim.wo|vim.bo, value: any, param: 'scope', param_value: 'local'|'global')
---@overload fun(option: string|vim.wo|vim.bo, value: any, param: 'ft', param_value: string)
---@overload fun(option: string|vim.wo|vim.bo, value: any, param: 'buf'|'win', param_value: integer)
function M.optset(option, value, param, param_value)
  M.validate({
    option = { option, { 'string' } },
    param = { param, { 'string', 'nil' }, true },
    param_value = { param_value, { 'string', 'number', 'nil' }, true },
  })
  param = param or 'buf'

  assert(value ~= nil, 'Empty option value is unacceptable')
  assert(
    vim.list_contains({ 'scope', 'ft', 'buf', 'win' }, param),
    ('Bad parameter: `%s`\nCan only accept `scope`, `ft`, `buf` or `win`!'):format(vim.inspect(param))
  )
  if param == 'scope' then
    param_value = param_value or 'local'
    assert(
      vim.list_contains({ 'global', 'local' }, param_value),
      ('Bad param value `%s`\nCan only accept `global` or `local`!'):format(vim.inspect(param_value))
    )
  end
  if param == 'ft' then
    assert(param_value and type(param_value) == 'string', 'Missing/bad value for `ft` parameter!')
  end
  if vim.list_contains({ 'win', 'buf' }, param) then
    assert(
      param_value and type(param_value) == 'number' and M.is_int(param_value, param_value >= 0),
      'Missing/bad value for `win`/`buf` parameter!'
    )
  end

  vim.api.nvim_set_option_value(option, value, { [param] = param_value })
end

---@param list string[]
---@return string[] trimmed_list
function M.trimempty(list)
  M.validate({ list = { list, { 'table' } } })
  assert(vim.islist(list), 'Parameter table is not list-like!')

  local trimmed_list = {} ---@type string[]
  if #list == 0 then
    trimmed_list = list
  else
    for _, v in ipairs(list) do
      if v ~= '' then
        table.insert(trimmed_list, v)
      end
    end
  end
  return trimmed_list
end

---Checks whether nvim is running on Windows.
--- ---
---@return boolean win32
function M.is_windows()
  return M.vim_has('win32')
end

---Get rid of all duplicates in the given list.
---
---If the list is empty it'll just return it as-is.
---
---If the data passed to the function is not a table,
---an error will be raised.
--- ---
---@generic T: table
---@param T T
---@return T NT
function M.dedup(T)
  M.validate({ T = { T, { 'table' } } })
  if vim.tbl_isempty(T) or not vim.islist(T) then
    return T
  end

  local NT = {} ---@type any[]
  for _, v in ipairs(T) do
    local not_dup = false
    if type(v) == 'table' then
      not_dup = not vim.tbl_contains(NT, function(val)
        return vim.deep_equal(val, v)
      end, { predicate = true })
    else
      not_dup = not vim.list_contains(NT, v)
    end
    if not_dup then
      table.insert(NT, v)
    end
  end
  return NT
end

---@param feature string
---@return boolean has
function M.vim_has(feature)
  M.validate({ feature = { feature, { 'string' } } })

  return vim.fn.has(feature) == 1
end

---Dynamic `vim.validate()` wrapper which covers both legacy and newer implementations.
--- ---
---@param T table<string, vim.validate.Spec|Shebang.ValidateSpec>
function M.validate(T)
  local max = vim.fn.has('nvim-0.11') == 1 and 3 or 4
  for name, spec in pairs(T) do
    while #spec > max do
      table.remove(spec, #spec)
    end
    T[name] = spec
  end

  if max == 4 then
    ---@cast T table<string, vim.validate.Spec>
    vim.validate(T)
  else
    ---@cast T table<string, Shebang.ValidateSpec>
    for name, spec in pairs(T) do
      table.insert(spec, 1, name)
      vim.validate(unpack(spec))
    end
  end
end

---@param T table
---@return integer len
function M.get_dict_size(T)
  M.validate({ T = { T, { 'table' } } })

  local len = 0
  for _ in pairs(T) do
    len = len + 1
  end
  return len
end

---Reverses a given list-like table.
---
---If the passed data is an empty table it'll be returned as-is.
---
---If the data passed to the function is not a table,
---an error will be raised.
--- ---
---@generic T: table
---@param T T
---@return T T
function M.reverse(T)
  M.validate({ T = { T, { 'table' } } })
  if vim.tbl_isempty(T) then
    return T
  end

  local len = #T
  for i = 1, math.floor(len / 2) do
    T[i], T[len - i + 1] = T[len - i + 1], T[i]
  end
  return T
end

---Checks if module `mod` exists to be imported.
--- ---
---@overload fun(mod: string, ret?: false): exists: boolean
---@overload fun(mod: string, ret: true): exists: boolean, module: unknown|nil|?
---@nodiscard
function M.mod_exists(mod, ret)
  M.validate({
    mod = { mod, { 'string' } },
    ret = { ret, { 'boolean', 'nil' }, true },
  })
  if ret == nil then
    ret = false
  end
  if mod == '' then
    return false
  end

  local exists, module = pcall(require, mod)
  return exists, ret and module or nil
end

---Checks whether `data` is of type `t` or not.
---
---If `data` is `nil`, the function will always return `false`.
--- ---
---@param t type Any return value the `type()` function would return
---@param data any The data to be type-checked
---@return boolean correct_type
function M.is_type(t, data)
  M.validate({ t = { t, { 'string' } } })

  return data ~= nil and type(data) == t
end

---@param exe string[]|string
---@return boolean is_executable
---@nodiscard
function M.executable(exe)
  M.validate({ exe = { exe, { 'string', 'table' } } })

  local res = false
  if type(exe) == 'string' then
    res = vim.fn.executable(exe) == 1
  else
    for _, v in ipairs(exe) do
      res = M.executable(v)
      if not res then
        break
      end
    end
  end
  return res
end

---Left strip given a leading string (or list of strings) within a string, if any.
--- ---
---@param char string[]|string
---@param str string
---@return string new_str
function M.lstrip(char, str)
  M.validate({
    char = { char, { 'string', 'table' } },
    str = { str, { 'string' } },
  })

  if str == '' or not vim.startswith(str, char) then
    return str
  end

  if type(char) == 'table' and #char > 0 then
    for _, c in ipairs(char) do
      str = M.lstrip(c, str)
    end
  elseif type(char) == 'string' then
    local i, new_str, other = 1, '', false
    while i <= str:len() + 1 do
      if str:sub(i, i) ~= char and not other then
        other = true
      end
      if other then
        new_str = ('%s%s'):format(new_str, str:sub(i, i))
      end
      i = i + 1
    end
    str = new_str
  end
  return str
end

---Right strip given a leading string (or list of strings) within a string, if any.
--- ---
---@param char string[]|string
---@param str string
---@return string new_str
function M.rstrip(char, str)
  M.validate({
    char = { char, { 'string', 'table' } },
    str = { str, { 'string' } },
  })

  if str == '' then
    return str
  end

  if type(char) == 'table' and #char > 0 then
    for _, c in ipairs(char) do
      str = M.rstrip(c, str)
    end
  elseif type(char) == 'string' then
    str = vim.startswith(str:reverse(), char) and M.lstrip(char, str:reverse()) or str
  end
  return str
end

---Strip given a leading string (or list of strings) within a string, if any, bidirectionally.
--- ---
---@param char string[]|string
---@param str string
---@return string new_str
function M.strip(char, str)
  M.validate({
    char = { char, { 'string', 'table' } },
    str = { str, { 'string' } },
  })

  if str == '' then
    return str
  end

  if type(char) == 'table' and #char > 0 then
    for _, c in ipairs(char) do
      str = M.strip(c, str)
    end
  elseif type(char) == 'string' then
    str = M.rstrip(char, M.lstrip(char, str))
  end
  return str
end

---@param exe string
---@return string path
---@nodiscard
function M.exe_path(exe)
  M.validate({ exe = { exe, { 'string' } } })

  local split = M.trimempty(
    vim.split(
      vim.api.nvim_exec2(('!%s %s'):format(M.executable('which') and 'which' or 'command -v', exe), { output = true }).output,
      '\n',
      { trimempty = true }
    )
  )
  return split[#split]
end

---@param path string
---@param mods string
---@return string stripped_path
---@overload fun(path: string): stripped_path: string
---@nodiscard
function M.strip_slash(path, mods)
  M.validate({
    path = { path, { 'string', 'nil' }, true },
    mods = { mods, { 'string', 'nil' }, true },
  })

  local slash = M.is_windows() and '\\' or '/'
  path = M.rstrip(slash, vim.fn.fnamemodify(path, ':p'))
  return M.rstrip(slash, vim.fn.fnamemodify(path, (mods and mods ~= '') and mods or ':p'))
end

---@generic T: table, V
---@param t T
---@param k string|integer
---@param v V
---@return V v
function M.rawset(t, k, v)
  rawset(t, k, v)
  return v
end

---@generic T: table, F, K, V
---@param t T<K, V>
---@param k K
---@param fallback F|fun(): raw: F
---@param is_rawset boolean
---@return F|V?
---@overload fun(t: T<K, V>, k: K): raw: V?
---@overload fun(t: T<K, V>, k: K, fallback: F): raw: F|V
---@overload fun(t: T<K, V>, k: K, fallback: F, is_rawset: false): raw: F|V
---@overload fun(t: T<K, V>, k: K, fallback: (fun(): raw: F), is_rawset: true): raw: F|V
function M.get(t, k, fallback, is_rawset)
  if is_rawset == nil then
    is_rawset = false
  end

  if k ~= nil then
    local raw = rawget(t, k) or nil --[[@as unknown|nil|?]]
    if raw ~= nil or fallback == nil then
      return raw
    end

    if is_rawset then
      ---@cast fallback fun(): any
      local _, res = pcall(fallback)
      return res
    end
    ---@cast fallback any
    return fallback
  end
end

return M
-- vim: set ts=2 sts=2 sw=2 et ai si sta:
