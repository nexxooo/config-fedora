return {
  "stevearc/conform.nvim",
  opts = {
    default_format_opts = {
      lsp_format = "fallback",
    },
    formatters_by_ft = {
      lua = { "stylua" },
      cs = { "csharpier" },
      python = { "ruff_format" },
    },
  },
}
