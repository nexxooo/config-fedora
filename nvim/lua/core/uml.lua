local M = {}

local uv = vim.uv or vim.loop

local PLANTUML_EXTS = {
  puml = true,
  pu = true,
  uml = true,
  plantuml = true,
}

local IUT_TEMPLATE = table.concat({
  "@startuml",
  "skinparam classAttributeIconSize 0",
  "skinparam classFontStyle Bold",
  "skinparam style strictuml",
  "hide empty members",
  "",
  "class Exemple {",
  "  - nom : String",
  "  + <<create>> Exemple(nom : String)",
  "  + getNom() : String",
  "}",
  "",
  "@enduml",
  "",
}, "\n")

local watched_bufs = {}

local function home_dir()
  return vim.env.HOME or vim.fn.expand("~")
end

local function normalize_path(path)
  if not path or path == "" then
    return ""
  end
  local real = uv.fs_realpath(path)
  return real or vim.fn.fnamemodify(path, ":p")
end

local function find_plantuml_cmd()
  local exe = vim.fn.exepath("plantuml")
  if exe ~= "" then
    return { exe }
  end

  local java = vim.fn.exepath("java")
  if java ~= "" then
    local jar_candidates = {
      vim.fn.stdpath("data") .. "/plantuml/plantuml.jar",
      home_dir() .. "/.local/share/plantuml/plantuml.jar",
    }
    for _, jar in ipairs(jar_candidates) do
      if uv.fs_stat(jar) then
        return { java, "-jar", jar }
      end
    end
  end

  vim.notify(
    "plantuml introuvable. Installe-le avec : sudo dnf install -y plantuml",
    vim.log.levels.WARN
  )
  return nil
end

local function find_java_to_puml()
  local exe = vim.fn.exepath("java-to-puml")
  if exe ~= "" then
    return exe
  end

  local fallback = home_dir() .. "/.local/bin/java-to-puml"
  if vim.fn.executable(fallback) == 1 then
    return fallback
  end

  vim.notify(
    "java-to-puml introuvable dans le PATH ou ~/.local/bin/java-to-puml",
    vim.log.levels.ERROR
  )
  return nil
end

