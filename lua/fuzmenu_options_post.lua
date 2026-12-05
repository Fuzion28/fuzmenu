-- FUZMENU OPTIONS: a sub-tab in Settings > Debug (next to Kronos' and Phantom's). Each option sets
-- a fuz_o_* dvar the FuzMenu scripts read. Kronos and Phantom add their options by wrapping the game's OPTIONS functions;
-- FuzMenu wraps them last (after Phantom when it runs), so their sections stay.
do
  local function log(s) pcall(KRONOS.log, "fuzmenu options: " .. tostring(s)) end
  local K = rawget(_G, "KRONOS")
  local H = K and K.H
  local TM = LUI and LUI.TabManager
  if type(H) ~= "function" or type(TM) ~= "table" then log("missing game tables"); return end

  local FO = {
    { id = "f0a2e000000000a3", kind = "toggle", grp = 1, dv = "fuz_o_roul", name = "Weapon Roulette",
      desc = "A random gun every new round." },
    { id = "f0a2e000000000a4", kind = "toggle", grp = 1, dv = "fuz_o_heal", name = "Round-End Heal",
      desc = "Full health at every new round; downed players get a self revive." },
    { id = "f0a2e000000000a5", kind = "list", grp = 1, dv = "fuz_o_rest", name = "Rest Break",
      desc = "Seconds with no zombie spawns at the start of every round.", values = { "0", "10", "30", "60" },
      labels = { "Off", "10 s", "30 s", "60 s" } },
    { id = "f0a2e000000000a8", kind = "toggle", grp = 1, dv = "fuz_o_hs", name = "Headshots Only",
      desc = "Only headshots hurt zombies." },
    { id = "f0a2e000000000a9", kind = "toggle", grp = 1, dv = "fuz_o_melee", name = "Melee Only",
      desc = "Only melee hurts zombies." },
    { id = "f0a2e000000000a6", kind = "list", grp = 2, dv = "fuz_o_sprint", name = "Super Sprinters",
      desc = "Every zombie sprints from this round on.", values = { "0", "20", "30", "40", "50" },
      labels = { "Off", "Round 20", "Round 30", "Round 40", "Round 50" } },
    { id = "f0a2e000000000a7", kind = "list", grp = 2, dv = "fuz_o_tough", name = "Zombie Toughness",
      desc = "How much more damage zombies can take.", values = { "1", "2", "5", "10" },
      labels = { "Normal", "2x", "5x", "10x" } },
    { id = "f0a2e000000000c6", kind = "list", grp = 2, dv = "fuz_o_cap", name = "Max Zombies Per Round",
      desc = "How many zombies a round has.", values = { "0", "6", "12", "24", "50" },
      labels = { "Normal", "6", "12", "24", "50" } },
    { id = "f0a2e000000000c7", kind = "list", grp = 2, dv = "fuz_o_zspeed", name = "Zombie Speed",
      desc = "How every zombie moves.", values = { "off", "walk", "run", "sprint" },
      labels = { "Normal", "Walk", "Run", "Sprint" } },
  }
  local GROUPS = { "MATCH RULES", "ZOMBIES" }
  local OK = { id = "08b72e07b55c3ac0", sb = "7228576e3216368b", type = "a79439ef7bfa9c2d", name = "c4bcadba8e631b86",
    desc = "0cc44970c8397929", labels = "4bc513f856980a8a", value = "7ce4fd9430e80cea", action = "6568640b035a56df",
    def = "1230e315819fab00", list = "de7843f98867b161", autoId = "488ca93aa60dc466" }

  local CL = rawget(_G, "CLUA")
  local hashDvar = rawget(_G, "xhashdvar") or rawget(_G, "PushXHashDvar") or (type(CL) == "table" and CL.PushXHashDvar)
  local function dkey(name)
    if type(hashDvar) == "function" then
      local ok, h = pcall(hashDvar, name)
      if ok and h ~= nil then return h end
    end
    return name
  end
  local function getDvar(name)
    local D = rawget(_G, "Dvar")
    local ok, v = pcall(function() return D.GetDvarString(dkey(name)) end)
    return ok and v ~= nil and tostring(v) or ""
  end
  local function setDvar(name, val)
    local D = rawget(_G, "Dvar")
    pcall(function() D.SetDvarString(dkey(name), val) end)
  end

  local function ax(t)
    local X = rawget(_G, "XHash")
    if type(X) == "table" and X.SetAutoXHashMetatable then return X.SetAutoXHashMetatable(t, 0) or t end
    return t
  end
  local byId = {}
  for _, o in ipairs(FO) do byId[H(o.id, 3)] = o end

  local function optionData(o)
    local t, id = {}, H(o.id, 3)
    t[H(OK.id)] = id; t[H(OK.sb)] = id; t[H(OK.name)] = o.name; t[H(OK.desc)] = o.desc; t[H(OK.def)] = 1
    if o.kind == "toggle" then
      t[H(OK.type)] = "ToggleButton"; t[H(OK.labels)] = { "Off", "On" }
      t[H(OK.value)] = function(c) return getDvar(o.dv) == "1" and 2 or 1 end
      t[H(OK.action)] = function(c, v) setDvar(o.dv, v == 2 and "1" or "0") end
    else
      t[H(OK.type)] = "Dropdown"; t[H(OK.labels)] = o.labels or o.values
      t[H(OK.value)] = function(c)
        local cur = getDvar(o.dv)
        for i, v in ipairs(o.values) do if v == cur then return i end end
        return 1
      end
      t[H(OK.action)] = function(c, v) setDvar(o.dv, o.values[v] or o.values[1]) end
    end
    return ax(t)
  end

  -- wrap on top of whatever is there (Kronos' function or Phantom's callable table), as a callable
  -- table: Kronos and Phantom only re-wrap a plain function, so ours stays on top and theirs stay below
  local hooks = {}
  local function wrap(O, hex, make)
    local k = H(hex); local cur = O[k]
    if cur == nil or cur == hooks[hex] then return end
    local fn = make(cur)
    hooks[hex] = setmetatable({}, { __call = function(_, ...) return fn(...) end })
    O[k] = hooks[hex]
  end
  local function hookOptions()
    local O = rawget(_G, "OPTIONS")
    if type(O) ~= "table" or type(O.TabIds) ~= "table" or O.TabIds.DEBUG == nil then return end
    for _, hex in ipairs({ "e7686f7a9907efd8", "9f6c4b08602983fb" }) do
      wrap(O, hex, function(orig) return function(sb, ...)
        local o = sb ~= nil and byId[sb]
        if o then return optionData(o) end
        return orig(sb, ...)
      end end)
    end
    wrap(O, "7bf7f57679e8d050", function(orig) return function(tab, c, idx, ...)
      if not (type(tab) == "table" and tab[H(OK.id)] == O.TabIds.DEBUG) then return orig(tab, c, idx, ...) end
      local ok, secs = pcall(function()
        local list = orig(tab, c)
        if type(list) ~= "table" then return list end
        for _, sec in ipairs(list) do
          if sec[H(OK.autoId)] == "fuzmenu" then return list end
        end
        local groups = {}
        for gi, gname in ipairs(GROUPS) do
          local items = {}
          for _, o in ipairs(FO) do
            if o.grp == gi then items[#items + 1] = ax({ [H(OK.sb)] = H(o.id, 3) }) end
          end
          groups[#groups + 1] = ax({ [H(OK.name)] = gname, [H(OK.list)] = items })
        end
        list[#list + 1] = ax({ [H(OK.name)] = "FUZMENU OPTIONS", [H(OK.autoId)] = "fuzmenu", [H(OK.list)] = groups })
        return list
      end)
      if not ok or type(secs) ~= "table" then log("section error " .. tostring(secs)); return orig(tab, c, idx, ...) end
      if idx then return secs[idx] and secs[idx][H(OK.list)] end
      return secs
    end end)
  end

  -- same as Phantom: a hidden element's Wait() re-armed forever, re-checking the wraps every 250 ms
  local wrapped = false
  local function tick()
    local O = rawget(_G, "OPTIONS")
    if type(O) ~= "table" then return end
    -- Phantom wraps only a plain function: with Phantom running, let it wrap first, then go on top
    if getDvar("phantom_menu_lua") == "1" and type(O[H("7bf7f57679e8d050")]) == "function" then return end
    hookOptions()
    if not wrapped and hooks["7bf7f57679e8d050"] then wrapped = true; log("debug options wrapped") end
  end
  local timer
  local function startTimer()
    if timer then return end
    local root = LUI.primaryRoot
    if root == nil then return end
    local host = LUI.UIElement.new()
    pcall(function() host:SetHandleMouse(false) end)
    root:addElement(host)
    timer = host
    local function again()
      local anim = host:Wait(250)
      if not anim then timer = nil; return end
      anim.onComplete = function()
        local ok, err = pcall(tick)
        if not ok then log("tick error " .. tostring(err)) end
        pcall(again)
      end
    end
    again()
  end
  pcall(startTimer)

  local setTabs = TM.SetTabs
  TM.SetTabs = function(self, list, ...)
    pcall(startTimer) -- primaryRoot may not exist yet when this file loads
    return setTabs(self, list, ...)
  end
  log("ready")
end
