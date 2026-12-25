-- Use the Python LSP chosen in config/options.lua (vim.g.lazyvim_python_lsp) from
-- mise's install instead of letting mason download its own copy.
return {
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      local lsp = vim.g.lazyvim_python_lsp
      opts.servers[lsp] = vim.tbl_deep_extend("force", opts.servers[lsp] or {}, { mason = false })
    end,
  },
}
