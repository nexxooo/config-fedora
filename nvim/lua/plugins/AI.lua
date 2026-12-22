return {
  "olimorris/codecompanion.nvim",
  dependencies = {
    "nvim-lua/plenary.nvim",
    "nvim-treesitter/nvim-treesitter",
    "nvim-telescope/telescope.nvim",
  },
  opts = {
    interactions = {
      chat = { adapter = "gemini" },
      inline = { adapter = "gemini" },
      cmd = { adapter = "gemini" },
    },
    adapters = {
      http = {
        gemini = function()
          return require("codecompanion.adapters").extend("gemini", {
            env = {
              api_key = "GEMINI_API_KEY",
            },
            schema = {
              model = {
                default = "gemini-3.5-flash",
              },
            },
          })
        end,
      },
    },
  },
}
