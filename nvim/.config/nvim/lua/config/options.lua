-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here
vim.cmd("let g:netrw_liststyle = 3")

-- Setting snacks as the default picker
vim.g.lazyvim_picker = "snacks"

-- Set line numbers
vim.opt.relativenumber = true
vim.opt.number = true

vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.shiftwidth = 4
vim.opt.expandtab = true
vim.opt.autoindent = true
vim.opt.smartindent = true
vim.opt.laststatus = 3

vim.opt.wrap = true -- disable line wrap

--  search settings
vim.opt.ignorecase = true -- search is case insensitive by default
vim.opt.smartcase = true -- mixed case in search will be made case sensistive
vim.opt.incsearch = true

-- backup and undo opts
vim.opt.swapfile = false
vim.opt.backup = false
vim.opt.undodir = os.getenv("HOME") .. "/.nvim/undodir"
vim.opt.undofile = true

-- nav settings
vim.opt.scrolloff = 8 -- never more than 8 lines at the end of the file

vim.opt.cursorline = true

vim.opt.termguicolors = true -- turning on termguicolors for tokyonight colorscheme to work
vim.opt.background = "dark" -- colorschemes that can be both light or dark will use the dark mode
vim.opt.signcolumn = "yes" -- show sign column such that text doesn't shift

vim.opt.backspace = "indent,eol,start" -- allow backspace on indent, end of line or inset mode start position

-- Uncomment the following line to user the system clipboard
vim.opt.clipboard = "unnamed,unnamedplus" -- use system clipboard as default register

-- Concealer for Neorg & Obsidian
vim.o.conceallevel = 2

-- Split window behavior
vim.opt.splitright = true -- split window to the right as default
vim.opt.splitbelow = true -- split window bottom as default

-- Node provider: the "neovim" npm package is installed by mise (npm:neovim = "latest"),
-- not in npm's global root where nvim looks for it, so point nvim at it directly.
local mise_data = vim.env.MISE_DATA_DIR or ((vim.env.XDG_DATA_HOME or vim.fn.expand("~/.local/share")) .. "/mise")
local node_host = mise_data .. "/installs/npm-neovim/latest/node_modules/neovim/bin/cli.js"
if vim.uv.fs_stat(node_host) then
  vim.g.node_host_prog = node_host
end

-- Python LSP for LazyVim's python extra: pyrefly by default. Compare others without
-- editing config: NVIM_PYTHON_LSP=pyright nvim (or =ty).
-- The servers come from mise, not mason (lua/plugins/python.lua).
vim.g.lazyvim_python_lsp = vim.env.NVIM_PYTHON_LSP or "pyrefly"
