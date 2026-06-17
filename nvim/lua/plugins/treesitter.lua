return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  build = ":TSUpdate",
  config = function()
    -- 1. Initialisation minimale du plugin (sans arguments)
    require("nvim-treesitter").setup()

    -- 2. Remplacement de l'ancien 'ensure_installed'
    local parsers = { 
      "c", "lua", "vim", "vimdoc", "markdown", "markdown_inline", 
      "java", "c_sharp", "python", "bash" 
    }
    require("nvim-treesitter").install(parsers)

    -- 3. Remplacement de l'ancienne option `highlight = { enable = true }`
    -- On utilise maintenant l'API native de Neovim pour démarrer Treesitter automatiquement :
    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("treesitter_highlight", { clear = true }),
      callback = function()
        pcall(vim.treesitter.start)
      end,
    })
  end,
}
