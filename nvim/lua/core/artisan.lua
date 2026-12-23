local M = {}

local NOTIFY_TITLE = "Artisan"
local SERVE_URL = "http://127.0.0.1:8000"
local SPLIT_HEIGHT = 12
local MAX_NOTIFY_LINES = 6

M.MAKE_COMMANDS = {
  {
    label = "Classe (make:class)",
    cmd = "make:class",
    prompt = "Nom de la classe (ex: Services/Foo)",
  },
  {
    label = "Middleware (make:middleware)",
    cmd = "make:middleware",
    prompt = "Nom du middleware (ex: EnsureTokenIsValid)",
  },
  {
    label = "Controller (make:controller)",
    cmd = "make:controller",
    prompt = "Nom du controller (ex: UserController)",
  },
  {
    label = "Controller resource (make:controller --resource)",
    cmd = "make:controller",
    default_args = { "--resource" },
    prompt = "Nom du controller resource",
  },
  {
    label = "Model (make:model)",
    cmd = "make:model",
    prompt = "Nom du model (ex: Post)",
  },
  {
    label = "Model + Migration (make:model -m)",
    cmd = "make:model",
    default_args = { "-m" },
    prompt = "Nom du model (+ migration)",
  },
  {
    label = "Model + Migration + Controller (make:model -mc)",
    cmd = "make:model",
    default_args = { "-mc" },
    prompt = "Nom du model (+ migration + controller)",
  },
  {
    label = "Migration (make:migration)",
    cmd = "make:migration",
    prompt = "Nom de la migration (ex: create_posts_table)",
  },
  {
    label = "Seeder (make:seeder)",
    cmd = "make:seeder",
    prompt = "Nom du seeder (ex: PostSeeder)",
  },
  {
    label = "Request (make:request)",
    cmd = "make:request",
    prompt = "Nom de la FormRequest (ex: StorePostRequest)",
  },
  {
    label = "Enum (make:enum)",
    cmd = "make:enum",
    prompt = "Nom de l'enum",
  },
  {
    label = "Interface (make:interface)",
    cmd = "make:interface",
    prompt = "Nom de l'interface",
  },
}

M.DB_COMMANDS = {
  {
    label = "migrate — Exécuter les migrations",
    args = { "migrate" },
  },
  {
    label = "migrate:fresh — Recréer la BDD (drop + migrate)",
    args = { "migrate:fresh" },
  },
  {
    label = "migrate:fresh --seed — Recréer la BDD + seed",
    args = { "migrate:fresh", "--seed" },
  },
  {
    label = "migrate:refresh — Rollback + re-migrate",
    args = { "migrate:refresh" },
  },
  {
    label = "migrate:refresh --seed — Refresh + seed",
    args = { "migrate:refresh", "--seed" },
  },
  {
    label = "migrate:rollback — Annuler la dernière migration",
    args = { "migrate:rollback" },
  },
  {
    label = "migrate:status — Statut des migrations",
    args = { "migrate:status" },
  },
  {
    label = "db:seed — Exécuter les seeders",
    args = { "db:seed" },
  },
  {
    label = "make:migration — Créer une nouvelle migration",
    cmd = "make:migration",
    prompt = "Nom de la migration (ex: create_posts_table)",
  },
}

local EXTRA_COMPLETIONS = {
  "serve",
  "route:list",
  "cache:clear",
  "config:clear",
  "view:clear",
  "optimize:clear",
  "tinker",
}

local serve_state = nil
local output_bufnr = nil

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = NOTIFY_TITLE })
end

local function strip_ansi(text)
  if not text then
    return ""
  end
  return (text:gsub("\27%[[0-9;]*[a-zA-Z]", ""))
end

local function is_file(path)
  local stat = vim.uv.fs_stat(path)
  return stat ~= nil and stat.type == "file"
end

function M.find_artisan_root(bufnr)
  local root = vim.fs.root(bufnr or 0, { "artisan" })
  if root and is_file(vim.fs.joinpath(root, "artisan")) then
    return root
  end

  local cwd = vim.fn.getcwd()
  if is_file(vim.fs.joinpath(cwd, "artisan")) then
    return cwd
  end

  local cwd_root = vim.fs.root(cwd, { "artisan" })
  if cwd_root and is_file(vim.fs.joinpath(cwd_root, "artisan")) then
    return cwd_root
  end

  notify("Aucun projet Laravel (fichier artisan introuvable)", vim.log.levels.WARN)
  return nil
end

