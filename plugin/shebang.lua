if vim.g.shebang_command_created == 1 then
  return
end

vim.g.shebang_command_created = 1

vim.api.nvim_create_user_command('Shebang', function(ctx)
  local env = require('shebang.config').get().env
  if ctx.bang then
    env = not env
  end

  local mode, auto_save, i = nil, false, 1 ---@type string|nil|?, boolean, integer
  while i <= 2 and #ctx.fargs > i do
    if ctx.fargs[i]:sub(1, 5) == 'mode=' then
      mode = vim.split(ctx.fargs[1], '=', { trimempty = true })[2]
      table.remove(ctx.fargs, 1)
    elseif ctx.fargs[i]:sub(1, 10) == 'auto_save=' then
      local option = vim.split(ctx.fargs[1], '=', { trimempty = true })[2]
      auto_save = assert(vim.list_contains({ 'true', 'false' }, option), 'Bad `auto_save` option')
      table.remove(ctx.fargs, 1)
    else
      break
    end
    i = i + 1
  end

  require('shebang.core').write_shebang(vim.api.nvim_get_current_buf(), ctx.fargs, {
    auto_save = auto_save,
    env = env,
    mode = mode,
  })
end, {
  bang = true,
  bar = true,
  complete = function(_, line) ---@param line string
    local items = {} ---@type string[]
    local args = vim.split(line, '%s+', { trimempty = false })
    local mode = vim.startswith('mode=', args[#args])
    local auto_save = vim.startswith('auto_save=true', args[#args]) or vim.startswith('auto_save=false', args[#args])
    if args[1]:sub(-1) == '!' and #args == 1 then
      items = {}
    elseif #args <= 3 and args[#args]:len() > 0 and (mode or auto_save) then
      local has_mode, has_auto_save = false, false
      if #args == 3 then
        has_auto_save = args[2]:sub(1, 10) == 'auto_save='
        has_mode = args[2]:sub(1, 5) == 'mode='
      end

      if mode and not has_mode then
        items = { 'mode=' }
      elseif auto_save and not has_auto_save then
        for _, v in ipairs({ 'true', 'false' }) do
          local item = ('auto_save=%s'):format(v)
          if vim.startswith(item, args[#args]) then
            table.insert(items, item)
          end
        end
      end
    elseif
      #args == 2
      or (#args == 3 and (vim.startswith(args[2], 'mode=')) or vim.startswith(args[2], 'auto_save='))
      or (#args == 4 and (vim.startswith(args[3], 'mode=') or vim.startswith(args[3], 'auto_save=')))
    then
      for v in pairs(require('shebang.core').langs_dict) do
        if vim.startswith(v, args[#args]) and not vim.list_contains(items, v) then
          table.insert(items, v)
        end
      end
    end

    table.sort(items)
    return items
  end,
  desc = 'Create a shebang on top of the current file',
  nargs = '+',
})