local function get_puml_path(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" then
    vim.notify("Sauvegarde d'abord le fichier .puml avant de le compiler", vim.log.levels.WARN)
    return nil
  end

  local ext = vim.fn.fnamemodify(name, ":e"):lower()
  if not PLANTUML_EXTS[ext] and vim.bo[bufnr].filetype ~= "plantuml" then
    vim.notify("Le buffer courant n'est pas un fichier PlantUML (.puml)", vim.log.levels.WARN)
    return nil
  end

  return vim.fn.fnamemodify(name, ":p")
end

local function find_window_for_file(target_path)
  local target_norm = normalize_path(target_path)
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    local name = vim.api.nvim_buf_get_name(buf)
    if name ~= "" and normalize_path(name) == target_norm then
      return win
    end
  end
  return nil
end

local function reload_preview_window(win)
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  vim.api.nvim_win_call(win, function()
    vim.cmd("silent! edit!")
  end)
end

local function open_or_refresh_preview(png_path, open_if_missing)
  if not uv.fs_stat(png_path) then
    vim.notify("Image générée introuvable : " .. png_path, vim.log.levels.ERROR)
    return
  end

  local existing_win = find_window_for_file(png_path)
  if existing_win then
    reload_preview_window(existing_win)
    return
  end

  if not open_if_missing then
    return
  end

  local src_win = vim.api.nvim_get_current_win()
  vim.cmd("rightbelow vsplit " .. vim.fn.fnameescape(png_path))
  if vim.api.nvim_win_is_valid(src_win) then
    vim.api.nvim_set_current_win(src_win)
  end
end

local function render_buffer(bufnr, format, callback, quiet)
  local fmt = (format == "svg") and "svg" or "png"
  local puml_path = get_puml_path(bufnr)
  if not puml_path then
    return
  end

  local base_cmd = find_plantuml_cmd()
  if not base_cmd then
    return
  end

  if vim.api.nvim_buf_is_valid(bufnr) and vim.bo[bufnr].modified then
    vim.api.nvim_buf_call(bufnr, function()
      vim.cmd("silent write")
    end)
  end

  local cmd = vim.list_extend(vim.deepcopy(base_cmd), { "-t" .. fmt, puml_path })
  local out_path = vim.fn.fnamemodify(puml_path, ":r") .. "." .. fmt

  vim.system(cmd, { text = true }, vim.schedule_wrap(function(res)
    if res.code ~= 0 then
      local msg = (res.stderr and res.stderr ~= "") and res.stderr or (res.stdout or "Erreur inconnue")
      vim.notify("Échec de compilation PlantUML :\n" .. vim.trim(msg), vim.log.levels.ERROR)
      if callback then
        callback(nil)
      end
      return
    end

    if not quiet then
      vim.notify("UML compilé : " .. out_path, vim.log.levels.INFO)
    end
    if callback then
      callback(out_path)
    end
  end))
end

local function detect_java_root()
  local buf_path = vim.api.nvim_buf_get_name(0)
  local start_dir = (buf_path ~= "") and vim.fn.fnamemodify(buf_path, ":p:h") or vim.fn.getcwd()
  local markers = { "pom.xml", "build.gradle", "build.gradle.kts", ".git" }

  if vim.fs and vim.fs.root then
    local root = vim.fs.root(start_dir, markers)
    if root then
      return root
    end
  end

  return vim.fn.getcwd()
end

function M.new_diagram()
  vim.ui.input({ prompt = "Nouveau diagramme PlantUML : ", default = "diagram.puml" }, function(input)
    if not input then
      return
    end
    local trimmed = vim.trim(input)
    if trimmed == "" then
      return
    end

    if vim.fn.fnamemodify(trimmed, ":e") == "" then
      trimmed = trimmed .. ".puml"
    end

    local target = vim.fn.fnamemodify(trimmed, ":p")
    if not uv.fs_stat(target) then
      local parent = vim.fn.fnamemodify(target, ":h")
      vim.fn.mkdir(parent, "p")
      local fd, err = io.open(target, "w")
      if not fd then
        vim.notify("Impossible de créer " .. target .. " : " .. tostring(err), vim.log.levels.ERROR)
        return
      end
      fd:write(IUT_TEMPLATE)
      fd:close()
    end

    vim.cmd("edit " .. vim.fn.fnameescape(target))
  end)
end

function M.generate_from_java()
  local exe = find_java_to_puml()
  if not exe then
    return
  end

  local root = detect_java_root()
  local project_name = vim.fn.fnamemodify(root, ":t")
  if project_name == "" then
    project_name = "diagram"
  end
  local default_out = root .. "/" .. project_name .. ".puml"

  vim.ui.input({ prompt = "Fichier .puml de sortie : ", default = default_out }, function(input)
    if not input then
      return
    end
    local out_path = vim.trim(input)
    if out_path == "" then
      return
    end
    out_path = vim.fn.fnamemodify(out_path, ":p")

    vim.system({ exe, root, "-o", out_path }, { text = true }, vim.schedule_wrap(function(res)
      if res.code ~= 0 then
        local msg = (res.stderr and res.stderr ~= "") and res.stderr or "Erreur java-to-puml"
        vim.notify("Échec java-to-puml :\n" .. vim.trim(msg), vim.log.levels.ERROR)
        return
      end

      vim.notify("Diagramme UML généré : " .. out_path, vim.log.levels.INFO)
      vim.cmd("edit " .. vim.fn.fnameescape(out_path))
    end))
  end)
end

function M.render(format, callback)
  local bufnr = vim.api.nvim_get_current_buf()
  render_buffer(bufnr, format or "png", callback, false)
end

function M.preview()
  local bufnr = vim.api.nvim_get_current_buf()
  render_buffer(bufnr, "png", function(png_path)
    if png_path then
      open_or_refresh_preview(png_path, true)
    end
  end, false)
end

function M.open_external()
  local opener = vim.fn.exepath("xdg-open")
  if opener == "" then
    vim.notify("xdg-open introuvable", vim.log.levels.ERROR)
    return
  end

  local bufnr = vim.api.nvim_get_current_buf()
  local function launch(path)
    vim.system({ opener, path }, { detach = true })
    vim.notify("Ouverture externe : " .. path, vim.log.levels.INFO)
  end

  render_buffer(bufnr, "svg", function(svg_path)
    if svg_path and uv.fs_stat(svg_path) then
      launch(svg_path)
      return
    end

    render_buffer(bufnr, "png", function(png_path)
      if png_path and uv.fs_stat(png_path) then
        launch(png_path)
      end
    end, true)
  end, true)
end

function M.toggle_watch()
  local bufnr = vim.api.nvim_get_current_buf()
  if not get_puml_path(bufnr) then
    return
  end

  local existing = watched_bufs[bufnr]
  if existing then
    pcall(vim.api.nvim_del_augroup_by_id, existing)
    watched_bufs[bufnr] = nil
    vim.notify("Auto-render UML désactivé", vim.log.levels.INFO)
    return
  end

  local group = vim.api.nvim_create_augroup("UmlWatch_" .. bufnr, { clear = true })
  watched_bufs[bufnr] = group

  vim.api.nvim_create_autocmd("BufWritePost", {
    group = group,
    buffer = bufnr,
    callback = function()
      render_buffer(bufnr, "png", function(png_path)
        if png_path then
          open_or_refresh_preview(png_path, false)
        end
      end, true)
    end,
  })

  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    buffer = bufnr,
    callback = function()
      watched_bufs[bufnr] = nil
    end,
  })

  vim.notify("Auto-render UML activé pour ce buffer", vim.log.levels.INFO)