local function collect_candidate_paths(clean_output)
  local candidates = {}
  local seen = {}

  local function add(path)
    if not path or path == "" then
      return
    end
    local normalized = path:gsub("\\", "/"):gsub("^%./", "")
    if not seen[normalized] then
      seen[normalized] = true
      candidates[#candidates + 1] = normalized
    end
  end

  for path in clean_output:gmatch("%[([^%[%]\r\n]+%.php)%]") do
    add(vim.trim(path))
  end

  for migration in clean_output:gmatch("Created Migration:%s*([%w_%-]+)") do
    add("database/migrations/" .. migration .. ".php")
  end

  for path in clean_output:gmatch("(database/migrations/[%w_%-]+%.php)") do
    add(path)
  end

  return candidates
end

function M.parse_created_file(output, root)
  if type(output) ~= "string" or output == "" then
    return nil
  end

  local clean = strip_ansi(output)
  local candidates = collect_candidate_paths(clean)
  if #candidates == 0 then
    return nil
  end

  if not root then
    return candidates[1]
  end

  for _, rel in ipairs(candidates) do
    local full_path = vim.startswith(rel, "/") and rel or vim.fs.joinpath(root, rel)
    if is_file(full_path) then
      return full_path
    end
  end

  return nil
end

local function find_buf_win(bufnr)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
    return nil
  end
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == bufnr then
      return win
    end
  end
  return nil
end

local function is_job_running(job_id)
  if not job_id or job_id <= 0 then
    return false
  end
  return vim.fn.jobwait({ job_id }, 0)[1] == -1
end

local function reconcile_serve_state()
  if not serve_state then
    return nil
  end

  local alive = is_job_running(serve_state.job_id)
  local buf_valid = serve_state.bufnr and vim.api.nvim_buf_is_valid(serve_state.bufnr)
  if not alive or not buf_valid then
    serve_state = nil
    return nil
  end

  if
    not serve_state.winid
    or not vim.api.nvim_win_is_valid(serve_state.winid)
    or vim.api.nvim_win_get_buf(serve_state.winid) ~= serve_state.bufnr
  then
    serve_state.winid = find_buf_win(serve_state.bufnr)
  end

  return serve_state
end

local function open_output_split(title, lines)
  if not output_bufnr or not vim.api.nvim_buf_is_valid(output_bufnr) then
    output_bufnr = vim.api.nvim_create_buf(false, true)
    vim.bo[output_bufnr].buftype = "nofile"
    vim.bo[output_bufnr].bufhidden = "hide"
    vim.bo[output_bufnr].swapfile = false
    vim.bo[output_bufnr].filetype = "artisan-output"
    vim.keymap.set("n", "q", "<cmd>close<CR>", {
      buffer = output_bufnr,
      silent = true,
      desc = "Fermer la sortie Artisan",
    })
  end

  local content = { "# " .. title, "" }
  vim.list_extend(content, lines)

  vim.bo[output_bufnr].modifiable = true
  vim.api.nvim_buf_set_lines(output_bufnr, 0, -1, false, content)
  vim.bo[output_bufnr].modifiable = false

  local win = find_buf_win(output_bufnr)
  if not win then
    local prev_win = vim.api.nvim_get_current_win()
    vim.cmd(("botright %dsplit"):format(SPLIT_HEIGHT))
    win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, output_bufnr)
    if vim.api.nvim_win_is_valid(prev_win) then
      vim.api.nvim_set_current_win(prev_win)
    end
  end

  vim.api.nvim_win_set_cursor(win, { 1, 0 })
end

