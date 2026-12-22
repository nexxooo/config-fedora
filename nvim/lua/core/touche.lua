-- Telescope
vim.keymap.set("n", "<leader>tf", function()
  require("telescope.builtin").find_files()
end, { desc = "find file" })
vim.keymap.set("n", "<leader>tg", function()
  require("telescope.builtin").live_grep()
end, { desc = "grep" })
vim.keymap.set("n", "<leader>tb", function()
  require("telescope.builtin").buffers()
end, { desc = "buffer" })

-- Navigation entre fenêtres
vim.keymap.set("n", "<C-h>", function()
  require("smart-splits").move_cursor_left()
end, { desc = "Move to left split" })
vim.keymap.set("n", "<C-j>", function()
  require("smart-splits").move_cursor_down()
end, { desc = "Move to lower split" })
vim.keymap.set("n", "<C-k>", function()
  require("smart-splits").move_cursor_up()
end, { desc = "Move to upper split" })
vim.keymap.set("n", "<C-l>", function()
  require("smart-splits").move_cursor_right()
end, { desc = "Move to right split" })

-- Redimensionner
vim.keymap.set("n", "<A-h>", function()
  require("smart-splits").resize_left()
end, { desc = "Resize split left" })
vim.keymap.set("n", "<A-j>", function()
  require("smart-splits").resize_down()
end, { desc = "Resize split down" })
vim.keymap.set("n", "<A-k>", function()
  require("smart-splits").resize_up()
end, { desc = "Resize split up" })
vim.keymap.set("n", "<A-l>", function()
  require("smart-splits").resize_right()
end, { desc = "Resize split right" })

-- Explorateur de fichiers
vim.keymap.set("n", "<leader>e", "<cmd>Neotree toggle filesystem reveal left<CR>", { desc = "explorer" })

-- Formatage
vim.keymap.set("n", "<leader>f", function()
  require("conform").format({ lsp_format = "fallback" })
end, { desc = "Formatage du fichier" })
