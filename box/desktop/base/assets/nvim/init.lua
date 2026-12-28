-- Nakaniwa — a small Neovim setup (installed by the base rice only when you have no config of your own)
vim.o.number = true
vim.o.relativenumber = false
vim.o.cursorline = true
vim.o.mouse = "a"
vim.o.clipboard = "unnamedplus"     -- the clipboard shared with Windows
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.expandtab = true
vim.o.shiftwidth = 4
vim.o.tabstop = 4
vim.o.signcolumn = "yes"
vim.o.scrolloff = 6
vim.o.splitright = true
vim.o.splitbelow = true
vim.o.undofile = true
vim.o.laststatus = 3
vim.o.winborder = "rounded"
pcall(vim.cmd.colorscheme, "jade-tide")
