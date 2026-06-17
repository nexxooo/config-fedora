return {
  "olimorris/codecompanion.nvim",
  dependencies = {
    "nvim-lua/plenary.nvim",
    "nvim-treesitter/nvim-treesitter",
    "nvim-telescope/telescope.nvim", -- Optionnel, mais recommandé pour l'UI
  },
  config = function()
    require("codecompanion").setup({
      -- Définition des stratégies par défaut
      strategies = {
        chat = { adapter = "gemini" },
        inline = { adapter = "gemini" },
        agent = { adapter = "gemini" },
      },
      -- Configuration de l'adaptateur Gemini
      adapters = {
        gemini = function()
          return require("codecompanion.adapters").extend("gemini", {
            env = {
              api_key = "GEMINI_API_KEY",
            },
            schema = {
              model = {
                -- On force le modèle le plus puissant pour le code
                default = "gemini-3-flash",
              },
            },
          })
        end,
      },
    })
  end,
}
