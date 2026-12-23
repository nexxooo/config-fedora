return {
  "aklt/plantuml-syntax",
  ft = { "plantuml", "puml", "pu", "uml" },
  init = function()
    vim.filetype.add({
      extension = {
        puml = "plantuml",
        pu = "plantuml",
        plantuml = "plantuml",
      },
    })
  end,
}
