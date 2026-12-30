-- Unassigned Plus
-- Adds an "Unassigned Plus" tab to the Property Owned map-menu panel,
-- placed immediately after the vanilla "Unassigned Ships" tab.
-- Every tab has its own filter (type, size, order) and grouping; the player adds,
-- names and removes further tabs in the tab itself.
--
-- The tab uses the same ship rows as the vanilla unassigned-ships view: it calls
-- menu.createPropertySection for each group, so hull bars, action buttons, and
-- sub-expansion all work exactly as they do in the vanilla tab.
--
-- Compatible with X4 8.00 and 9.00.

local ffi = require("ffi")
local C   = ffi.C

ffi.cdef[[
  typedef uint64_t UniverseID;

  typedef struct {
    int major;
    int minor;
  } GameVersion;

  typedef struct {
    const char* id;
    const char* name;
    const char* icon;
    const char* description;
    const char* category;
    const char* categoryname;
    bool        infinite;
    uint32_t    requiredSkill;
  } OrderDefinition;

  typedef struct {
    size_t      queueidx;
    const char* state;
    const char* statename;
    const char* orderdef;
    size_t      actualparams;
    bool        enabled;
    bool        isinfinite;
    bool        issyncpointreached;
    bool        istemporder;
  } Order;

  bool        FilterComponentByText(UniverseID componentid, uint32_t numtexts, const char** textarray, bool includecontainedobjects);
  bool        GetDefaultOrder(Order* result, UniverseID controllableid);
  GameVersion GetGameVersion(void);
  uint32_t    GetNumOrders(UniverseID controllableid);
  bool        GetOrderDefinition(OrderDefinition* result, const char* orderdefid);
  size_t      GetOrderQueueFirstLoopIdx(UniverseID controllableid, bool* isvalid);
  uint32_t    GetOrders(Order* result, uint32_t resultlen, UniverseID controllableid);
  UniverseID  GetPlayerID(void);
]]

-- *** constants ***

local PAGE_ID  = 1972092421
local MODE     = "UnassignedPlus"
local TAB_ICON = "mapst_ol_unassigned"
local MAX_TABS = 9
local KEY_SEPARATOR = "\n"  -- in no ship or sector name
local MAX_LEVELS = 3
local ALL = "all"
local NO_PREFIX = "\1none"
local BAD_PREFIX_RULE = "\1bad"

-- Canonical sort order for each dimension.
local PURPOSE_ORDER = { "fight", "auxiliary", "trade", "mine", "salvage", "build", "neutral" }
local SIZE_ORDER    = { "xs", "s", "m", "l", "xl" }

local PURPOSE_ICONS = {
  fight = "mapst_fs_fight", auxiliary = "ship_xl_auxiliary_01", trade = "mapst_fs_trade", mine = "mapst_fs_mining",
  salvage = "order_salvageroutine", build = "mapst_fs_build", neutral = "mapst_fs_other",
}
local SIZE_ICONS = {
  xs = "ship_xs_neutral_01", s = "mapst_ol_ship_s", m = "mapst_ol_ship_m", l = "mapst_ol_ship_l", xl = "mapst_ol_ship_xl",
}
-- Order sort: alphabetical by order definition id (built dynamically at runtime).
-- We sort order groups alphabetically by name since we can't predict all order IDs.

-- *** module table ***

local usp = {
  menuMap       = nil,
  menuMapConfig = {},
  isV9          = C.GetGameVersion().major >= 9,
  -- Set in Init once the player entity is available.
  playerId      = nil,

  -- Our tabs in display order; [1] is the original one. Filled by loadDisplayConfig / addTab.
  tabs          = {},
  -- The tab being rendered; set from menu.propertyMode.
  tab           = nil,

  -- When true, the current display config (groupingMode, hierarchical, collapsible)
  -- is persisted to the player blackboard so it survives map close / reload.
  saveConfig    = true,

  -- Map entries of the player's ships, keyed by tostring(id); collected and used within one draw.
  entries       = {},

  -- Settings of the options page, read by readOptions.
  options       = {},

  -- Vanilla "unassignedships" tab entry saved while it is hidden.
  -- nil means the tab is currently visible in propertyCategories.
  hiddenVanillaTab = nil,
}

-- *** config persistence ***

local function splitMode(mode)
  local dims = {}
  if mode ~= "none" then
    for dim in string.gmatch(mode, "[^_]+") do table.insert(dims, dim) end
  end
  return dims
end

