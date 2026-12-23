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

      local cpu_count = #(vim.uv.cpu_info() or {})
      local phpactor_workers = math.max(2, math.min(6, cpu_count > 0 and cpu_count or 4))

      vim.lsp.config("phpactor", {
        workspace_required = false,
        init_options = {
          ["indexer.parallel_workers"] = phpactor_workers,
        },
        root_dir = function(bufnr, on_dir)
          local fname = vim.api.nvim_buf_get_name(bufnr)
          local root = vim.fs.root(bufnr, { "composer.json", ".git", ".phpactor.json", ".phpactor.yml" })
          on_dir(root or (fname ~= "" and vim.fs.dirname(fname)) or vim.fn.getcwd())
        end,
      })

      vim.api.nvim_create_autocmd("LspProgress", {
        group = vim.api.nvim_create_augroup("phpactor_refresh_after_index", { clear = true }),
        callback = function(args)
          local client = vim.lsp.get_client_by_id(args.data.client_id)
          if not client or client.name ~= "phpactor" then
            return
          end
          local value = args.data.params and args.data.params.value
          if value and value.kind == "end" then
            for bufnr in pairs(client.attached_buffers) do
              if vim.api.nvim_buf_is_valid(bufnr) and vim.api.nvim_buf_is_loaded(bufnr) then
                client:notify("textDocument/didSave", {
                  textDocument = { uri = vim.uri_from_bufnr(bufnr) },
                })
              end
            end
          end
        end,
      })

      require("mason-lspconfig").setup({
        ensure_installed = { "lua_ls", "clangd", "pyright", "jdtls", "phpactor" },
        automatic_enable = {
          -- jdtls is started and managed by nvim-jdtls in ftplugin/java.lua;
          -- intelephense is excluded so it does not duplicate diagnostics alongside phpactor
          exclude = { "jdtls", "intelephense" },
        },
      })
    end,
  },
}
