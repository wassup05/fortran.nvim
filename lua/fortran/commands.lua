local M = {}
local api = vim.api

local command_names = {
  "FpmRun",
  "FpmBuild",
  "FpmTest",
  "FpmHelp",
  "FpmNew",
  "FpmFormat",
}

local function notify_process_result(result, label)
  local output = vim.trim((result.stdout or "") .. "\n" .. (result.stderr or ""))

  if result.code ~= 0 then
    local message = label .. " failed (exit code " .. tostring(result.code) .. ")"
    if output ~= "" then
      message = message .. ":\n" .. output
    end
    vim.notify(message, vim.log.levels.ERROR)
  elseif output ~= "" then
    vim.notify(output, vim.log.levels.INFO)
  end
end

local function run_process(argv, label)
  local ok, process = pcall(vim.system, argv, { text = true }, function(result)
    vim.schedule(function()
      notify_process_result(result, label)
    end)
  end)

  if not ok then
    vim.notify(label .. ": " .. tostring(process), vim.log.levels.ERROR)
  end
end

local function open_terminal(argv)
  vim.cmd("botright new")
  local job = vim.fn.termopen(argv)
  if job <= 0 then
    vim.notify("fortran.nvim: failed to start terminal process", vim.log.levels.ERROR)
    return
  end
  -- vim.cmd("startinsert")
end

local function fpm_argv(subcommand, user_args)
  local opts = M._opts.fpm_opts
  local argv = { opts.path, subcommand }

  if subcommand ~= "help" or subcommand ~= "clean" or subcommand ~= "new" then
    vim.list_extend(argv, user_args)
    return argv
  end

  vim.list_extend(argv, user_args)
  vim.list_extend(argv, opts)
  return argv
end

local function lines_equal(left, right)
  if #left ~= #right then
    return false
  end
  for index, line in ipairs(left) do
    if line ~= right[index] then
      return false
    end
  end
  return true
end

local function split_formatted_output(output)
  local lines = vim.split(output or "", "\n", { plain = true })
  if #lines > 1 and lines[#lines] == "" then
    table.remove(lines)
  end
  if #lines == 0 then
    return { "" }
  end
  return lines
end

local function format_buffer(bufnr, opts)
  bufnr = bufnr or api.nvim_get_current_buf()
  opts = opts or M._opts.formatter_opts

  if not api.nvim_buf_is_valid(bufnr) then
    vim.notify("fortran.nvim: cannot format an invalid buffer", vim.log.levels.ERROR)
    return false
  end

  if not api.nvim_get_option_value("modifiable", { buf = bufnr }) then
    vim.notify("fortran.nvim: buffer is not modifiable", vim.log.levels.WARN)
    return false
  end

  local lines = api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local input = table.concat(lines, "\n")
  if api.nvim_get_option_value("endofline", { buf = bufnr }) then
    input = input .. "\n"
  end

  -- fprettify supports '-' as stdin and --stdout for editor integrations.
  -- This avoids modifying the file on disk behind Neovim's buffer.
  local argv = { opts.path }
  vim.list_extend(argv, opts.args or {})
  vim.list_extend(argv, { "-", "--stdout", "--silent" })

  local ok, process = pcall(vim.system, argv, {
    stdin = input,
    text = true,
  })
  if not ok then
    vim.notify(
      "fortran.nvim: could not start formatter: " .. tostring(process),
      vim.log.levels.ERROR
    )
    return false
  end

  local result = process:wait()
  if result.code ~= 0 then
    local detail = vim.trim((result.stderr or "") .. "\n" .. (result.stdout or ""))
    vim.notify(
      "fortran.nvim: formatting failed (exit code " .. tostring(result.code) .. ")"
        .. (detail ~= "" and ":\n" .. detail or ""),
      vim.log.levels.ERROR
    )
    return false
  end

  local formatted = split_formatted_output(result.stdout)
  if not lines_equal(lines, formatted) then
    api.nvim_buf_set_lines(bufnr, 0, -1, false, formatted)
  end
  return true
end

local function create_fpm_command(name, opts)
  local command_name = "Fpm" .. string.upper(string.sub(name, 1, 1))
    .. string.sub(name, 2)

  api.nvim_create_user_command(command_name, function(info)
    local argv = fpm_argv(name, info.fargs)
    if M._opts.fpm_opts.terminal then
      open_terminal(argv)
    else
      run_process(argv, "fpm " .. name)
    end
  end, opts)
end

M.clear_format_autocmd = function()
  pcall(api.nvim_del_augroup_by_name, "fortran-save-format")
end

M.setup_format_autocmd = function(opts)
  M.clear_format_autocmd()

  local group = api.nvim_create_augroup("fortran-save-format", { clear = true })
  api.nvim_create_autocmd("BufWritePre", {
    group = group,
    callback = function(event)
      local bufnr = event.buf
      local filetype = api.nvim_get_option_value("filetype", { buf = bufnr })
      if filetype == "fortran" then
        format_buffer(bufnr, opts)
      end
    end,
  })
end

M.setup_commands = function(opts)
  M._opts = opts

  -- Make setup idempotent, including when the plugin is reconfigured.
  for _, name in ipairs(command_names) do
    pcall(api.nvim_del_user_command, name)
  end

  if opts.fpm_opts.enabled then
    create_fpm_command("run", { nargs = "*" })
    create_fpm_command("build", { nargs = "*" })
    create_fpm_command("test", { nargs = "*" })
    create_fpm_command("help", { nargs = "*" })
    create_fpm_command("new", { nargs = "*" })
  end

  if opts.formatter_opts.enabled then
    api.nvim_create_user_command("FpmFormat", function()
      format_buffer(api.nvim_get_current_buf(), opts.formatter_opts)
    end, { nargs = "*" })
  end
end

return M
