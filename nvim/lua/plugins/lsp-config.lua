return {
  {
    "mason-org/mason.nvim",
    opts = {},
  },
  {
    "mason-org/mason-lspconfig.nvim",
    dependencies = {
      "mason-org/mason.nvim",
      "neovim/nvim-lspconfig",
      "saghen/blink.cmp",
    },
    config = function()
      local ok_blink, blink = pcall(require, "blink.cmp")
      if ok_blink then
        vim.lsp.config("*", {
          capabilities = blink.get_lsp_capabilities(),
        })
      end

      vim.lsp.config("lua_ls", {
        settings = {
          Lua = {
            runtime = { version = "LuaJIT" },
            workspace = {
              checkThirdParty = false,
              library = { vim.env.VIMRUNTIME },
            },
            diagnostics = {
              globals = { "vim" },
            },
            codeLens = { enable = true },
            hint = { enable = true, semicolon = "Disable" },
          },
        },
      })

      require("mason-lspconfig").setup({
        ensure_installed = { "lua_ls", "clangd", "pyright", "jdtls" },
        automatic_enable = {
          -- jdtls is started and managed by nvim-jdtls in ftplugin/java.lua
          exclude = { "jdtls" },
        },
      })
    end,
  },
}