--- 8.00.02 allowed four levels.
local function limitLevels(mode)
  local dims = splitMode(mode)
  return (#dims > 0) and table.concat(dims, "_", 1, math.min(#dims, MAX_LEVELS)) or "none"
end

--- groupExpandState: [key] = false means collapsed; only used when collapsible.
--- collapseAllOnNextRender: set when the mode changes while all groups were collapsed.
local function newTab(id, source)
  source = source or {}
  return {
    id                      = id,
    mode                    = (id == 1) and MODE or (MODE .. "_" .. id),
    name                    = source.name or "",
    icon                    = source.icon or "",
    filterType              = source.filterType or ALL,
    filterSize              = source.filterSize or ALL,
    filterOrder             = source.filterOrder or ALL,
    folded                  = source.folded == true or source.folded == 1,
    groupingMode            = limitLevels(source.groupingMode or "none"),
    hierarchical            = source.hierarchical == true or source.hierarchical == 1,
    collapsible             = source.collapsible == true or source.collapsible == 1,
    groupExpandState        = {},
    collapseAllOnNextRender = false,
  }
end

--- Our tab shown by the map right now, or nil.
local function activeTab()
  for _, tab in ipairs(usp.tabs) do
    if tab.mode == usp.menuMap.propertyMode then return tab end
  end
end

--- Booleans are stored as 1/0: MD -> Lua converts them to integers.
local function packTab(tab)
  return {
    id           = tab.id,
    name         = tab.name,
    icon         = tab.icon,
    filterType   = tab.filterType,
    filterSize   = tab.filterSize,
    filterOrder  = tab.filterOrder,
    folded       = tab.folded and 1 or 0,
    groupingMode = tab.groupingMode,
    hierarchical = tab.hierarchical and 1 or 0,
    collapsible  = tab.collapsible  and 1 or 0,
  }
end

--- The first tab keeps the keys of 8.00.02, the others are in extraTabs.
local function saveDisplayConfig()
  if not usp.saveConfig then return end
  local savedCfg = GetNPCBlackboard(usp.playerId, "$unassignedPlusConfig") or {}
  for key, value in pairs(packTab(usp.tabs[1])) do
    if key ~= "id" then savedCfg[key] = value end
  end
  savedCfg["saveConfig"]   = 1
  local extraTabs = {}
  for i = 2, #usp.tabs do extraTabs[i - 1] = packTab(usp.tabs[i]) end
  savedCfg["extraTabs"] = extraTabs
  SetNPCBlackboard(usp.playerId, "$unassignedPlusConfig", savedCfg)
end

local function loadDisplayConfig()
  local savedCfg = GetNPCBlackboard(usp.playerId, "$unassignedPlusConfig") or {}
  -- saveConfig: nil = never written = default on.
  if savedCfg["saveConfig"] == 0 then savedCfg = {} end
  usp.tabs = { newTab(1, savedCfg) }
  for _, saved in ipairs(savedCfg["extraTabs"] or {}) do
    if #usp.tabs < MAX_TABS then table.insert(usp.tabs, newTab(saved.id, saved)) end
  end
  usp.tab = usp.tabs[1]
end

-- *** debug helpers ***

local debugLevel = "none"   -- "none" | "debug" | "trace"

local function logError(msg)
  UIError("UnassignedPlus: " .. msg)
end

local function debug(msg)
  if debugLevel ~= "none" then UIDebug("UnassignedPlus: " .. msg) end
end

local function trace(msg)
  if debugLevel == "trace" then UITrace("UnassignedPlus: " .. msg) end
end

-- *** helpers ***

--- Map a numeric classid to a size key using Helper.isComponentClass —
--- the vanilla pattern from menu_map.lua lines 9861-9875.
local function getShipSize(classid)
  if not classid then return "s" end
  if Helper.isComponentClass(classid, "ship_xl") then return "xl"
  elseif Helper.isComponentClass(classid, "ship_l") then return "l"
  elseif Helper.isComponentClass(classid, "ship_m") then return "m"
  elseif Helper.isComponentClass(classid, "ship_xs") then return "xs"
  else return "s" end  -- ship_s (and any unknown)
end

--- Return the 1-based index of val in arr, or 99 when not found.
local function indexOf(arr, val)
  for i, v in ipairs(arr) do
    if v == val then return i end
  end
  return 99
end

-- Lazily-initialised display labels so ReadText runs after the locale is loaded.
local cachedPurposeLabels = nil
local cachedSizeLabels    = nil
-- Order labels are looked up dynamically via GetOrderDefinition; no static table needed.

local function purposeLabels()
  if not cachedPurposeLabels then
    -- Vanilla purpose names from page 20213 "Object Purposes".
    cachedPurposeLabels = {
      fight     = ReadText(20213, 300),
      auxiliary = ReadText(20213, 1500),
      trade     = ReadText(20213, 200),
      mine      = ReadText(20213, 500),
      salvage   = ReadText(20213, 1800),
      build     = ReadText(20213, 400),
      neutral   = ReadText(PAGE_ID, 125),   -- "Other" (no vanilla equivalent)
    }
  end
  return cachedPurposeLabels
end

local function sizeLabels()
  if not cachedSizeLabels then
    cachedSizeLabels = {
      xs = ReadText(PAGE_ID, 130),
      s  = ReadText(PAGE_ID, 131),
      m  = ReadText(PAGE_ID, 132),
      l  = ReadText(PAGE_ID, 133),
      xl = ReadText(PAGE_ID, 134),
    }
  end
  return cachedSizeLabels
end

-- *** orders ***

--- Order id of a ship: its default order, or "repeat[:order]" for a ship with repeat orders.
local function getOrderId(object64)
  local hasLoop = ffi.new("bool[1]", 0)
  local firstLoopIdx = C.GetOrderQueueFirstLoopIdx(object64, hasLoop)
  if hasLoop[0] then
    local count = C.GetNumOrders(object64)
    local buffer = ffi.new("Order[?]", count)
    count = C.GetOrders(buffer, count, object64)
    local orderDefId = nil
    for i = 0, count - 1 do
      -- Orders before the loop are done once; an immediate order inside it is a temporary one.
      if not buffer[i].istemporder and buffer[i].queueidx >= firstLoopIdx then
        local id = ffi.string(buffer[i].orderdef)
        if orderDefId and orderDefId ~= id then return "repeat" end
        orderDefId = id
      end
    end
    return orderDefId and ("repeat:" .. orderDefId) or "repeat"
  end
  local buffer = ffi.new("Order")
  if C.GetDefaultOrder(buffer, object64) then
    local id = ffi.string(buffer.orderdef)
    if id ~= "" then return id end
  end
  return "wait"
end

local function orderLabel(orderId)
  if orderId == "wait" then return ReadText(PAGE_ID, 140) end  -- "Standby"
  local repeatName = ReadText(1001, 11267)  -- "Repeat Orders"
  if orderId == "repeat" then return repeatName end
  local repeated = string.match(orderId, "^repeat:(.+)$")
  local id, name = repeated or orderId, nil
  local definition = ffi.new("OrderDefinition")
  if C.GetOrderDefinition(definition, id) then name = ffi.string(definition.name) end
  if not name or name == "" then name = id end
  return repeated and (repeatName .. ReadText(1001, 120) .. " " .. name) or name
end

-- *** name prefix ***

--- Builds usp.prefixOf(name): the prefix, NO_PREFIX or BAD_PREFIX_RULE.
local function setPrefixRule(options)
  local find
  local known = {}
  if options.prefixMode == "regex" then
    local match, reason = UnassignedPlusRegex(options.prefixRegex)
    if not match then debug("regular expression refused: " .. tostring(reason)) end
    find = function(name)
      if not match then return BAD_PREFIX_RULE end
      local prefix, tooSlow = match(name)
      if tooSlow then
        debug("regular expression takes too long for: " .. name)
        match = nil
        for knownName in pairs(known) do known[knownName] = nil end
        return BAD_PREFIX_RULE
      end
      return prefix
    end
  else
    find = function(name)
      if options.prefixSeparator == "" then return nil end
      local first = string.find(name, options.prefixSeparator, 1, true)
      return first and string.sub(name, 1, first - 1)
    end
  end
  usp.prefixOf = function(name)
    local prefix = known[name]
    if prefix == nil then
      prefix = string.match(find(name) or "", "^%s*(.-)%s*$")
      if prefix == "" then prefix = NO_PREFIX end
      known[name] = prefix
    end
    return prefix
  end
end

local function prefixLabel(prefix)
  if prefix == NO_PREFIX then return ReadText(PAGE_ID, 141) end
  if prefix == BAD_PREFIX_RULE then return ReadText(PAGE_ID, 142) end
  return prefix
end

local function readOptions()
  local saved = GetNPCBlackboard(usp.playerId, "$unassignedPlusConfig") or {}
  debugLevel = saved["debugLevel"] or "none"
  usp.options = {
    showConstruction = saved["showConstruction"] == 1 or saved["showConstruction"] == true,
    prefixMode       = saved["prefixMode"] or "separator",
    prefixSeparator  = saved["prefixSeparator"] or " - ",
    prefixRegex      = saved["prefixRegex"] or "",
  }
  setPrefixRule(usp.options)
end

-- *** tab name and icon ***

--- Without a name of its own a tab is named after its filter.
local function automaticName(tab)
  local parts = {}
  if tab.filterType  ~= ALL then table.insert(parts, purposeLabels()[tab.filterType] or tab.filterType) end
  if tab.filterSize  ~= ALL then table.insert(parts, sizeLabels()[tab.filterSize] or tab.filterSize) end
  if tab.filterOrder ~= ALL then table.insert(parts, orderLabel(tab.filterOrder)) end
  if #parts > 0 then return ReadText(PAGE_ID, 1) .. ReadText(1001, 120) .. " " .. table.concat(parts, ", ") end
  return ReadText(PAGE_ID, 1) .. ((tab.id > 1) and (" " .. tab.id) or "")
end

local function tabName(tab)
  return (tab.name ~= "") and tab.name or automaticName(tab)
end

local function tabIcon(tab)
  if tab.icon ~= "" then return tab.icon end
  return PURPOSE_ICONS[tab.filterType] or SIZE_ICONS[tab.filterSize] or TAB_ICON
end

local function getIconOptions(tab)
  local options = {}
  local function add(id, icon, label)
    table.insert(options, { id = id, text = "\27[" .. icon .. "] " .. label, icon = "", displayremoveoption = false })
  end
  add("automatic", PURPOSE_ICONS[tab.filterType] or SIZE_ICONS[tab.filterSize] or TAB_ICON, ReadText(1001, 11650))  -- "Automatic"
  add(TAB_ICON, TAB_ICON, ReadText(PAGE_ID, 1))
  for _, purpose in ipairs(PURPOSE_ORDER) do add(PURPOSE_ICONS[purpose], PURPOSE_ICONS[purpose], purposeLabels()[purpose]) end
  for _, size in ipairs(SIZE_ORDER) do add(SIZE_ICONS[size], SIZE_ICONS[size], sizeLabels()[size]) end
  return options
end

-- *** filter ***

local function getShipData(ship)
  local entry = usp.entries[tostring(ship)]
  if not entry then return nil end
  if not entry.data then
    -- Order and prefix cost the most: read only when the tab asks for them.
    entry.data = setmetatable({
      purpose    = PURPOSE_ICONS[entry.purpose] and entry.purpose or "neutral",
      size       = getShipSize(entry.classid),
      sectorName = (entry.sector and entry.sector ~= "") and entry.sector or "?",
    }, { __index = function(data, key)
      local value
      if key == "orderId" then value = getOrderId(ConvertIDTo64Bit(entry.id)) end
      if key == "prefix" then value = usp.prefixOf(entry.name or "") end
      data[key] = value
      return value
    end })
  end
  return entry.data
end

local function passesFilter(tab, data)
  return (tab.filterType == ALL or tab.filterType == data.purpose)
    and (tab.filterSize == ALL or tab.filterSize == data.size)
    and (tab.filterOrder == ALL or tab.filterOrder == data.orderId)
end

--- The map leaves out these rows itself; done here too, so that no empty group is shown.
local function isShownByMap(ship)
  local menu = usp.menuMap
  local ship64 = ConvertStringTo64Bit(tostring(ship))
  if #menu.searchtext > 0 and not Helper.textArrayHelper(menu.searchtext, function(count, texts) return C.FilterComponentByText(ship64, count, texts, true) end, "text") then
    return false
  end
  if menu.mode == "orderparam_object" then return menu.checkForOrderParamObject(ship64) end
  if menu.mode == "diplomaticactionparam_object" then return menu.checkForDiplomaticActionParamObject(ship64) end
  if menu.mode == "selectComponent" then return menu.checkForSelectComponent(ship64) end
  return true
end

local function filterShips(tab, ships)
  local passed = {}
  for _, ship in ipairs(ships) do
    local data = getShipData(ship)
    if data and passesFilter(tab, data) and isShownByMap(ship) then table.insert(passed, ship) end
  end
  return passed
end

--- A ship in construction has no order yet: it passes only without an order filter.
local function filterConstructions(tab, constructions)
  local passed = {}
  for _, construction in ipairs(constructions) do
    if construction.empty then
      if #passed > 0 and not passed[#passed].empty then table.insert(passed, construction) end
    else
      local macro = construction.macro
      if (not macro or macro == "") and construction.component ~= 0 then
        local component = ConvertStringToLuaID(tostring(construction.component))
        macro = IsValidComponent(component) and GetComponentData(component, "macro") or nil
      end
      -- Unknown type and size pass only without these filters.
      local purpose, size
      if macro and macro ~= "" then
        purpose = GetMacroData(macro, "primarypurpose")
        purpose = PURPOSE_ICONS[purpose] and purpose or "neutral"
        for _, candidate in ipairs(SIZE_ORDER) do
          if IsMacroClass(macro, "ship_" .. candidate) then size = candidate end
        end
      end
      if passesFilter(tab, { purpose = purpose, size = size }) then table.insert(passed, construction) end
    end
  end
  if #passed > 0 and passed[#passed].empty then table.remove(passed) end
  return passed
end

local function getFilterOptions(title, values, labels)
  local prefix = title .. ReadText(1001, 120) .. " "
  local options = { { id = ALL, text = prefix .. ReadText(1001, 2963), icon = "", displayremoveoption = false } }
  for _, value in ipairs(values) do
    table.insert(options, { id = value, text = prefix .. (labels[value] or value), icon = "", displayremoveoption = false })
  end
  return options
end

--- Orders of the unassigned ships right now, plus the chosen one.
local function getOrderFilterOptions(tab, ships)
  local labels, values = {}, {}
  local function add(orderId)
    if labels[orderId] then return end
    labels[orderId] = orderLabel(orderId)
    table.insert(values, orderId)
  end
  if tab.filterOrder ~= ALL then add(tab.filterOrder) end
  for _, ship in ipairs(ships) do
    local data = getShipData(ship)
    if data then add(data.orderId) end
  end
  table.sort(values, function(a, b)
    if labels[a] ~= labels[b] then return labels[a] < labels[b] end
    return a < b
  end)
  return getFilterOptions(ReadText(30611, 1304), values, labels)
end

--- Whether a specific node (by its partial key) is expanded (not collapsed by user).
local function isGroupExpanded(partialKey)
  if not usp.tab.collapsible then return true end
  return usp.tab.groupExpandState[partialKey] ~= false
end

--- Whether a group identified by keyParts[1..depth] is fully visible:
--- all levels 1 through depth must be expanded.
local function isChainVisible(keyParts, depth)
  if not usp.tab.collapsible then return true end
  for l = 1, depth do
    local pk = table.concat(keyParts, KEY_SEPARATOR, 1, l)
    if usp.tab.groupExpandState[pk] == false then return false end
  end
  return true
end

--- Options of one grouping level: everything the levels before it have not taken.
local function getGroupingOptions(dims, level)
  local title = ReadText(PAGE_ID, (level == 1) and 100 or 107) .. " "
  local taken = {}
  for i = 1, math.min(level - 1, #dims) do taken[dims[i]] = true end
  local options = { { id = "none", text = title .. ReadText(1042, 10011), icon = "", displayremoveoption = false } }
  for _, dim in ipairs({
    { id = "purpose", label = ReadText(1001,  6400)  },  -- "Type"
    { id = "size",    label = ReadText(1001,  8026)  },  -- "Size"
    { id = "order",   label = ReadText(30611, 1304)  },  -- "Order"
    { id = "sector",  label = ReadText(1001,  11284) },  -- "Sector"
    { id = "prefix",  label = ReadText(PAGE_ID, 108) },  -- "Name prefix"
  }) do
    if not taken[dim.id] then
      table.insert(options, { id = dim.id, text = title .. dim.label, icon = "", displayremoveoption = false })
    end
  end
  return options
end

--- "none" at a level ends the grouping there; a later level with the same choice is dropped.
local function changeGrouping(mode, level, id)
  local dims = {}
  for i, dim in ipairs(splitMode(mode)) do
    if i < level then
      table.insert(dims, dim)
    elseif i > level and id ~= "none" and dim ~= id then
      table.insert(dims, dim)
    end
    if i == level and id ~= "none" then table.insert(dims, id) end
  end
  if #dims < level and id ~= "none" then table.insert(dims, id) end
  return (#dims > 0) and table.concat(dims, "_") or "none"
end

--- Build a sorted list of { key, label, ships = {LuaID,...} }.
--- Returns nil when groupingMode is "none".
local function buildGroups(ships)
  local mode = usp.tab.groupingMode
  if mode == "none" then return nil end

  local purposeMap = purposeLabels()
  local sizeMap    = sizeLabels()

  local dims = splitMode(mode)
  local orderLabels = {}
  local sorterType = usp.menuMap.propertySorterType
  local sectorInverse = (sorterType == "sectorinverse")
  local sectorDimIdx  = nil  -- which sorts[] position holds the sector value

  local groups     = {}
  local groupIndex = {}

  for _, object in ipairs(ships) do
    local data = getShipData(object)
    if not data then goto continue end

    local keys   = {}
    local labels = {}
    local sorts  = {}

    for _, dim in ipairs(dims) do
      if dim == "purpose" then
        local dimKey = data.purpose
        table.insert(keys,   dimKey)
        table.insert(labels, purposeMap[dimKey] or dimKey)
        table.insert(sorts,  indexOf(PURPOSE_ORDER, dimKey))
      elseif dim == "size" then
        local dimKey = data.size
        table.insert(keys,   dimKey)
        table.insert(labels, sizeMap[dimKey] or dimKey)
        local sizeIdx = indexOf(SIZE_ORDER, dimKey)
        if sorterType ~= "classinverse" and sizeIdx ~= 99 then
          sizeIdx = #SIZE_ORDER + 1 - sizeIdx
        end
        table.insert(sorts,  sizeIdx)
      elseif dim == "order" then
        local dimKey = data.orderId
        orderLabels[dimKey] = orderLabels[dimKey] or orderLabel(dimKey)
        table.insert(keys,   dimKey)
        table.insert(labels, orderLabels[dimKey])
        table.insert(sorts,  orderLabels[dimKey])
      elseif dim == "sector" then
        local dimKey = data.sectorName
        table.insert(keys,   dimKey)
        table.insert(labels, dimKey)
        table.insert(sorts,  dimKey)
        sectorDimIdx = #sorts
      elseif dim == "prefix" then
        local dimKey = data.prefix
        table.insert(keys,   dimKey)
        table.insert(labels, prefixLabel(dimKey))
        table.insert(sorts,  (dimKey == NO_PREFIX) and 1 or 0)
        table.insert(sorts,  dimKey)
      end
    end

    local key   = table.concat(keys,   KEY_SEPARATOR)
    local label = table.concat(labels, " / ")

    if not groupIndex[key] then
      groupIndex[key] = #groups + 1
      table.insert(groups, {
        key        = key,
        label      = label,
        keyParts   = keys,    -- individual key values per dimension
        labelParts = labels,  -- individual label values per dimension
        ships      = {},
        sorts      = sorts,
      })
    end
    table.insert(groups[groupIndex[key]].ships, object)

    ::continue::
  end

  -- Sort groups: compare element by element in sorts[]; strings sort alphabetically.
  table.sort(groups, function(a, b)
    for i = 1, math.max(#a.sorts, #b.sorts) do
      local aValue = a.sorts[i] or 0
      local bValue = b.sorts[i] or 0
      if aValue ~= bValue then
        if type(aValue) == "number" and type(bValue) == "number" then
          return aValue < bValue
        elseif sectorInverse and i == sectorDimIdx then
          return tostring(aValue) > tostring(bValue)
        else
          return tostring(aValue) < tostring(bValue)
        end
      end
    end
    return false
  end)

  return groups
end

--- Keys of all headers of the groups, with the upper levels when hierarchical.
local function headerKeys(tab, groups)
  local keys = {}
  for _, group in ipairs(groups or {}) do
    for level = tab.hierarchical and 1 or #group.keyParts, #group.keyParts do
      keys[table.concat(group.keyParts, KEY_SEPARATOR, 1, level)] = true
    end
  end
  return keys
end

-- *** tab registration ***

local function placeFirstTab()
  local cfg        = usp.menuMapConfig
  local categories = cfg and cfg.propertyCategories or nil
  if categories == nil then
    logError("propertyCategories not found in the configuration of the map")
    return
  end

  -- Read saved config to check the hide-original-tab setting.
  local savedCfg   = GetNPCBlackboard(usp.playerId, "$unassignedPlusConfig") or {}
  local shouldHide = savedCfg["hideOriginalTab"] == 1
  -- Sync saveConfig: nil = never set = default true; 0 = explicitly disabled.
  usp.saveConfig = savedCfg["saveConfig"] ~= 0

  -- Scan categories: find our tab (bail if already registered), vanilla tab index,
  -- and the best insertion anchors for our own tab.
  local insertAfter  = nil
  local insertBefore = nil
  local fallbackIdx  = nil
  local vanillaTabIdx = nil
  local alreadyRegistered = false
  local existingIdx = nil
  for i, cat in ipairs(categories) do
    if cat.category == MODE then
      debug("tab already registered")
      alreadyRegistered = true
      existingIdx = i
    end
    if cat.category == "fleets" then
      insertAfter = i
    end
    if cat.category == "unassignedships" then
      vanillaTabIdx = i
      insertAfter   = i
    end
    if cat.category == "inventoryships" then
      insertBefore = i
    end
    if string.sub(cat.category, 1, 10) ~= "custom_tab" then
      fallbackIdx = i
    end
  end

  local newTabConfig = {
    category = MODE,
    name     = tabName(usp.tabs[1]),
    icon     = tabIcon(usp.tabs[1]),
  }
  -- Record whether the vanilla tab was already absent (hidden by another mod).
  -- The options checkbox reads this flag to decide whether to render itself as inactive.
  savedCfg["vanillaTabAlreadyHidden"] = (vanillaTabIdx == nil and usp.hiddenVanillaTab == nil) and 1 or 0
  SetNPCBlackboard(usp.playerId, "$unassignedPlusConfig", savedCfg)

  if shouldHide and vanillaTabIdx ~= nil then
    usp.hiddenVanillaTab = categories[vanillaTabIdx]
    if alreadyRegistered then
      table.remove(categories, vanillaTabIdx)
    else
      categories[vanillaTabIdx] = newTabConfig
    end
  elseif alreadyRegistered and existingIdx then
    if not shouldHide and vanillaTabIdx == nil and usp.hiddenVanillaTab ~= nil then
      table.insert(categories, existingIdx, usp.hiddenVanillaTab)
      usp.hiddenVanillaTab = nil
    end
  else
    local idx = insertAfter or fallbackIdx
    if insertBefore and (not idx or insertBefore <= idx) then
      idx = insertBefore - 1
    end
    if idx then
      table.insert(categories, idx + 1, newTabConfig)
      if not shouldHide and vanillaTabIdx == nil and usp.hiddenVanillaTab ~= nil then
        -- The vanilla tab was previously hidden by our mod, restore it now.
        table.insert(categories, idx + 1, usp.hiddenVanillaTab)
        usp.hiddenVanillaTab = nil
      end
    end
  end
end

--- Put the entries of the extra tabs right after the first one.
local function placeExtraTabs()
  local categories = usp.menuMapConfig.propertyCategories
  if categories == nil then return end
  for i = #categories, 1, -1 do
    if string.find(categories[i].category, "^" .. MODE .. "_%d+$") then table.remove(categories, i) end
  end
  for i, cat in ipairs(categories) do
    if cat.category == MODE then
      cat.name = tabName(usp.tabs[1])
      cat.icon = tabIcon(usp.tabs[1])
      for j = 2, #usp.tabs do
        table.insert(categories, i + j - 1, { category = usp.tabs[j].mode, name = tabName(usp.tabs[j]), icon = tabIcon(usp.tabs[j]) })
      end
      break
    end
  end
end

function usp.setupTab()
  placeFirstTab()
  placeExtraTabs()
end

--- Scrolling to a tab of the second row asks for a column the first row lacks, which freezes the panel.
local function guardTabColumn()
  local menu = usp.menuMap
  local buttonPropertySubMode = menu.buttonPropertySubMode
  menu.buttonPropertySubMode = function(mode, col)
    -- 9.00 has a scroll icon before the tabs, 8.00 does not.
    local tabsWidth = menu.infoTableWidth - (menu.scrollIconSize and (menu.scrollIconSize + Helper.borderSize) or 0)
    local lastColumn = math.min(math.floor(tabsWidth / (menu.sideBarWidth + Helper.borderSize)), Helper.maxTableCols - 1)
    if col and col > lastColumn then col = nil end
    return buttonPropertySubMode(mode, col)
  end
end

--- Open a tab of ours by its position in usp.tabs.
local function showTab(index)
  usp.menuMap.noupdate = false
  for _, cat in ipairs(usp.menuMapConfig.propertyCategories) do
    if cat.category == usp.tabs[index].mode then
      usp.menuMap.buttonPropertySubMode(cat.category)
      return
    end
  end
end

--- Add a copy of the shown tab right after it and open it.
local function addTab()
  if #usp.tabs >= MAX_TABS then return end
  local used, id = {}, 2
  for _, tab in ipairs(usp.tabs) do used[tab.id] = true end
  while used[id] do id = id + 1 end
  for i, tab in ipairs(usp.tabs) do
    if tab == usp.tab then
      local copy = newTab(id, tab)
      copy.name = ""
      table.insert(usp.tabs, i + 1, copy)
      saveDisplayConfig()
      placeExtraTabs()
      showTab(i + 1)
      return
    end
  end
end

local function removeTab()
  for i = 2, #usp.tabs do
    if usp.tabs[i] == usp.tab then
      table.remove(usp.tabs, i)
      saveDisplayConfig()
      placeExtraTabs()
      showTab(i - 1)
      return
    end
  end
end

-- *** per-object callback ***

--- Fired for every player object before the display, with what the map has already read of it.
function usp.collectShip(_, entry)
  if activeTab() == nil or not Helper.isComponentClass(entry.classid, "ship") then return end
  usp.entries[tostring(entry.id)] = {
    id = entry.id, name = entry.name, classid = entry.classid, purpose = entry.purpose, sector = entry.sector,
  }
end

--- A click on an unassigned ship on the map opens the vanilla tab: stay in ours when it shows the ship.
function usp.selectTab(component64, newMode)
  if newMode ~= "unassignedships" then return nil end
  local purpose, classid = GetComponentData(component64, "primarypurpose", "classid")
  local data = { purpose = PURPOSE_ICONS[purpose] and purpose or "neutral", size = getShipSize(classid), orderId = getOrderId(component64) }
  local tab = activeTab()
  if tab and passesFilter(tab, data) then return { newmode = tab.mode } end
  for _, cat in ipairs(usp.menuMapConfig.propertyCategories) do
    if cat.category == newMode then return nil end
  end
  for _, other in ipairs(usp.tabs) do
    if passesFilter(other, data) then return { newmode = other.mode } end
  end
  return { newmode = tab and tab.mode or MODE }
end

-- *** display callback ***

--- Fired at the end of createPropertyOwned, after the vanilla unassigned-ships
--- section. For a tab of ours: its settings, then the ships that pass its filter.
function usp.displayTabData(numDisplayed, instance, ftable, infoTableData)
  local tab = activeTab()
  if tab == nil then
    return { numdisplayed = numDisplayed }
  end
  usp.tab = tab

  local ships  = filterShips(tab, infoTableData.unassignedShips)
  local groups = buildGroups(ships)
  trace(string.format("tab %s: %d of %d ships, %d groups", tab.mode, #ships, #infoTableData.unassignedShips, groups and #groups or 0))
  local maxIcons  = infoTableData.maxIcons
  local totalCols = 5 + maxIcons
  local cfg       = usp.menuMapConfig
  local rowHeight = cfg.mapRowHeight  or 30
  local fontSize  = cfg.mapFontSize   or Helper.standardFontSize
  local noneText  = "-- " .. ReadText(1001, 34) .. " --"
  local dims      = splitMode(tab.groupingMode)
  local hierarchyLevels = tab.hierarchical and #dims or 0

  local function applyChange()
    usp.menuMap.noupdate = false
    saveDisplayConfig()
    placeExtraTabs()
    usp.menuMap.refreshInfoFrame()
  end
  local function addDropDown(row, col, colSpan, options, startOption, active, onChange)
    row[col]:setColSpan(colSpan):createDropDown(options, { startOption = startOption, active = active, height = rowHeight }):setTextProperties({ fontsize = fontSize })
    row[col].handlers.onDropDownActivated = function() usp.menuMap.noupdate = true end
    row[col].handlers.onDropDownDeactivated = function() usp.menuMap.noupdate = false end  -- 9.00 only
    row[col].handlers.onDropDownConfirmed = function(_, id)
      onChange(id)
      applyChange()
    end
  end

  -- *** Tab row: fold, icon, name, add, remove ***
  local tabRow = ftable:addRow("usp_tab_row", { fixed = true })
  tabRow[1]:createButton({ width = rowHeight, height = rowHeight, mouseOverText = ReadText(PAGE_ID, 109) }):setText(tab.folded and "+" or "-", { halign = "center" })
  tabRow[1].handlers.onClick = function()
    tab.folded = not tab.folded
    applyChange()
  end
  addDropDown(tabRow, 2, 1, getIconOptions(tab), (tab.icon ~= "") and tab.icon or "automatic", true, function(id) tab.icon = (id ~= "automatic") and id or "" end)
  tabRow[3]:setColSpan(totalCols - 4):createEditBox({ height = rowHeight, description = ReadText(PAGE_ID, 104) }):setText(tabName(tab), { fontsize = fontSize })
  tabRow[3].handlers.onEditBoxActivated = function() usp.menuMap.noupdate = true end
  tabRow[3].handlers.onEditBoxDeactivated = function(_, text, textchanged, isconfirmed)
    -- Escape hands over an empty text that is not confirmed.
    if textchanged and (isconfirmed or text ~= "") then tab.name = (text ~= automaticName(tab)) and text or "" end
    applyChange()
  end
  tabRow[totalCols - 1]:createButton({ height = rowHeight, active = #usp.tabs < MAX_TABS, mouseOverText = ReadText(PAGE_ID, 105) }):setText("+", { halign = "center" })
  tabRow[totalCols - 1].handlers.onClick = addTab
  tabRow[totalCols]:createButton({ height = rowHeight, active = tab.id > 1, mouseOverText = ReadText(PAGE_ID, 106) }):setText("X", { halign = "center" })
  tabRow[totalCols].handlers.onClick = removeTab

  if usp.isV9 and hierarchyLevels > 0 then
    ftable.columndata[1].width = ftable.columndata[1].width + hierarchyLevels * Helper.standardContainerOffset
    ftable.columndata[#ftable.columndata].width = ftable.columndata[#ftable.columndata].width + hierarchyLevels * Helper.standardContainerOffset
    ftable.columndata[2].width = ftable.columndata[2].width - hierarchyLevels * Helper.standardContainerOffset
    ftable.columndata[3].width = ftable.columndata[3].width - hierarchyLevels * Helper.standardContainerOffset
  end

  if not tab.folded then
    -- *** Filter: type, size, order ***
    local filterRow = ftable:addRow("usp_filter_row", { fixed = true })
    addDropDown(filterRow, 1, 2, getFilterOptions(ReadText(1001, 6400), PURPOSE_ORDER, purposeLabels()), tab.filterType, true, function(id) tab.filterType = id end)
    addDropDown(filterRow, 3, 2, getFilterOptions(ReadText(1001, 8026), SIZE_ORDER, sizeLabels()), tab.filterSize, true, function(id) tab.filterSize = id end)
    addDropDown(filterRow, 5, totalCols - 4, getOrderFilterOptions(tab, infoTableData.unassignedShips), tab.filterOrder, true, function(id) tab.filterOrder = id end)

    -- *** Grouping: up to three levels ***
    local groupingRow = ftable:addRow("usp_grouping_row", { fixed = true })
    for level, place in ipairs({ { 1, 2 }, { 3, 2 }, { 5, totalCols - 4 } }) do
      local active = level <= #dims + 1
      addDropDown(groupingRow, place[1], place[2], getGroupingOptions(dims, level), dims[level] or "none", active, function(id)
        -- All groups collapsed: the new ones start collapsed too.
        if tab.collapsible and groups and #groups > 0 then
          tab.collapseAllOnNextRender = true
          for key in pairs(headerKeys(tab, groups)) do
            if tab.groupExpandState[key] ~= false then tab.collapseAllOnNextRender = false end
          end
        end
        tab.groupingMode     = changeGrouping(tab.groupingMode, level, id)
        if tab.groupingMode == "none" then tab.collapseAllOnNextRender = false end
        tab.groupExpandState = {}
      end)
    end
  end

  -- *** Row 2: "Hierarchical" label + checkbox (only when grouping is active) ***
  if usp.tab.groupingMode ~= "none" and not tab.folded then
    local hierarchicalRow = ftable:addRow("usp_hierarchical_row", { fixed = true })
    hierarchicalRow[1]:setColSpan(2):createText(
      ReadText(PAGE_ID, 102),
      { fontsize = fontSize }
    )
    hierarchicalRow[3]:createCheckBox(usp.tab.hierarchical, { height = rowHeight, width = rowHeight })
    hierarchicalRow[3].handlers.onClick = function(_, checked)
      usp.tab.hierarchical     = checked
      usp.tab.groupExpandState = {}
      saveDisplayConfig()
      usp.menuMap.refreshInfoFrame()
    end
  end

  -- *** Row 3: "Collapsible" label + checkbox (only when grouping is active) ***
  if usp.tab.groupingMode ~= "none" and not tab.folded then
    local collapsibleRow = ftable:addRow("usp_collapse_row", { fixed = true })
    collapsibleRow[1]:setColSpan(2):createText(
      ReadText(PAGE_ID, 101),
      { fontsize = fontSize }
    )
    collapsibleRow[3]:createCheckBox(usp.tab.collapsible, { height = rowHeight, width = rowHeight })
    collapsibleRow[3].handlers.onClick = function(_, checked)
      usp.tab.collapsible      = checked
      usp.tab.groupExpandState = {}
      saveDisplayConfig()
      usp.menuMap.refreshInfoFrame()
    end
  end

  -- ── "Grouped" section header (only when grouping is active) ────────────────
  if usp.tab.groupingMode ~= "none" then
    if usp.tab.collapsible then
      local keys = headerKeys(tab, groups)
      if tab.collapseAllOnNextRender then
        tab.collapseAllOnNextRender = false
        for key in pairs(keys) do tab.groupExpandState[key] = false end
      end
      local allExpanded = true
      for key in pairs(keys) do
        if tab.groupExpandState[key] == false then allExpanded = false; break end
      end
      local grow = ftable:addRow("usp_grouped_header", Helper.headerRowProperties)
      grow.properties.fixed = true
      grow[1]:createButton({ width = rowHeight }):setText(allExpanded and "-" or "+", { halign = "center" })
      grow[1].handlers.onClick = function()
        if allExpanded then
          for key in pairs(keys) do tab.groupExpandState[key] = false end
        else
          -- Expand all: clear every collapsed entry.
          usp.tab.groupExpandState = {}
        end
        usp.menuMap.refreshInfoFrame()
      end
      grow[2]:setColSpan(totalCols - 1):createText(ReadText(PAGE_ID, 103), Helper.headerRowCenteredProperties)
    else
      local grow = ftable:addRow(false, Helper.headerRowProperties)
      grow[1]:setColSpan(totalCols):createText(ReadText(PAGE_ID, 103), Helper.headerRowCenteredProperties)
    end
  end

  --- The section of the map; on 8.00 row by row, as its section starts with a header even without a name.
  local function addShipSection(id, sectionShips)
    if usp.isV9 or #sectionShips == 0 then
      numDisplayed = usp.menuMap.createPropertySection(
        instance, id, ftable, nil, sectionShips, noneText, nil, numDisplayed, nil, usp.menuMap.propertySorterType)
      return
    end
    for _, ship in ipairs(sectionShips) do
      numDisplayed = usp.menuMap.createPropertyRow(
        instance, ftable, ship, 0, nil, nil, nil, numDisplayed, usp.menuMap.propertySorterType)
    end
  end

  -- ── Ship sections ──────────────────────────────────────────────────────────
  if usp.tab.groupingMode == "none" then
    addShipSection("usp_ships_flat", ships)
  else
    local numDims = #dims

    -- Render one group-header row with optional +/- toggle button and left-aligned label.
    -- container: the table or rowGroup to add the row into.
    local function renderGroupHeader(container, partialKey, label, isExpanded)
      local headerRow
      if usp.tab.collapsible then
        headerRow = container:addRow("usp_hdr_" .. partialKey, Helper.headerRowProperties)
        headerRow[1]:createButton({ width = rowHeight }):setText(isExpanded and "-" or "+", { halign = "center" })
        headerRow[1].handlers.onClick = function()
          if isExpanded then
            usp.tab.groupExpandState[partialKey] = false
          else
            usp.tab.groupExpandState[partialKey] = nil
          end
          usp.menuMap.refreshInfoFrame()
        end
        headerRow[2]:setColSpan(totalCols - 1):createText(label, { halign = "left", titleColor = Color["row_title"] })
      else
        headerRow = container:addRow(false, Helper.headerRowProperties)
        headerRow[1]:setColSpan(totalCols):createText(label, { halign = "left", titleColor = Color["row_title"] })
      end
    end

    -- Render ship rows with the given iteration depth for vanilla-style indentation.
    -- iteration=0: v9 hierarchical — createPropertyRow into the rowGroup at depth 0.
    -- iteration>0: v8 hierarchical — createPropertyRow with space-indent, no container.
    local function renderShipRows(container, groupShips, iteration)
      for _, ship in ipairs(groupShips) do
        if usp.isV9 then
          numDisplayed = usp.menuMap.createPropertyRow(
            instance, ftable, container, ship, iteration,
            nil, nil, nil, numDisplayed, usp.menuMap.propertySorterType)
        else
          numDisplayed = usp.menuMap.createPropertyRow(
            instance, ftable, ship, iteration,
            nil, nil, nil, numDisplayed, usp.menuMap.propertySorterType)
        end
      end
      return numDisplayed
    end

    if groups and #groups > 0 then
      if usp.tab.hierarchical and numDims > 1 then
        -- ── Hierarchical rendering: nested headers, one level per dimension ──
        -- Each level-N header is indented with (N-1) * 4 spaces, matching vanilla fleet depth.
        -- Collapsing a level-N header hides all deeper headers and ships below it.
        -- v9: each non-top level header is placed inside the parent level's rowGroup,
        --     and ships are placed inside the deepest rowGroup.
        local currentPartials = {}
        local rowGroups = {}  -- v9: [level] = the rowGroup that owns the most-recently-seen group at that level
        for _, group in ipairs(groups) do
          for level = 1, numDims do
            local partialKey = table.concat(group.keyParts, KEY_SEPARATOR, 1, level)
            if currentPartials[level] ~= partialKey then
              currentPartials[level] = partialKey
              for l = level + 1, numDims do currentPartials[l] = nil end
              -- Only show header if all ancestor levels are visible.
              if isChainVisible(group.keyParts, level - 1) then
                -- v9: rowGroup nesting provides visual depth; no manual indent needed.
                -- v8: prepend spaces to simulate indentation.
                local headerLabel = usp.isV9 and group.labelParts[level]
                  or (string.rep("    ", level - 1) .. group.labelParts[level])
                if usp.isV9 then
                  -- Each group gets its OWN new rowGroup; the header is its very first row.
                  -- Rule: once a sub-rowGroup has received rows, the parent can't receive
                  -- more direct rows — the disconnect check fires. But addRowGroup itself
                  -- never triggers the check (only addRow does), and when firstrow==0
                  -- (first-ever addRow on a brand-new group) the check is also skipped.
                  -- So: create group, add header (firstrow=0 → safe), then add sub-groups
                  -- and ship rows while still in this group (previousRow == self.index → safe).
                  -- Level auto-increments through addRowGroup's default logic, giving each
                  -- nesting depth the correct visual indent. Column widths are pre-expanded
                  -- by hierarchyLevels * standardContainerOffset at the top of displayTabData.
                  local parentContainer = (level == 1) and ftable or rowGroups[level - 1]
                  local groupContainer  = parentContainer:addRowGroup({})
                  renderGroupHeader(groupContainer, partialKey, headerLabel, isGroupExpanded(partialKey))
                  rowGroups[level] = groupContainer
                else
                  renderGroupHeader(ftable, partialKey, headerLabel, isGroupExpanded(partialKey))
                end
              end
            end
          end
          -- Ship rows: visible only when the full ancestor chain is expanded.
          -- v9: ships go into rowGroups[numDims] right after its header — no sub-groups
          --     have been added to it yet, so previousRow == self.index → safe.
          -- v8: iteration=numDims prepends spaces to each ship name.
          local shipIteration = usp.isV9 and 0 or numDims
          if isChainVisible(group.keyParts, numDims) then
            numDisplayed = renderShipRows(usp.isV9 and rowGroups[numDims] or nil,
              group.ships, shipIteration)
          end
        end
      else
        -- ── Flat rendering: one composite-key header per group ──
        for _, group in ipairs(groups) do
          local groupKey = group.key
          local expanded = isGroupExpanded(groupKey)
          renderGroupHeader(ftable, groupKey, group.label, expanded)
          if expanded then
            addShipSection("usp_grp_" .. groupKey, group.ships)
          end
        end
      end
    else
      local emptyRow = ftable:addRow(false, {})
      emptyRow[1]:setColSpan(totalCols):createText(ReadText(PAGE_ID, (#infoTableData.unassignedShips > 0) and 1001 or 1000))
    end
  end

  if usp.options.showConstruction then
    usp.menuMap.createConstructionSection(instance, "usp_constructionships", ftable, ReadText(1001, 8328), filterConstructions(tab, infoTableData.constructionShips))
  end

  usp.entries = {}
  return { numdisplayed = numDisplayed }
end

-- *** init ***

local function Init()
  debug("initialising")

  local menuMap = Helper.getMenu("MapMenu")
  if menuMap == nil or type(menuMap.registerCallback) ~= "function" then
    logError("MapMenu without callbacks: UI Extensions and HUD is not loaded")
    return
  end

  usp.menuMap       = menuMap
  usp.menuMapConfig = menuMap.uix_getConfig() or {}
  usp.playerId      = ConvertStringTo64Bit(tostring(C.GetPlayerID()))
  readOptions()
  loadDisplayConfig()

  menuMap.registerCallback(
    "createPropertyOwned_on_every_playerobject",
    usp.collectShip)
  menuMap.registerCallback(
    "createPropertyOwned_on_createPropertySection_unassignedships",
    usp.displayTabData)
  menuMap.registerCallback(
    "onRenderTargetSelect_on_propertyowned_newmode",
    usp.selectTab)

  usp.setupTab()
  guardTabColumn()

  RegisterEvent("UnassignedPlus.ConfigChanged", function()
    readOptions()
    usp.setupTab()
  end)
end

Register_OnLoad_Init(Init)
