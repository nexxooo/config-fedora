local ok_jdtls, jdtls = pcall(require, "jdtls")
if not ok_jdtls then
  return
end

local mason_path = vim.fn.stdpath("data") .. "/mason"
local jdtls_bin = mason_path .. "/bin/jdtls"
if vim.fn.executable(jdtls_bin) ~= 1 then
  jdtls_bin = vim.fn.exepath("jdtls")
end
if jdtls_bin == "" then
  vim.notify("jdtls introuvable. Lance :MasonInstall jdtls", vim.log.levels.WARN)
  return
end

local function read_package_name(filepath)
  local fd = io.open(filepath, "r")
  if not fd then
    return nil
  end
  local pkg = nil
  for _ = 1, 40 do
    local line = fd:read("*l")
    if not line then
      break
    end
    local match = line:match("^%s*package%s+([%w_%.]+)%s*;")
    if match then
      pkg = match
      break
    end
  end
  fd:close()
  return pkg
end

local function infer_package_root(filepath)
  local dir = vim.fn.fnamemodify(filepath, ":p:h")
  local pkg = read_package_name(filepath)
  if not pkg or pkg == "" then
    return dir
  end
  local pkg_path = pkg:gsub("%.", "/")
  local suffix = "/" .. pkg_path
  if dir:sub(-#suffix) == suffix then
    local root = dir:sub(1, #dir - #suffix)
    return root ~= "" and root or "/"
  end
  return dir
end

local function find_root_dir(bufnr)
  local tiers = {
    { "mvnw", "gradlew", "settings.gradle", "settings.gradle.kts" },
    { "pom.xml", "build.gradle", "build.gradle.kts", "build.xml" },
    { ".git" },
    { ".project", ".classpath", ".idea" },
  }
  for _, markers in ipairs(tiers) do
    local root = vim.fs.root(bufnr, markers)
    if root then
      return root
    end
  end
  local fname = vim.api.nvim_buf_get_name(bufnr)
  if fname ~= "" then
    return infer_package_root(fname)
  end
  return vim.fn.getcwd()
end

local function has_managed_build(root_dir)
  local build_files = {
    "pom.xml",
    "build.gradle",
    "build.gradle.kts",
    "settings.gradle",
    "settings.gradle.kts",
    ".classpath",
  }
  for _, file in ipairs(build_files) do
    if vim.uv.fs_stat(root_dir .. "/" .. file) then
      return true
    end
  end
  return false
end

local function normalize_rel(path)
  path = path:gsub("^/+", ""):gsub("/+$", "")
  if path == "" then
    return "."
  end
  return path
end

local function parse_iml_files(root_dir, source_set, lib_set)
  local iml_files = {}
  for _, dir in ipairs({ root_dir, root_dir .. "/.idea" }) do
    local handle = vim.uv.fs_scandir(dir)
    if handle then
      while true do
        local name, ftype = vim.uv.fs_scandir_next(handle)
        if not name then
          break
        end
        if (ftype == "file" or ftype == "link") and name:match("%.iml$") then
          table.insert(iml_files, dir .. "/" .. name)
        end
      end
    end
  end

  for _, iml in ipairs(iml_files) do
    local fd = io.open(iml, "r")
    if fd then
      local content = fd:read("*a")
      fd:close()
      for rel in content:gmatch('<sourceFolder[^>]-url="file://%$MODULE_DIR%$/?([^"]*)"') do
        rel = normalize_rel(rel)
        local full = rel == "." and root_dir or (root_dir .. "/" .. rel)
        local st = vim.uv.fs_stat(full)
        if st and st.type == "directory" then
          source_set[rel] = true
        end
      end
      for jar in content:gmatch('<root[^>]-url="jar://%$MODULE_DIR%$/([^"]-%.jar)!/"') do
        jar = normalize_rel(jar)
        if vim.uv.fs_stat(root_dir .. "/" .. jar) then
          lib_set[jar] = true
        end
      end
    end
  end
end

local IGNORED_DIRS = {
  [".git"] = true,
  [".idea"] = true,
  [".gradle"] = true,
  [".vscode"] = true,
  ["out"] = true,
  ["bin"] = true,
  ["build"] = true,
  ["target"] = true,
  ["node_modules"] = true,
}

local function scan_java_source_roots(root_dir, source_set)
  local default_pkg_dirs = {}

  local function walk(dir, rel_dir, depth)
    if depth > 6 then
      return
    end
    local handle = vim.uv.fs_scandir(dir)
    if not handle then
      return
    end
    while true do
      local name, ftype = vim.uv.fs_scandir_next(handle)
      if not name then
        break
      end
      if ftype == "directory" then
        if not IGNORED_DIRS[name] and not name:match("^%.") then
          local next_rel = rel_dir == "" and name or (rel_dir .. "/" .. name)
          walk(dir .. "/" .. name, next_rel, depth + 1)
        end
      elseif (ftype == "file" or ftype == "link") and name:match("%.java$") then
        local pkg = read_package_name(dir .. "/" .. name)
        if pkg and pkg ~= "" then
          local pkg_path = pkg:gsub("%.", "/")
          if rel_dir == pkg_path then
            source_set["."] = true
          elseif rel_dir:sub(-(#pkg_path + 1)) == "/" .. pkg_path then
            local src_root = rel_dir:sub(1, #rel_dir - #pkg_path - 1)
            source_set[normalize_rel(src_root)] = true
          end
        else
          default_pkg_dirs[normalize_rel(rel_dir)] = true
        end
      end
    end
  end

  walk(root_dir, "", 0)

  for dir, _ in pairs(default_pkg_dirs) do
    local covered = false
    for src, _ in pairs(source_set) do
      if src == dir or src == "." or dir:sub(1, #src + 1) == src .. "/" then
        covered = true
        break
      end
    end
    if not covered then
      source_set[dir] = true
    end
  end
end

local function remove_nested_ancestors(paths)
  local filtered = {}
  for _, candidate in ipairs(paths) do
    local is_ancestor = false
    for _, other in ipairs(paths) do
      if other ~= candidate then
        if candidate == "." or other:sub(1, #candidate + 1) == candidate .. "/" then
          is_ancestor = true
          break
        end
      end
    end
    if not is_ancestor then
      table.insert(filtered, candidate)
    end
  end
  table.sort(filtered)
  return filtered
end

local function detect_unmanaged_project(root_dir)
  local source_set = {}
  local lib_set = {
    ["lib/**/*.jar"] = true,
    ["libs/**/*.jar"] = true,
  }

  parse_iml_files(root_dir, source_set, lib_set)
  scan_java_source_roots(root_dir, source_set)

  local sources = {}
  for p, _ in pairs(source_set) do
    table.insert(sources, p)
  end
  sources = remove_nested_ancestors(sources)

  local libs = {}
  for l, _ in pairs(lib_set) do
    table.insert(libs, l)
  end
  table.sort(libs)

  return sources, libs
end

local bufnr = vim.api.nvim_get_current_buf()
local root_dir = find_root_dir(bufnr)
local project_name = vim.fn.fnamemodify(root_dir, ":t")
local workspace_hash = vim.fn.sha256(root_dir):sub(1, 8)
local workspace_dir = vim.fn.stdpath("cache") .. "/jdtls/workspace/" .. project_name .. "_" .. workspace_hash

local cmd = {
  jdtls_bin,
  "-data",
  workspace_dir,
}

local lombok_jar = mason_path .. "/packages/jdtls/lombok.jar"
if vim.uv.fs_stat(lombok_jar) then
  table.insert(cmd, "--jvm-arg=-javaagent:" .. lombok_jar)
end

local env_args = os.getenv("JDTLS_JVM_ARGS")
if env_args and env_args ~= "" then
  for arg in env_args:gmatch("%S+") do
    table.insert(cmd, "--jvm-arg=" .. arg)
  end
end

local project_settings = {
  referencedLibraries = {
    "lib/**/*.jar",
    "libs/**/*.jar",
  },
}

if not has_managed_build(root_dir) then
  local source_paths, libs = detect_unmanaged_project(root_dir)
  if #source_paths > 0 then
    project_settings.sourcePaths = source_paths
  end
  if #libs > 0 then
    project_settings.referencedLibraries = libs
  end
end

local extendedClientCapabilities = jdtls.extendedClientCapabilities
extendedClientCapabilities.resolveAdditionalTextEditsSupport = true

local capabilities = vim.lsp.protocol.make_client_capabilities()
local ok_blink, blink = pcall(require, "blink.cmp")
if ok_blink then
  capabilities = blink.get_lsp_capabilities(capabilities)
end

local config = {
  name = "jdtls",
  cmd = cmd,
  root_dir = root_dir,
  capabilities = capabilities,
  init_options = {
    bundles = {},
    extendedClientCapabilities = extendedClientCapabilities,
  },
  settings = {
    java = {
      eclipse = { downloadSources = true },
      maven = { downloadSources = true },
      import = {
        gradle = { enabled = true },
        maven = { enabled = true },
      },
      configuration = {
        updateBuildConfiguration = "interactive",
      },
      implementationsCodeLens = { enabled = true },
      referencesCodeLens = { enabled = true },
      references = { includeDecompiledSources = true },
      inlayHints = {
        parameterNames = { enabled = "all" },
      },
      signatureHelp = { enabled = true },
      contentProvider = { preferred = "fernflower" },
      completion = {
        favoriteStaticMembers = {
          "org.junit.Assert.*",
          "org.junit.Assume.*",
          "org.junit.jupiter.api.Assertions.*",
          "org.junit.jupiter.api.Assumptions.*",
          "org.junit.jupiter.api.DynamicContainer.*",
          "org.junit.jupiter.api.DynamicTest.*",
          "org.mockito.Mockito.*",
          "org.mockito.ArgumentMatchers.*",
        },
        importOrder = {
          "java",
          "javax",
          "com",
          "org",
        },
      },
      sources = {
        organizeImports = {
          starThreshold = 9999,
          staticStarThreshold = 9999,
        },
      },
      project = project_settings,
    },
  },
  on_attach = function(_, attach_bufnr)
    local map = function(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buffer = attach_bufnr, desc = desc })
    end
    map("n", "<leader>co", jdtls.organize_imports, "Java: Organize imports")
    map("n", "<leader>cv", jdtls.extract_variable, "Java: Extract variable")
    map("v", "<leader>cv", function()
      jdtls.extract_variable(true)
    end, "Java: Extract variable")
    map("n", "<leader>cc", jdtls.extract_constant, "Java: Extract constant")
    map("v", "<leader>cc", function()
      jdtls.extract_constant(true)
    end, "Java: Extract constant")
    map("v", "<leader>cm", function()
      jdtls.extract_method(true)
    end, "Java: Extract method")
    map("n", "<leader>cu", jdtls.update_project_config, "Java: Update project config")
  end,
}

jdtls.start_or_attach(config)
