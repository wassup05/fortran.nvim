local M = {}

M.start_server = function(opts)
  local server_opts = opts.server_opts
  local capabilities = vim.lsp.protocol.make_client_capabilities()

  -- Build a fresh command array; do not mutate the user's args table.
  local command = {server_opts.path}
  vim.list_extend(command, server_opts.args or {})

  vim.lsp.config("fortls", {
    capabilities = capabilities,
    settings = server_opts.settings,
    filetypes = server_opts.filetypes,
    cmd = command,
  })
  vim.lsp.enable("fortls")
end

return M