local function normalize_args(args)
  if type(args) == "string" then
    return vim.split(vim.trim(args), "%s+", { trimempty = true })
  end
  if type(args) == "table" then
    local copy = {}
    for _, item in ipairs(args) do
      if type(item) == "string" and item ~= "" then
        copy[#copy + 1] = item
      end
    end
    return copy
  end
  return {}
end

local function combine_output(stdout, stderr)
  local parts = {}
  local out = vim.trim(strip_ansi(stdout or ""))
  local err = vim.trim(strip_ansi(stderr or ""))
  if out ~= "" then
    parts[#parts + 1] = out
  end
  if err ~= "" then
    parts[#parts + 1] = err
  end
  return table.concat(parts, "\n")
end

function M.run(args, opts)
  opts = opts or {}
  local argv = normalize_args(args)
  if #argv == 0 then
    return
  end

  local root = opts.root or M.find_artisan_root()
  if not root then
    return
  end

  if vim.fn.executable("php") ~= 1 then
    notify("Exécutable 'php' introuvable dans le PATH", vim.log.levels.ERROR)
    return
  end

  local cmd = vim.list_extend({ "php", "artisan" }, argv)
  local label = "php artisan " .. table.concat(argv, " ")
  local is_make = vim.startswith(argv[1], "make:")
  local origin_win = vim.api.nvim_get_current_win()

  vim.system(
    cmd,
    { cwd = root, text = true },
    vim.schedule_wrap(function(obj)
      local combined = combine_output(obj.stdout, obj.stderr)
      local lines = combined ~= "" and vim.split(combined, "\n", { plain = true }) or {}

      if obj.code ~= 0 then
        if #lines == 0 then
          lines = { ("Commande échouée (code %d)"):format(obj.code) }
        end
        open_output_split(label .. (" [erreur %d]"):format(obj.code), lines)
        notify(label .. (" : échec (code %d)"):format(obj.code), vim.log.levels.ERROR)
        return
      end

      if is_make then
        local created = M.parse_created_file(obj.stdout or combined, root)
        if created then
          if vim.api.nvim_win_is_valid(origin_win) then
            vim.api.nvim_set_current_win(origin_win)
          end
          vim.cmd.edit(vim.fn.fnameescape(created))
        end
      end

      if #lines > MAX_NOTIFY_LINES then
        open_output_split(label, lines)
      else
        notify(combined ~= "" and combined or (label .. " : OK"), vim.log.levels.INFO)
      end
    end)
  )
end

function M.serve_toggle()
  local state = reconcile_serve_state()
  if state then
    if state.winid and vim.api.nvim_win_is_valid(state.winid) then
      pcall(vim.api.nvim_win_close, state.winid, true)
      state.winid = nil
      return
    end

    local prev_win = vim.api.nvim_get_current_win()
    vim.cmd(("botright %dsplit"):format(SPLIT_HEIGHT))
    local win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, state.bufnr)
    state.winid = win
    local last_line = vim.api.nvim_buf_line_count(state.bufnr)
    pcall(vim.api.nvim_win_set_cursor, win, { last_line, 0 })
    if vim.api.nvim_win_is_valid(prev_win) then
      vim.api.nvim_set_current_win(prev_win)
    end
    return
  end

  local root = M.find_artisan_root()
  if not root then
    return
  end

  if vim.fn.executable("php") ~= 1 then
    notify("Exécutable 'php' introuvable dans le PATH", vim.log.levels.ERROR)
    return
  end

  local prev_win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.cmd(("botright %dsplit"):format(SPLIT_HEIGHT))
  local win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(win, buf)

  local job_id
  job_id = vim.fn.jobstart({ "php", "artisan", "serve" }, {
    cwd = root,
    term = true,
    on_exit = vim.schedule_wrap(function(_, code)
      if serve_state and serve_state.job_id == job_id then
        serve_state = nil
        if code ~= 0 and code ~= 143 and code ~= 130 then
          notify(("Serveur Laravel arrêté (code %d)"):format(code), vim.log.levels.WARN)
        end
      end
    end),
  })

  if not job_id or job_id <= 0 then
    pcall(vim.api.nvim_win_close, win, true)
    pcall(vim.api.nvim_buf_delete, buf, { force = true })
    notify("Impossible de démarrer 'php artisan serve'", vim.log.levels.ERROR)
    return
  end

  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].buflisted = false
  serve_state = {
    job_id = job_id,
    bufnr = buf,
    winid = win,
    root = root,
  }

  if vim.api.nvim_win_is_valid(prev_win) then
    vim.api.nvim_set_current_win(prev_win)
  end

  notify(("Serveur Laravel démarré (%s)"):format(SERVE_URL), vim.log.levels.INFO)
end

function M.serve_stop()
  local state = reconcile_serve_state()
  if not state then
    notify("Aucun serveur Laravel actif", vim.log.levels.INFO)
    return
  end

  serve_state = nil
  pcall(vim.fn.jobstop, state.job_id)

  if state.winid and vim.api.nvim_win_is_valid(state.winid) then
    pcall(vim.api.nvim_win_close, state.winid, true)
  end
  if state.bufnr and vim.api.nvim_buf_is_valid(state.bufnr) then
    pcall(vim.api.nvim_buf_delete, state.bufnr, { force = true })
  end

  notify("Serveur Laravel arrêté", vim.log.levels.INFO)
end

local function run_spec(spec, root)
  if spec.prompt then
    vim.ui.input({ prompt = spec.prompt .. " : " }, function(input)
      if not input then
        return
      end
      local user_args = normalize_args(input)
      if #user_args == 0 then
        return
      end

      local argv = { spec.cmd }
      vim.list_extend(argv, user_args)
      if spec.default_args then
        for _, flag in ipairs(spec.default_args) do
          if not vim.tbl_contains(argv, flag) then
            argv[#argv + 1] = flag
          end
        end
      end

      M.run(argv, { root = root })
    end)
    return
  end

  M.run(spec.args, { root = root })
end

function M.make_menu()
  local root = M.find_artisan_root()
  if not root then
    return
  end

  vim.ui.select(M.MAKE_COMMANDS, {
    prompt = "Artisan Make :",
    format_item = function(item)
      return item.label
    end,
  }, function(choice)
    if choice then
      run_spec(choice, root)
    end
  end)
end

function M.db_menu()
  local root = M.find_artisan_root()
  if not root then
    return
  end

  vim.ui.select(M.DB_COMMANDS, {
    prompt = "Artisan Base de données :",
    format_item = function(item)
      return item.label
    end,
  }, function(choice)
    if choice then
      run_spec(choice, root)
    end
  end)
end

function M.menu()
  local root = M.find_artisan_root()
  if not root then
    return
  end

  local running = reconcile_serve_state() ~= nil
  local entries = {
    {
      label = running and "Serveur — Afficher / Masquer (actif)" or "Serveur — Démarrer (php artisan serve)",
      action = M.serve_toggle,
    },
    {
      label = "Serveur — Arrêter",
      action = M.serve_stop,
    },
    {
      label = "Make — Classe, middleware, controller, model, ...",
      action = M.make_menu,
    },
    {
      label = "Base de données — Migrate, fresh, refresh, rollback, seed",
      action = M.db_menu,
    },
    {
      label = "Commande libre — php artisan <args>",
      action = function()
        vim.ui.input({ prompt = "php artisan " }, function(input)
          if input and vim.trim(input) ~= "" then
            M.run(input, { root = root })
          end
        end)
      end,
    },
  }

  vim.ui.select(entries, {
    prompt = "Laravel Artisan :",
    format_item = function(item)
      return item.label
    end,
  }, function(choice)
    if choice then
      choice.action()
    end
  end)
end

local function build_completions()
  local seen = {}
  local list = {}

  local function add(cmd)
    if cmd and not seen[cmd] then
      seen[cmd] = true
      list[#list + 1] = cmd
    end
  end

  for _, spec in ipairs(M.MAKE_COMMANDS) do
    add(spec.cmd)
  end
  for _, spec in ipairs(M.DB_COMMANDS) do
    add(spec.cmd or (spec.args and spec.args[1]))
  end
  for _, cmd in ipairs(EXTRA_COMPLETIONS) do
    add(cmd)
  end

  table.sort(list)
  return list
end

local function is_php_or_blade(bufnr)
  local ft = vim.bo[bufnr].filetype
  if ft == "php" or ft == "blade" then
    return true
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  return name:match("%.php$") ~= nil or name:match("%.blade%.php$") ~= nil
end

local function attach_keymaps(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) or not is_php_or_blade(bufnr) then
    return
  end

  local opts = function(desc)
    return { buffer = bufnr, desc = desc }
  end

  vim.keymap.set("n", "<leader>la", M.menu, opts("Laravel: Menu Artisan"))
  vim.keymap.set("n", "<leader>ls", M.serve_toggle, opts("Laravel: Serveur (start/toggle)"))
  vim.keymap.set("n", "<leader>lS", M.serve_stop, opts("Laravel: Arrêter serveur"))
  vim.keymap.set("n", "<leader>lm", M.make_menu, opts("Laravel: Make (classe, middleware, ...)"))
  vim.keymap.set("n", "<leader>ld", M.db_menu, opts("Laravel: Base de données (migrate, fresh, ...)"))

  local ok_wk, wk = pcall(require, "which-key")
  if ok_wk then
    wk.add({
      { "<leader>l", group = "Laravel", icon = " ", buffer = bufnr },
    })
  end
end

function M.setup()
  local completions = build_completions()

  vim.api.nvim_create_user_command("Artisan", function(cmd_opts)
    if #cmd_opts.fargs == 0 then
      M.menu()
      return
    end
    M.run(cmd_opts.fargs)
  end, {
    nargs = "*",
    desc = "Exécuter une commande Laravel Artisan",
    complete = function(arg_lead, cmd_line)
      local parts = vim.split(cmd_line, "%s+", { trimempty = true })
      if #parts > 2 or (#parts == 2 and cmd_line:sub(-1):match("%s")) then
        return {}
      end
      return vim.tbl_filter(function(item)
        return vim.startswith(item, arg_lead)
      end, completions)
    end,
  })

  local group = vim.api.nvim_create_augroup("core_artisan", { clear = true })

  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
      local state = reconcile_serve_state()
      if state then
        pcall(vim.fn.jobstop, state.job_id)
        serve_state = nil
      end
    end,
  })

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
