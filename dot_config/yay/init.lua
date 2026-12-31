local MIN_AGE_DAYS = 3

local state_dir = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/yay"
local state_file = state_dir .. "/aur-maintainers"

local allowed = {}
for name in (os.getenv("AUR_ALLOW") or ""):gmatch("[^%s,]+") do
  allowed[name] = true
end

local function load_maintainers()
  local known = {}
  local file = io.open(state_file, "r")
  if not file then return known end
  for line in file:lines() do
    local name, maintainer = line:match("^([^=]+)=(.*)$")
    if name then known[name] = maintainer end
  end
  file:close()
  return known
end

local function save_maintainers(known)
  os.execute("mkdir -p '" .. state_dir .. "'")
  local names = {}
  for name in pairs(known) do table.insert(names, name) end
  table.sort(names)
  local file = assert(io.open(state_file .. ".tmp", "w"))
  for _, name in ipairs(names) do
    file:write(name .. "=" .. known[name] .. "\n")
  end
  file:close()
  assert(os.rename(state_file .. ".tmp", state_file))
end

local function fetch_maintainers(names)
  local found, args = {}, {}
  for _, name in ipairs(names) do
    if name:match("^[%w@._+-]+$") then
      table.insert(args, "--data-urlencode 'arg[]=" .. name .. "'")
    end
  end
  if #args == 0 then return found end
  local pipe = assert(io.popen(
    "curl -fsS --max-time 20 --get " .. table.concat(args, " ")
      .. " https://aur.archlinux.org/rpc/v5/info"
      .. [[ | jq -r '.results[] | "\(.Name)=\(.Maintainer // "")"']]
  ))
  for line in pipe:lines() do
    local name, maintainer = line:match("^([^=]+)=(.*)$")
    if name then found[name] = maintainer end
  end
  pipe:close()
  return found
end

local function installed_foreign_packages()
  local names = {}
  local pipe = assert(io.popen("pacman -Qmq"))
  for name in pipe:lines() do table.insert(names, name) end
  pipe:close()
  return names
end

local function age_problem(last_modified)
  local days = (os.time() - last_modified) / 86400
  if days < MIN_AGE_DAYS then
    return string.format("changed %.1f days ago, minimum is %d", days, MIN_AGE_DAYS)
  end
end

local function maintainer_problem(known, current)
  if known and known ~= current then
    local function label(name) return name == "" and "nobody" or name end
    return "maintainer changed from " .. label(known) .. " to " .. label(current)
  end
end

local function how_to_allow(name)
  return "Review: yay -Gp " .. name .. "  Allow: AUR_ALLOW=" .. name .. " yay -S " .. name
end

yay.create_autocmd("UpgradeSelect", {
  desc = "hold AUR upgrades that are too new or changed maintainer",
  callback = function(event)
    local known = load_maintainers()
    local exclude, unknown = {}, {}

    for _, pkg in ipairs(event.data.upgrades) do
      if pkg.repository == "aur" and not allowed[pkg.name] then
        local problem = maintainer_problem(known[pkg.name], pkg.maintainer)
          or age_problem(pkg.last_modified)
        if problem then
          yay.log.warn("holding " .. pkg.name .. ": " .. problem .. ". " .. how_to_allow(pkg.name))
          table.insert(exclude, pkg.name)
        end
      end
    end

    for _, name in ipairs(installed_foreign_packages()) do
      if known[name] == nil then table.insert(unknown, name) end
    end
    if #unknown > 0 then
      for name, maintainer in pairs(fetch_maintainers(unknown)) do
        known[name] = maintainer
      end
      save_maintainers(known)
    end

    return { exclude = exclude, skip_menu = false }
  end,
})

yay.create_autocmd("AURPreInstall", {
  desc = "stop AUR installs that are too new or changed maintainer",
  callback = function(event)
    local names = {}
    for _, pkg in ipairs(event.data.packages) do
      if not allowed[pkg.name] then table.insert(names, pkg.name) end
    end
    if #names == 0 then return end

    local known = load_maintainers()
    local current = fetch_maintainers(names)
    for _, name in ipairs(names) do
      local problem
      if current[name] == nil then
        problem = "could not look up its maintainer on the AUR"
      else
        problem = maintainer_problem(known[name], current[name])
          or age_problem(event.data.last_modified)
      end
      if problem then
        yay.abort(name .. ": " .. problem .. ". " .. how_to_allow(name))
      end
    end
  end,
})

yay.create_autocmd("PostInstall", {
  desc = "remember the maintainer of each installed AUR package",
  callback = function(event)
    local names = {}
    for _, pkg in ipairs(event.data.packages) do
      if pkg.source == "aur" then table.insert(names, pkg.name) end
    end
    if #names == 0 then return end

    local known = load_maintainers()
    for name, maintainer in pairs(fetch_maintainers(names)) do
      known[name] = maintainer
    end
    save_maintainers(known)
  end,
})
