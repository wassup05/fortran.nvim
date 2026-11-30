local M = {}

local server = require("fortran.server")
local cmd = require("fortran.commands")
local prefix = "fortran.nvim: "

M.defaults = {
  server_opts = {
    enabled = true,
    path = "fortls",
    args = {
      "--notify_init",
      "--lowercase_intrinsics",
      "--hover_signature",
      "--hover_language=fortran",
      "--use_signature_help",
      "--enable_code_actions",
    },
    filetypes = { "fortran" },
    settings = {},
  },

  fpm_opts = {
    enabled = true,
    path = "fpm",
    args = {},
    terminal = true,
  },

  formatter_opts = {
    enabled = true,
    path = "fprettify",
    format_on_save = true,
    args = {},
  },
}

M.setup = function(opts)
  M.handle_opts(opts or {})
  M.check_requirements(M._opts)
  cmd.setup_commands(M._opts)

  local formatter_opts = M._opts.formatter_opts
  if formatter_opts.enabled and formatter_opts.format_on_save then
    cmd.setup_format_autocmd(formatter_opts)
  else
    cmd.clear_format_autocmd()
  end

  if M._opts.server_opts.enabled then
    server.start_server(M._opts)
  end
end

M.handle_opts = function(opts)
  -- Never mutate defaults or the user's configuration while applying defaults.
  M.user_opts = opts
  M._opts = vim.tbl_deep_extend(
    "force",
    vim.deepcopy(M.defaults),
    opts
  )
end

M.check_requirements = function(opts)
  local warn = vim.log.levels.WARN

  local function check_tool(option, label)
    local executable = option.path
    if option.enabled and (executable == "" or vim.fn.executable(executable) == 0) then
      vim.notify(
        prefix .. label .. " " .. tostring(executable) .. " not found",
        warn
      )
      option.enabled = false
    end
  end

  check_tool(opts.server_opts, "Language server")
  check_tool(opts.fpm_opts, "Package manager")
  check_tool(opts.formatter_opts, "Formatter")
end

return M
