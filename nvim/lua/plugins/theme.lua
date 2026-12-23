local state_file = (vim.env.XDG_STATE_HOME or (vim.env.HOME .. "/.local/state"))
  .. "/dotfiles-theme/current"

local THEMES = {
  gruvbox = "gruvbox",
  vague = "vague",
}

local function read_theme()
  local f = io.open(state_file, "r")
  if not f then
    return "gruvbox"
  end
  local name = vim.trim(f:read("*l") or "")
  f:close()
  return THEMES[name] or "gruvbox"
end

local function apply_theme()
  local scheme = read_theme()
  pcall(vim.cmd.colorscheme, scheme)
  if package.loaded["lualine"] then
    pcall(function()
      require("lualine").setup({ options = { theme = "auto" } })
    end)
  end
end

return {
  {
    "vague-theme/vague.nvim",
    lazy = false,
    priority = 1000,
    opts = {},
  },
  {
    "ellisonleao/gruvbox.nvim",
    lazy = false,
    priority = 1000,
    dependencies = { "vague-theme/vague.nvim" },
    config = function()
      apply_theme()

      vim.api.nvim_create_autocmd("Signal", {
        group = vim.api.nvim_create_augroup("dotfiles_theme_reload", { clear = true }),
        pattern = "SIGUSR1",
        callback = function()
          vim.schedule(apply_theme)
        end,
      })
    end,
  },
}
