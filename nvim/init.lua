vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

vim.opt.number = true
vim.opt.scrolloff = 18
vim.opt.wrap = false
vim.opt.clipboard = "unnamedplus"

local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

require("core.lsp")
require("lazy").setup("plugins")

vim.keymap.set("n", "<leader>bv", ":vs<CR>", { desc = "buffer vertical" })
vim.keymap.set("n", "<leader>bh", ":sp<CR>", { desc = "buffer horizontal" })
vim.keymap.set("n", "<leader>bt", ":term<CR>", { desc = "terminal" })

vim.api.nvim_create_autocmd("TermOpen", {
  group = vim.api.nvim_create_augroup("term_escape", { clear = true }),
  callback = function(args)
    vim.keymap.set("t", "<Esc>", [[<C-\><C-n>]], { buffer = args.buf, desc = "Exit terminal mode" })
  end,
})

require("core.touche")
require("core.artisan").setup()
require("core.uml").setup()