end

local UML_FILETYPES = {
  java = true,
  plantuml = true,
  puml = true,
  pu = true,
  uml = true,
}

local function is_java_or_puml(bufnr)
  if UML_FILETYPES[vim.bo[bufnr].filetype] then
    return true
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" then
    return false
  end
  local ext = vim.fn.fnamemodify(name, ":e"):lower()
  return ext == "java" or PLANTUML_EXTS[ext] == true
end

local function attach_keymaps(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) or not is_java_or_puml(bufnr) then
    return
  end

  local opts = function(desc)
    return { buffer = bufnr, desc = desc }
  end

  vim.keymap.set("n", "<leader>un", M.new_diagram, opts("Nouveau diagramme UML"))
  vim.keymap.set("n", "<leader>ug", M.generate_from_java, opts("Générer UML depuis Java"))
  vim.keymap.set("n", "<leader>ur", function()
    M.render("png")
  end, opts("Compiler UML (png)"))
  vim.keymap.set("n", "<leader>up", M.preview, opts("Prévisualiser UML (split)"))
  vim.keymap.set("n", "<leader>uo", M.open_external, opts("Ouvrir UML en externe"))
  vim.keymap.set("n", "<leader>uw", M.toggle_watch, opts("Auto-render UML (watch)"))

  local ok_wk, wk = pcall(require, "which-key")
  if ok_wk then
    wk.add({
      { "<leader>u", group = "UML", icon = "󰙅 ", buffer = bufnr },
    })
  end
end

function M.setup()
  vim.api.nvim_create_user_command("UmlNew", function()
    M.new_diagram()
  end, { desc = "Créer un nouveau diagramme PlantUML (IUT strictuml)" })

  vim.api.nvim_create_user_command("UmlFromJava", function()
    M.generate_from_java()
  end, { desc = "Générer un diagramme .puml depuis le projet Java" })

  vim.api.nvim_create_user_command("UmlRender", function(opts)
    local fmt = (opts.args and opts.args ~= "") and opts.args or "png"
    M.render(fmt)
  end, {
    nargs = "?",
    complete = function()
      return { "png", "svg" }
    end,
    desc = "Compiler le diagramme PlantUML courant en png ou svg",
  })

  vim.api.nvim_create_user_command("UmlPreview", function()
    M.preview()
  end, { desc = "Prévisualiser le diagramme PlantUML dans un split Neovim" })

  vim.api.nvim_create_user_command("UmlOpen", function()
    M.open_external()
  end, { desc = "Ouvrir le diagramme PlantUML avec xdg-open" })

  vim.api.nvim_create_user_command("UmlWatch", function()
    M.toggle_watch()
  end, { desc = "Activer/désactiver la compilation UML à la sauvegarde" })

  local group = vim.api.nvim_create_augroup("core_uml", { clear = true })
  vim.api.nvim_create_autocmd({ "FileType", "BufReadPost", "BufNewFile" }, {
    group = group,
    callback = function(args)
      attach_keymaps(args.buf)
    end,
  })

  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(bufnr) then
      attach_keymaps(bufnr)
    end
  end
end

return M
