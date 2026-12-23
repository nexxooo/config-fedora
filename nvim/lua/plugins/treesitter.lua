return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  lazy = false,
  build = ":TSUpdate",
  config = function()
    local ts = require("nvim-treesitter")
    ts.setup()

    local parsers = {
      "c",
      "lua",
      "vim",
      "vimdoc",
      "markdown",
      "markdown_inline",
      "java",
      "c_sharp",
      "python",
      "bash",
      "php",
      "regex",
      "html",
      "yaml",
    }

    local installed = {}
    for _, lang in ipairs(ts.get_installed()) do
      installed[lang] = true
    end

    local missing = {}
    for _, lang in ipairs(parsers) do
      if not installed[lang] then
        table.insert(missing, lang)
      end
    end
    if #missing > 0 then
      ts.install(missing)
    end

    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("treesitter_highlight", { clear = true }),
      callback = function()
        pcall(vim.treesitter.start)
      end,
    })
  end,
}
