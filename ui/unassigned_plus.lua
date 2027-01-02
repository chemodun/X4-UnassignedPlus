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
    const char* name;
    const char* colorid;
  } RelationRangeInfo;

  typedef uint64_t BuildTaskID;
  typedef struct {
    BuildTaskID id;
    UniverseID  buildingcontainer;
    UniverseID  component;
    const char* macro;
    const char* factionid;
    UniverseID  buildercomponent;
    int64_t     price;
    bool        ismissingresources;
    uint32_t    queueposition;
  } BuildTaskInfo;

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

  bool        IsIconValid(const char* iconid);
  bool        FilterComponentByText(UniverseID componentid, uint32_t numtexts, const char** textarray, bool includecontainedobjects);
  bool        GetDefaultOrder(Order* result, UniverseID controllableid);
  GameVersion GetGameVersion(void);
  uint32_t    GetNumOrderDefinitions(void);
  uint32_t    GetNumOrders(UniverseID controllableid);
  bool        GetOrderDefinition(OrderDefinition* result, const char* orderdefid);
  uint32_t    GetOrderDefinitions(OrderDefinition* result, uint32_t resultlen);
  size_t      GetOrderQueueCurrentIdx(UniverseID controllableid);
  size_t      GetOrderQueueFirstLoopIdx(UniverseID controllableid, bool* isvalid);
  uint32_t    GetOrders(Order* result, uint32_t resultlen, UniverseID controllableid);
  UniverseID  GetPlayerID(void);
  BuildTaskInfo GetBuildTaskInfo(BuildTaskID id);
  RelationRangeInfo GetRelationRangeInfo(int32_t uirelation);
  bool        HasControllableAnyOrderFailures(UniverseID controllableid);
  int32_t     GetEntityCombinedSkill(UniverseID entityid, const char* role, const char* postid);
  bool        IsFactionInRelationRangeToFaction(const char* factionid, const char* otherfactionid, const char* range);
]]

-- *** constants ***

local PAGE_ID  = 1972092421
local MODE     = "UnassignedPlus"
local TAB_ICON = "mapst_ol_ships"
local VANILLA_ICON = "mapst_ol_unassigned"
local MAX_TABS = 9
local KEY_SEPARATOR = "\n"  -- in no ship or sector name
local MAX_LEVELS = 3
local QUESTION_TIME = 15  -- seconds the question before a removal stays
local LIST_TIME = 30      -- seconds an open list holds back the redraw on 8.00
local ALL = "all"
local NO_PREFIX = "\1none"
local UNKNOWN = "unknown"  -- a ship without a class or symbol
local CHOICE_SEPARATOR = "|"  -- several items chosen in one filter; in no type, class, symbol or order id
local TICK = "\27[widget_tick_01] "

-- Canonical sort order for each dimension.
local PURPOSE_ORDER = { "fight", "auxiliary", "trade", "mine", "salvage", "dismantling", "build", "neutral", "spacesuit" }
local SIZE_ORDER    = { "xs", "s", "m", "l", "xl" }
local RELATION_ORDER = { "own", "member", "friend", "neutral", "ownerless", "enemy", "kill" }
-- Relation ranges of the game in the order to ask for them: the first that fits is the level the game shows for a faction.
local RELATION_RANGES = { "kill", "enemy", "member", "friend", "neutral" }
-- A relation value within each level, for its name.
local RELATION_VALUES = { kill = -30, enemy = -15, neutral = 0, friend = 15, member = 25 }
-- Entries of the sector filter that move: the sector of the selection, else the one clicked last, and where the player is.
local CURRENT_SECTOR, PLAYER_SECTOR = "current", "player"
-- Every filter list offers what fits the filters before it; type and size come first and always offer all.
local FILTER_CHAIN = { "filterClass", "filterSymbol", "filterOrder", "filterModel", "filterCurrent", "filterInventory", "filterDocked", "filterFailed", "filterPilot", "filterHull", "filterRelation", "filterOwner", "filterSystem", "filterSector", "filterPrefix" }

local PURPOSE_ICONS = {
  fight = "mapst_fs_fight", auxiliary = "mapst_usp_xl_neutral", trade = "mapst_fs_trade", mine = "mapst_fs_mining",
  salvage = "mapst_usp_m_tug", dismantling = "mapst_usp_l_compactor", build = "mapst_fs_build", neutral = "mapst_fs_other", spacesuit = "pi_spacesuit",
}
-- Icon, and text on page 1001; none of them is the icon of another tab of the game.
local MORE_ICONS = {
  { "mapst_mission_guidance", 3329 }, { "mapst_mission_main", 3341 }, { "mapst_mission_guild", 3333 }, { "mapst_mission_upkeep", 3305 },
  { "mapst_standing_orders", 8396 }, { "mapst_filtersystem", 3227 }, { "mapst_ao_default_global", 9171 }, { "mapst_ao_default_object", 8320 },
  { "mapst_usp_squadleader", 1112 },
}
local SIZE_ICONS = {
  xs = "mapst_usp_xs_neutral", s = "mapst_ol_ship_s", m = "mapst_ol_ship_m", l = "mapst_ol_ship_l", xl = "mapst_ol_ship_xl",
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
  -- Macro, owner and relation of their sectors, keyed by tostring(id); used within one draw.
  sectors       = {},
  -- Ships left out by a collapsed group in the last draw, keyed by tostring(64-bit id).
  hiddenShips   = {},

  -- Settings of the options page, read by readOptions.
  options       = {},

  -- Whether the options define a name prefix, set by setPrefixRule.
  hasPrefixes   = false,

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

--- The grouping levels in use: the name prefix only while the options define one.
local function groupingDims(tab)
  local dims = splitMode(tab.groupingMode)
  for i = #dims, 1, -1 do
    if dims[i] == "prefix" and not usp.hasPrefixes then table.remove(dims, i) end
  end
  return dims
end

--- 8.00.02 allowed four levels; symbols are not always used.
local function limitLevels(mode)
  local dims = splitMode(mode)
  for i = #dims, 1, -1 do
    if dims[i] == "symbol" and not usp.hasSymbols() then table.remove(dims, i) end
  end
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
    filterClass             = source.filterClass or ALL,
    filterSymbol            = usp.hasSymbols() and source.filterSymbol or ALL,
    filterOrder             = source.filterOrder or ALL,
    filterCurrent           = source.filterCurrent or ALL,
    filterInventory         = source.filterInventory or ALL,
    filterDocked            = source.filterDocked or ALL,
    filterFailed            = source.filterFailed or ALL,
    filterModel             = source.filterModel or ALL,
    filterPilot             = source.filterPilot or ALL,
    filterHull              = source.filterHull or ALL,
    filterSystem            = source.filterSystem or ALL,
    filterPrefix            = source.filterPrefix or ALL,
    filterRelation          = source.filterRelation or ALL,
    filterOwner             = source.filterOwner or ALL,
    filterSector            = source.filterSector or ALL,
    folded                  = source.folded == nil or source.folded == true or source.folded == 1,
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
    filterClass  = tab.filterClass,
    filterSymbol = tab.filterSymbol,
    filterOrder  = tab.filterOrder,
    filterCurrent = tab.filterCurrent,
    filterInventory = tab.filterInventory,
    filterDocked = tab.filterDocked,
    filterFailed = tab.filterFailed,
    filterModel  = tab.filterModel,
    filterPilot  = tab.filterPilot,
    filterHull   = tab.filterHull,
    filterSystem = tab.filterSystem,
    filterPrefix = tab.filterPrefix,
    filterRelation = tab.filterRelation,
    filterOwner  = tab.filterOwner,
    filterSector = tab.filterSector,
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
  if Helper.isComponentClass(classid, "spacesuit") then return "xs" end
  if Helper.isComponentClass(classid, "ship_xl") then return "xl"
  elseif Helper.isComponentClass(classid, "ship_l") then return "l"
  elseif Helper.isComponentClass(classid, "ship_m") then return "m"
  elseif Helper.isComponentClass(classid, "ship_xs") then return "xs"
  else return "s" end  -- ship_s (and any unknown)
end

local function getShipPurpose(classid, purpose)
  if classid and Helper.isComponentClass(classid, "spacesuit") then return "spacesuit" end
  return PURPOSE_ICONS[purpose] and purpose or "neutral"
end

local knownChoices = {}
--- The items chosen in a filter as list and set; nothing for ALL.
local function getChoices(filter)
  local choices = knownChoices[filter]
  if not choices then
    choices = { list = {}, set = {} }
    if filter ~= ALL then
      for id in string.gmatch(filter, "[^" .. CHOICE_SEPARATOR .. "]+") do
        choices.set[id] = true
        table.insert(choices.list, id)
      end
    end
    knownChoices[filter] = choices
  end
  return choices
end

--- Adds an item to a filter or takes it out, in the order of the options; without any item it is ALL.
local function toggleChoice(filter, id, options)
  if id == ALL then return ALL end
  local chosen, ids = getChoices(filter).set, {}
  for _, option in ipairs(options) do
    if option.id ~= ALL and (chosen[option.id] == true) ~= (option.id == id) then table.insert(ids, option.id) end
  end
  return (#ids > 0) and table.concat(ids, CHOICE_SEPARATOR) or ALL
end

--- Return the 1-based index of val in arr, or 99 when not found.
local function indexOf(arr, val)
  for i, v in ipairs(arr) do
    if v == val then return i end
  end
  return 99
end

-- Ship types with the same name in the game.
local CLASS_ALIASES = { largeminer = "miner", smalldrone = "xsdrone" }
-- Names of ship types without an entry in UnassignedPlusShips, as read from the ships.
local unknownClassLabels = {}
-- Sort text of each symbol on the map: big ships first.
local symbolSortTexts = {}
local symbolTabIcons = {}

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
      dismantling = ReadText(20213, 1900),
      build     = ReadText(20213, 400),
      neutral   = ReadText(PAGE_ID, 125),   -- "Other" (no vanilla equivalent)
      racing    = ReadText(20213, 2000),
      spacesuit = ReadText(20101, 101201),  -- "Space Suit"
    }
  end
  return cachedPurposeLabels
end

local function purposeLabel(purpose)
  return purposeLabels()[purpose] or purpose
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

-- *** ship class ***

--- Whether the map has symbols that are worth a filter.
function usp.hasSymbols()
  if usp.symbolsUsed == nil then
    usp.symbolsUsed = false
    for _, extension in ipairs(GetExtensionList()) do
      if UnassignedPlusShips.symbolExtensions[extension.id] and extension.enabled and not extension.error then usp.symbolsUsed = true end
    end
  end
  return usp.symbolsUsed
end

local function getShipClass(component, classid)
  if Helper.isComponentClass(classid, "spacesuit") then return "spacesuit" end
  local shipType, typeName = GetComponentData(component, "shiptype", "shiptypename")
  if not shipType or shipType == "" then return UNKNOWN end
  local class = CLASS_ALIASES[shipType] or shipType
  if not UnassignedPlusShips.classes[class] and typeName and typeName ~= "" then unknownClassLabels[class] = typeName end
  return class
end

local function classLabel(class)
  if class == UNKNOWN then return ReadText(PAGE_ID, 125) end  -- "Other"
  if class == "spacesuit" then return purposeLabels()[class] end
  local entry = UnassignedPlusShips.classes[class]
  return entry and ReadText(UnassignedPlusShips.textPage, entry[1]) or unknownClassLabels[class] or class
end

-- *** symbol on the map ***

local function addSymbolSortText(symbol, size)
  if not symbolSortTexts[symbol] then symbolSortTexts[symbol] = (#SIZE_ORDER - indexOf(SIZE_ORDER, size)) .. symbol end
end

local function getShipSymbol(component, classid)
  if Helper.isComponentClass(classid, "spacesuit") then return "spacesuit" end
  local symbol = GetComponentData(component, "icon")
  if not symbol or symbol == "" then return UNKNOWN end
  addSymbolSortText(symbol, getShipSize(classid))
  return symbol
end

local function symbolSortText(symbol)
  return symbolSortTexts[symbol] or symbol
end

--- ship_<size>_<name>, with or without _01, has the tab icon mapst_usp_<size>_<name>, if there is one; false without.
local function symbolTabIcon(symbol)
  if symbolTabIcons[symbol] == nil then
    local name = string.gsub(string.gsub(string.lower(symbol), "^ship_", ""), "_01$", "")
    local size, rest = string.match(name, "^(x*[sml])_(.+)$")
    size = size and string.gsub(size, "^x+l$", "xl")
    local found = false
    for _, icon in ipairs(size and { size .. "_" .. rest, size .. "_sw_" .. rest, size .. "_fight" } or { "s_" .. name, "m_" .. name }) do
      if not found and C.IsIconValid("mapst_usp_" .. icon) then found = "mapst_usp_" .. icon end
    end
    symbolTabIcons[symbol] = found
  end
  return symbolTabIcons[symbol]
end

--- The name of the icon as it is in the game files.
local function symbolName(symbol)
  return (symbol == UNKNOWN or symbol == "spacesuit") and classLabel(symbol) or symbol
end

--- The symbol as a picture within a text, then its name.
local function symbolText(symbol)
  if symbol == UNKNOWN then return symbolName(symbol) end
  return "\27[" .. ((symbol == "spacesuit") and PURPOSE_ICONS.spacesuit or symbol) .. "] " .. symbolName(symbol)
end

-- *** orders ***

--- A ship that has arrived only waits, as the map shows it.
local function orderAtWork(id, hasArrived)
  return (hasArrived and (id == "MoveWait" or id == "MoveToObject")) and "Wait" or id
end

--- And whether the ship has arrived.
local function getDefaultOrderId(object64)
  local buffer = ffi.new("Order")
  local id = C.GetDefaultOrder(buffer, object64) and ffi.string(buffer.orderdef) or ""
  return (id ~= "") and id or "wait", buffer.issyncpointreached
end

--- Behaviour of a ship: "repeat[:order]" for a ship with repeat orders, or nil for its default order.
local function getRepeatOrderId(object64)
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
end

--- What the ship does right now, as the map shows it: the current order of its queue, or nil for its default order.
local function getQueueOrderId(object64)
  local count = C.GetNumOrders(object64)
  if count == 0 then return nil end
  local buffer = ffi.new("Order[?]", count)
  count = C.GetOrders(buffer, count, object64)
  local current = tonumber(C.GetOrderQueueCurrentIdx(object64))
  local id = ""
  if current >= 1 and current <= count then
    id = orderAtWork(ffi.string(buffer[current - 1].orderdef), buffer[current - 1].issyncpointreached)
  end
  return (id ~= "") and id or nil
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

--- Our tab icon for the icon of an order, or false.
local function getOrderIcon(orderIcon)
  local icon = "mapst_usp_" .. (UnassignedPlusShips.orderIconAliases[orderIcon] or orderIcon)
  return C.IsIconValid(icon) and icon or false
end

local orderTabIcons = {}
local function orderTabIcon(orderId)
  if orderTabIcons[orderId] == nil then
    local orderIcon = (orderId == "wait") and "order_wait" or "order_repeat"
    local definition = ffi.new("OrderDefinition")
    if C.GetOrderDefinition(definition, (string.gsub(orderId, "^repeat:", ""))) then orderIcon = ffi.string(definition.icon) end
    orderTabIcons[orderId] = getOrderIcon(orderIcon)
  end
  return orderTabIcons[orderId]
end

local orderIconList = nil
--- Every icon drawn for an order of the game: { icon, name of the order }, by name.
local function getOrderIconList()
  if not orderIconList then
    orderIconList = { { "mapst_usp_order_repeat", ReadText(1001, 11267) } }  -- "Repeat Orders"
    local count = C.GetNumOrderDefinitions()
    local buffer = ffi.new("OrderDefinition[?]", count)
    count = C.GetOrderDefinitions(buffer, count)
    for i = 0, count - 1 do
      local orderIcon = ffi.string(buffer[i].icon)
      local icon = not UnassignedPlusShips.orderIconAliases[orderIcon] and getOrderIcon(orderIcon)
      if icon then table.insert(orderIconList, { icon, ffi.string(buffer[i].name) }) end
    end
    table.sort(orderIconList, function(a, b) return a[2] < b[2] end)
  end
  return orderIconList
end

-- *** name prefix ***

--- Builds usp.prefixOf(name): the prefix or NO_PREFIX. Length 0 or an empty separator: no prefixes at all.
local function setPrefixRule(options)
  local find
  if options.prefixMode == "separator" then
    usp.hasPrefixes = options.prefixSeparator ~= ""
    find = function(name)
      local first = string.find(name, options.prefixSeparator, 1, true)
      return first and string.sub(name, 1, first - 1)
    end
  else
    usp.hasPrefixes = options.prefixLength > 0
    -- Characters, not bytes: a first byte and the UTF-8 bytes that follow it.
    local pattern = "^" .. string.rep("[^\128-\191]?[\128-\191]*", options.prefixLength)
    find = function(name) return string.match(name, pattern) end
  end
  usp.prefixOf = function(name)
    local prefix = string.match(find(name) or "", "^%s*(.-)%s*$")
    return (prefix ~= "") and prefix or NO_PREFIX
  end
end

--- A prefix as a choice of the filter: "=" keeps it apart from the other entries, and no character breaks the saved list.
function usp.prefixChoice(prefix)
  if prefix == NO_PREFIX then return "none" end
  return "=" .. string.gsub(prefix, "[%%;=!|%c]", function(char) return string.format("%%%02X", string.byte(char)) end)
end

function usp.prefixText(choice)
  if choice == "none" then return ReadText(PAGE_ID, 141) end
  return (string.gsub(string.sub(choice, 2), "%%(%x%x)", function(code) return string.char(tonumber(code, 16)) end))
end

--- The ships without a prefix last.
function usp.prefixSortText(choice)
  return (choice == "none") and "\255" or usp.prefixText(choice)
end

local function prefixRuleText()
  local bySeparator = usp.options.prefixMode == "separator"
  return ReadText(PAGE_ID, bySeparator and 90005 or 90006) .. ReadText(1001, 120) .. " " .. (bySeparator and ("\"" .. usp.options.prefixSeparator .. "\"") or usp.options.prefixLength) .. "\n" .. ReadText(PAGE_ID, 143)
end

local function readOptions()
  local saved = GetNPCBlackboard(usp.playerId, "$unassignedPlusConfig") or {}
  debugLevel = saved["debugLevel"] or "none"
  usp.options = {
    showConstruction = saved["showConstruction"] == 1 or saved["showConstruction"] == true,
    prefixMode       = saved["prefixMode"] or "length",
    prefixLength     = math.floor(tonumber(saved["prefixLength"]) or 0),
    prefixSeparator  = saved["prefixSeparator"] or " - ",
    ownerlessRelation = saved["ownerlessRelation"] == "ownerless" and "ownerless" or "neutral",
    keepTabNames     = saved["keepTabNames"] ~= 0 and saved["keepTabNames"] ~= false,
  }
  setPrefixRule(usp.options)
end

-- *** sectors ***

--- What the owner of a sector is to the player: own, or the relation range of the game.
local function getOwnerRelation(owner)
  if owner == "player" then return "own" end
  if owner == "ownerless" then return usp.options.ownerlessRelation end
  for _, range in ipairs(RELATION_RANGES) do
    if C.IsFactionInRelationRangeToFaction(owner, "player", range) then return range end
  end
  return UNKNOWN
end

--- Of the sector an object is in.
local function getSectorData(object)
  local sector = GetComponentData(object, "sectorid")
  local key = tostring(sector)
  local data = usp.sectors[key]
  if not data then
    local macro, owner
    if sector then macro, owner = GetComponentData(sector, "macro", "owner") end
    owner = (owner and owner ~= "") and owner or UNKNOWN
    data = { macro = macro or UNKNOWN, owner = owner, relation = (owner ~= UNKNOWN) and getOwnerRelation(owner) or UNKNOWN }
    usp.sectors[key] = data
  end
  return data
end

local sectorLabels = { [UNKNOWN] = "?" }
--- Several clusters of the map can be one system, e.g. Sol; 0 is a cluster of its own.
local function systemOf(cluster)
  local systemId, macro = GetComponentData(cluster, "systemid", "macro")
  return (systemId and systemId ~= 0) and tostring(systemId) or macro
end

local systemLabels = { [UNKNOWN] = "?" }
local function systemLabel(system)
  if not systemLabels[system] then
    for _, cluster in ipairs(GetClusters(true)) do systemLabels[systemOf(cluster)] = GetComponentData(cluster, "name") end
  end
  return systemLabels[system] or system
end

local function sectorLabel(macro)
  if macro == CURRENT_SECTOR then return ReadText(PAGE_ID, 147) end
  if macro == PLAYER_SECTOR then return ReadText(PAGE_ID, 148) end
  if not sectorLabels[macro] then
    local name = GetMacroData(macro, "name")
    sectorLabels[macro] = (name and name ~= "") and name or macro
  end
  return sectorLabels[macro]
end

--- The sectors, by macro, that CURRENT_SECTOR and PLAYER_SECTOR stand for in this draw.
local function getMovingSectors()
  if not usp.movingSectors then
    local menu = usp.menuMap
    local current, player, isSelected = {}, {}, false
    for id in pairs(menu.selectedcomponents) do
      local component = ConvertStringTo64Bit(id)
      if IsValidComponent(component) then
        isSelected = true
        current[getSectorData(component).macro] = true
      end
    end
    if not isSelected and menu.currentsector and menu.currentsector ~= 0 then
      current[GetComponentData(ConvertStringTo64Bit(tostring(menu.currentsector)), "macro") or UNKNOWN] = true
    end
    player[getSectorData(usp.playerId).macro] = true
    current[UNKNOWN], player[UNKNOWN] = nil, nil  -- in a superhighway
    usp.movingSectors = { [CURRENT_SECTOR] = current, [PLAYER_SECTOR] = player }
  end
  return usp.movingSectors
end

local function isInChosenSector(filter, macro)
  local chosen = getChoices(filter).set
  return chosen[macro]
    or chosen[CURRENT_SECTOR] and getMovingSectors()[CURRENT_SECTOR][macro]
    or chosen[PLAYER_SECTOR] and getMovingSectors()[PLAYER_SECTOR][macro]
end

--- With the name of the sector that a moving one is now.
local function sectorText(macro)
  local text = sectorLabel(macro)
  if macro ~= CURRENT_SECTOR and macro ~= PLAYER_SECTOR then return text end
  local names = {}
  for sector in pairs(getMovingSectors()[macro]) do table.insert(names, sectorLabel(sector)) end
  table.sort(names)
  return (#names > 0) and (text .. " (" .. table.concat(names, ", ") .. ")") or text
end

--- The moving ones first.
local function sectorSortText(macro)
  if macro == CURRENT_SECTOR then return " 1" end
  if macro == PLAYER_SECTOR then return " 2" end
  return sectorLabel(macro)
end

local function ownerLabel(owner)
  if owner == "ownerless" then return ReadText(PAGE_ID, 146) end
  local name = (owner ~= UNKNOWN) and GetFactionData(owner, "name") or nil
  return (name and name ~= "") and name or "?"
end

local function relationLabel(relation)
  if relation == "own" then return ReadText(PAGE_ID, 145) end
  if relation == "ownerless" then return ReadText(PAGE_ID, 146) end
  local value = RELATION_VALUES[relation]
  return value and ffi.string(C.GetRelationRangeInfo(value).name) or "?"
end

-- *** yes or no: inventory, docked, failed orders ***

--- As the tab "Ships with Inventory" of the game: something the pilot carries that is no upgrade of the player.
local function hasInventory(ship)
  local pilot = GetComponentData(ship, "assignedpilot")
  local pilot64 = pilot and ConvertIDTo64Bit(pilot)
  if not pilot64 or pilot64 == 0 or pilot64 == usp.playerId then return false end
  usp.onlineItems = usp.onlineItems or OnlineGetUserItems()
  for ware in pairs(GetInventory(pilot64) or {}) do
    if not GetWareData(ware, "ispersonalupgrade") and not usp.onlineItems[ware] then return true end
  end
  return false
end

usp.yesNo = {
  inventory = function(ship) return hasInventory(ship) end,
  docked    = function(ship) return GetComponentData(ship, "isdocked") end,
  failed    = function(_, ship64) return C.HasControllableAnyOrderFailures(ship64) end,
}

function usp.yesNoLabel(value)
  return ReadText(1001, (value == "yes") and 2617 or 2618)
end

-- *** model, system, pilot, hull ***

--- By dimension: text on page 1001, the value of a ship as a string, its label, and all values in their order when they are few.
--- nameText: for the name field, which cannot show pictures. titled: the name stands in front of the value.
usp.facts = {
  model = { text = 94, read = function(ship) return GetComponentData(ship, "macro") end, label = sectorLabel },
  system = {  -- known also in a superhighway, where there is no sector
    text = 60, label = systemLabel,
    read = function(ship)
      local cluster = GetComponentData(ship, "clusterid")
      return cluster and systemOf(cluster) or UNKNOWN
    end,
  },
  pilot = {  -- who flies the ship right now, an AI pilot by full stars
    text = 4847, titled = true, order = { "player", "5", "4", "3", "2", "1", "0", "none" },
    read = function(ship)
      local pilot = GetComponentData(ship, "assignedpilot")
      local pilot64 = pilot and ConvertIDTo64Bit(pilot)
      if not pilot64 or pilot64 == 0 then return "none" end
      if pilot64 == usp.playerId then return "player" end
      return tostring(math.floor(math.floor(C.GetEntityCombinedSkill(pilot64, nil, "aipilot") * 15 / 100) / 3))
    end,
    label = function(value) return tonumber(value) and Helper.displaySkill(tonumber(value) * 3) or usp.facts.pilot.nameText(value) end,
    nameText = function(value)
      if value == "player" then return ReadText(20203, 101) end
      if value == "none" then return ReadText(1042, 10011) end
      return value .. "/5"
    end,
  },
  hull = {
    text = 1, titled = true, order = { "full", "damaged", "low" },
    read = function(ship)
      local hull = GetComponentData(ship, "hullpercent") or 0
      return hull >= 100 and "full" or hull >= 50 and "damaged" or "low"
    end,
    label = function(value) return ({ full = "100%", damaged = "50-99%", low = "0-49%" })[value] or value end,
  },
}

-- *** tab name and icon ***

local function dimensionLabel(dim)
  if usp.facts[dim] then return ReadText(1001, usp.facts[dim].text) end
  if dim == "purpose" then return ReadText(1001, 6400) end   -- "Type"
  if dim == "size"    then return ReadText(1001, 8026) end   -- "Size"
  if dim == "class"   then return ReadText(PAGE_ID, 120) end -- "Ship class"
  if dim == "symbol"  then return ReadText(PAGE_ID, 121) end -- "Map symbol"
  if dim == "order"   then return ReadText(1001, 8360) end   -- "Behaviour"
  if dim == "current" then return ReadText(1001, 8392) end   -- "Current Order"
  if dim == "inventory" then return ReadText(1001, 2202) end -- "Inventory"
  if dim == "docked"  then return ReadText(1001, 3249) end   -- "Docked"
  if dim == "failed"  then return ReadText(1001, 11621) end  -- "Failed Orders"
  if dim == "sector"  then return ReadText(1001, 11284) end  -- "Sector"
  if dim == "owner"   then return ReadText(PAGE_ID, 142) end -- "Sector owner"
  if dim == "relation" then return ReadText(PAGE_ID, 144) end -- "Owner relation"
  return ReadText(PAGE_ID, 108)                              -- "Name prefix"
end

--- The items chosen in a filter in words.
local function choicesText(filter, getLabel)
  local labels = {}
  for i, id in ipairs(getChoices(filter).list) do labels[i] = getLabel(id) end
  return table.concat(labels, " + ")
end

--- The filter in words, or nil without one. The name field cannot show a picture.
local function filterText(tab, forName)
  local parts = {}
  local function add(filter, getLabel, dim)
    local title = dim and (dimensionLabel(dim) .. ReadText(1001, 120) .. " ") or ""
    if filter ~= ALL then table.insert(parts, title .. choicesText(filter, getLabel)) end
  end
  add(tab.filterType, purposeLabel)
  add(tab.filterClass, classLabel)
  add(tab.filterModel, usp.facts.model.label)
  add(tab.filterSymbol, forName and symbolName or symbolText)
  add(tab.filterSize, string.upper)
  add(tab.filterOrder, orderLabel)
  add(tab.filterCurrent, orderLabel, "current")  -- else it reads like a behaviour
  add(tab.filterInventory, usp.yesNoLabel, "inventory")
  add(tab.filterDocked, usp.yesNoLabel, "docked")
  add(tab.filterFailed, usp.yesNoLabel, "failed")
  add(tab.filterPilot, forName and usp.facts.pilot.nameText or usp.facts.pilot.label, "pilot")
  add(tab.filterHull, usp.facts.hull.label, "hull")
  add(tab.filterRelation, relationLabel, "relation")
  add(tab.filterOwner, ownerLabel)
  add(tab.filterSystem, usp.facts.system.label)
  if usp.hasPrefixes then add(tab.filterPrefix, usp.prefixText, "prefix") end
  add(tab.filterSector, forName and sectorLabel or sectorText)
  return (#parts > 0) and table.concat(parts, ", ") or nil
end

--- What the tab shows, in one line: the filter, then the grouping.
local function ruleText(tab)
  local text = filterText(tab) or ReadText(PAGE_ID, 110)
  local dims = groupingDims(tab)
  if #dims == 0 then return text end
  for i, dim in ipairs(dims) do dims[i] = dimensionLabel(dim) end
  return text .. " | " .. ReadText(PAGE_ID, 100) .. " " .. table.concat(dims, ", ")
end

--- Without a name of its own a tab is named after its filter, numbered when an earlier tab has the same.
local function automaticName(tab)
  local base = filterText(tab, true) or ReadText(PAGE_ID, 1)
  local number = 1
  for _, other in ipairs(usp.tabs) do
    if other == tab then break end
    if other.name == "" and (filterText(other, true) or ReadText(PAGE_ID, 1)) == base then number = number + 1 end
  end
  return base .. ((number > 1) and (" " .. number) or "")
end

local function tabName(tab)
  return (tab.name ~= "") and tab.name or automaticName(tab)
end

--- Of the first filter with exactly one item that has an icon.
local function automaticIcon(tab)
  local class = UnassignedPlusShips.classes[tab.filterClass]
  return #getChoices(tab.filterSymbol).list == 1 and symbolTabIcon(tab.filterSymbol)
    or class and class[2]
    or tab.filterClass == "spacesuit" and PURPOSE_ICONS.spacesuit
    or PURPOSE_ICONS[tab.filterType]
    or #getChoices(tab.filterCurrent).list == 1 and orderTabIcon(tab.filterCurrent)
    or #getChoices(tab.filterOrder).list == 1 and orderTabIcon(tab.filterOrder)
    or tab.filterInventory == "yes" and "mapst_ol_inventory"
    or SIZE_ICONS[tab.filterSize]
    or TAB_ICON
end

local function tabIcon(tab)
  if tab.icon ~= "" then return tab.icon end
  return automaticIcon(tab)
end

-- *** filter ***

--- The values of a ship for filter and grouping. All but purpose, size and sector name are read only when asked for.
local function newShipData(entry)
  return setmetatable({
    purpose    = getShipPurpose(entry.classid, entry.purpose),
    size       = getShipSize(entry.classid),
    sectorName = (entry.sector and entry.sector ~= "") and entry.sector or "?",
  }, { __index = function(data, key)
    local value
    if key == "class" then value = getShipClass(entry.id, entry.classid) end
    if key == "symbol" then value = getShipSymbol(entry.id, entry.classid) end
    if key == "id64" then value = entry.id64 or ConvertIDTo64Bit(entry.id) end
    if key == "defaultOrderId" or key == "hasArrived" then
      data.defaultOrderId, data.hasArrived = getDefaultOrderId(data.id64)
      return data[key]
    end
    if key == "orderId" then value = getRepeatOrderId(data.id64) or data.defaultOrderId end
    if key == "currentId" then
      value = getQueueOrderId(data.id64) or orderAtWork(data.defaultOrderId, data.hasArrived)
      value = UnassignedPlusShips.orderAliases[value] or value
    end
    if usp.yesNo[key] then value = usp.yesNo[key](entry.id, data.id64) and "yes" or "no" end
    if usp.facts[key] then value = usp.facts[key].read(entry.id) end
    if key == "place" then value = getSectorData(entry.id) end
    if key == "prefix" then value = usp.prefixOf(entry.name or "") end
    if key == "prefixChoice" then value = usp.prefixChoice(data.prefix) end
    data[key] = value
    return value
  end })
end

local function getShipData(ship)
  local entry = usp.entries[tostring(ship)]
  if not entry then return nil end
  entry.data = entry.data or newShipData(entry)
  return entry.data
end

--- With symbols also the icons for those of the ships in the list.
local function getIconOptions(tab, ships)
  local options, known = {}, {}
  local function add(id, icon, label)
    if known[id] then return end
    known[id] = true
    table.insert(options, { id = id, text = "\27[" .. icon .. "] " .. label, icon = "", displayremoveoption = false })
  end
  add("automatic", automaticIcon(tab), ReadText(1001, 11650))  -- "Automatic"
  add(TAB_ICON, TAB_ICON, ReadText(PAGE_ID, 1))
  add(VANILLA_ICON, VANILLA_ICON, ReadText(1001, 8327))  -- "Unassigned Ships"
  for _, purpose in ipairs(PURPOSE_ORDER) do add(PURPOSE_ICONS[purpose], PURPOSE_ICONS[purpose], purposeLabels()[purpose]) end
  for _, size in ipairs(SIZE_ORDER) do add(SIZE_ICONS[size], SIZE_ICONS[size], sizeLabels()[size]) end
  for _, more in ipairs(MORE_ICONS) do add(more[1], more[1], ReadText(1001, more[2])) end
  for _, order in ipairs(getOrderIconList()) do add(order[1], order[1], order[2]) end
  local sizeIcons = {}  -- list, and label per icon
  for _, group in ipairs(UnassignedPlusShips.sizes) do
    local size, types = group[1], group[2]
    for _, ship in ipairs(types) do
      local icon, parts = "mapst_usp_" .. size .. "_" .. ship[1], {}
      if ship[2] then table.insert(parts, ReadText(UnassignedPlusShips.textPage, ship[2])) end
      if ship[3] then table.insert(parts, purposeLabels()[ship[3]]) end
      table.insert(parts, string.upper(size))
      table.insert(sizeIcons, icon)
      sizeIcons[icon] = table.concat(parts, ", ")
    end
  end
  if usp.hasSymbols() then
    local symbols = {}
    for _, ship in ipairs(ships) do
      local data = getShipData(ship)
      if data and data.symbol ~= UNKNOWN and not known[data.symbol] then
        known[data.symbol] = true
        table.insert(symbols, data.symbol)
      end
    end
    table.sort(symbols, function(a, b) return symbolSortText(a) < symbolSortText(b) end)
    for _, symbol in ipairs(symbols) do
      local icon = symbolTabIcon(symbol)
      if icon then add(icon, icon, sizeIcons[icon] or symbolName(symbol)) end
    end
  end
  for _, icon in ipairs(sizeIcons) do add(icon, icon, sizeIcons[icon]) end
  if tab.icon ~= "" then add(tab.icon, tab.icon, tab.icon) end
  return options
end

--- Any of the items chosen in one filter, but every filter.
local function passesFilter(tab, data)
  return (tab.filterType == ALL or getChoices(tab.filterType).set[data.purpose])
    and (tab.filterSize == ALL or getChoices(tab.filterSize).set[data.size])
    and (tab.filterClass == ALL or getChoices(tab.filterClass).set[data.class])
    and (tab.filterSymbol == ALL or getChoices(tab.filterSymbol).set[data.symbol])
    and (tab.filterOrder == ALL or getChoices(tab.filterOrder).set[data.orderId])
    and (tab.filterCurrent == ALL or getChoices(tab.filterCurrent).set[data.currentId])
    and (tab.filterInventory == ALL or getChoices(tab.filterInventory).set[data.inventory])
    and (tab.filterDocked == ALL or getChoices(tab.filterDocked).set[data.docked])
    and (tab.filterFailed == ALL or getChoices(tab.filterFailed).set[data.failed])
    and (tab.filterModel == ALL or getChoices(tab.filterModel).set[data.model])
    and (tab.filterPilot == ALL or getChoices(tab.filterPilot).set[data.pilot])
    and (tab.filterHull == ALL or getChoices(tab.filterHull).set[data.hull])
    and (tab.filterPrefix == ALL or not usp.hasPrefixes or getChoices(tab.filterPrefix).set[data.prefixChoice])
    and (tab.filterSystem == ALL or getChoices(tab.filterSystem).set[data.system])
    and (tab.filterSector == ALL or isInChosenSector(tab.filterSector, data.place.macro))
    and (tab.filterOwner == ALL or getChoices(tab.filterOwner).set[data.place.owner])
    and (tab.filterRelation == ALL or getChoices(tab.filterRelation).set[data.place.relation])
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

--- withMapFilter: false where the map leaves out these rows and tells about an empty list itself.
local function filterShips(tab, ships, withMapFilter)
  local passed = {}
  for _, ship in ipairs(ships) do
    local data = getShipData(ship)
    if data and passesFilter(tab, data) and (not withMapFilter or isShownByMap(ship)) then table.insert(passed, ship) end
  end
  return passed
end

--- The map joins queued ships of one macro in one entry, whatever the shipyard: one entry per shipyard here.
local function splitByShipyard(construction)
  if not construction.ids or #construction.ids < 2 then return { construction } end
  local entries, byShipyard = {}, {}
  for _, id in ipairs(construction.ids) do
    local info = C.GetBuildTaskInfo(id)
    local key = tostring(info.buildingcontainer)
    local entry = byShipyard[key]
    if entry then
      entry.amount = entry.amount + 1
      table.insert(entry.ids, id)
    else
      entry = {}
      for name, value in pairs(construction) do entry[name] = value end
      entry.id, entry.buildingcontainer, entry.buildercomponent = id, info.buildingcontainer, info.buildercomponent
      entry.price, entry.ismissingresources, entry.queueposition = info.price, info.ismissingresources, info.queueposition
      entry.amount, entry.ids = 1, { id }
      byShipyard[key] = entry
      table.insert(entries, entry)
    end
  end
  return entries
end

--- For the filters. Unknown type, class, model, symbol and size pass only without these filters; there is no order, pilot or hull yet.
local function readConstruction(construction)
  local macro = construction.macro
  if (not macro or macro == "") and construction.component ~= 0 then
    local component = ConvertStringToLuaID(tostring(construction.component))
    macro = IsValidComponent(component) and GetComponentData(component, "macro") or nil
  end
  local yard = ConvertStringToLuaID(tostring(construction.buildingcontainer))
  local data = { place = getSectorData(yard), system = usp.facts.system.read(yard), inventory = "no", docked = "no", failed = "no" }
  if macro and macro ~= "" then
    data.model = macro
    local purpose = GetMacroData(macro, "primarypurpose")
    data.purpose = PURPOSE_ICONS[purpose] and purpose or "neutral"
    for _, candidate in ipairs(SIZE_ORDER) do
      if IsMacroClass(macro, "ship_" .. candidate) then data.size = candidate end
    end
    local class, symbol = GetMacroData(macro, "shiptype", "icon")
    data.class = class and class ~= "" and (CLASS_ALIASES[class] or class) or UNKNOWN
    data.symbol = symbol and symbol ~= "" and symbol or UNKNOWN
    if data.symbol ~= UNKNOWN then addSymbolSortText(data.symbol, data.size) end
  end
  return data
end

--- The entries of the map with their data; an entry without data is the gap between the ships at work and the queue.
local function readConstructions(constructions)
  local entries = {}
  for _, construction in ipairs(usp.options.showConstruction and constructions or {}) do
    if construction.empty then
      table.insert(entries, { construction = construction })
    else
      for _, part in ipairs(splitByShipyard(construction)) do
        table.insert(entries, { construction = part, data = readConstruction(part) })
      end
    end
  end
  return entries
end

local function filterConstructions(tab, entries)
  local passed = {}
  for _, entry in ipairs(entries) do
    if entry.data then
      if passesFilter(tab, entry.data) then table.insert(passed, entry.construction) end
    elseif #passed > 0 then
      table.insert(passed, entry.construction)
    end
  end
  if #passed > 0 and passed[#passed].empty then table.remove(passed) end
  return passed
end

local function getFilterOptions(values, labels, getText)
  local options = { { id = ALL, text = ReadText(1001, 2963), icon = "", displayremoveoption = false } }
  for _, value in ipairs(values) do
    table.insert(options, { id = value, text = getText and getText(value) or labels[value] or value, icon = "", displayremoveoption = false })
  end
  return options
end

function usp.getYesNoOptions()
  return getFilterOptions({ "yes", "no" }, { yes = usp.yesNoLabel("yes"), no = usp.yesNoLabel("no") })
end

--- All values of a dimension with a fixed order.
function usp.getFactOptions(dim)
  return getFilterOptions(usp.facts[dim].order, {}, usp.facts[dim].label)
end

--- The same filter without the given part of the chain and all after it.
local function widerFilter(tab, first)
  local filter, isWider = { filterType = tab.filterType, filterSize = tab.filterSize }, false
  for _, key in ipairs(FILTER_CHAIN) do
    isWider = isWider or key == first
    filter[key] = isWider and ALL or tab[key]
  end
  return filter
end

--- The values that the ships passing the filter have, plus the chosen ones, sorted by name.
--- readValue: takes the value from the data of a ship. always: values offered in any case.
local function getUsedFilterOptions(filter, ships, constructions, readValue, chosen, getLabel, getText, always)
  local labels, values = {}, {}
  local function add(value)
    if value == nil or labels[value] then return end
    labels[value] = getLabel(value)
    table.insert(values, value)
  end
  for _, value in ipairs(getChoices(chosen).list) do add(value) end
  for _, value in ipairs(always or {}) do add(value) end
  for _, ship in ipairs(ships) do
    local data = getShipData(ship)
    if data and passesFilter(filter, data) then add(readValue(data)) end
  end
  for _, entry in ipairs(constructions) do
    if entry.data and passesFilter(filter, entry.data) then add(readValue(entry.data)) end
  end
  table.sort(values, function(a, b)
    if labels[a] ~= labels[b] then return labels[a] < labels[b] end
    return a < b
  end)
  return getFilterOptions(values, labels, getText)
end

--- All relations, so that a tab can wait for ships in danger, but "ownerless" only while the option lists it apart or the filter has it.
local function getRelationOptions(tab)
  local relations, labels = {}, {}
  for _, relation in ipairs(RELATION_ORDER) do
    if relation ~= "ownerless" or usp.options.ownerlessRelation == relation or getChoices(tab.filterRelation).set[relation] then
      table.insert(relations, relation)
      labels[relation] = relationLabel(relation)
    end
  end
  return getFilterOptions(relations, labels)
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
  local taken = {}
  for i = 1, math.min(level - 1, #dims) do taken[dims[i]] = true end
  local options = { { id = "none", text = ReadText(1042, 10011), icon = "", displayremoveoption = false } }
  for _, dim in ipairs({ "purpose", "class", "model", "symbol", "size", "order", "current", "inventory", "docked", "failed", "pilot", "hull", "relation", "owner", "system", "sector", "prefix" }) do
    if not taken[dim] and (dim ~= "symbol" or usp.hasSymbols()) and (dim ~= "prefix" or usp.hasPrefixes) then
      table.insert(options, { id = dim, text = dimensionLabel(dim), icon = "", displayremoveoption = false })
    end
  end
  return options
end

local function hasShip(filter, ships, constructions)
  for _, ship in ipairs(ships) do
    local data = getShipData(ship)
    if data and passesFilter(filter, data) then return true end
  end
  for _, entry in ipairs(constructions) do
    if entry.data and passesFilter(filter, entry.data) then return true end
  end
  return false
end

--- After a change of the filter: classes, symbols or behaviours are set back to all when no ship has any of them.
--- Not the current orders and the sectors: no ship at work on them or there just now is normal.
local function dropUnusedFilters(tab, ships, constructions)
  local changed = false
  for i, key in ipairs({ "filterClass", "filterSymbol", "filterOrder", "filterModel" }) do
    if tab[key] ~= ALL and not hasShip(widerFilter(tab, FILTER_CHAIN[i + 1]), ships, constructions) then
      tab[key], changed = ALL, true
    end
  end
  return changed
end

--- "none" at a level ends the grouping there; a later level with the same choice is dropped.
local function changeGrouping(oldDims, level, id)
  local dims = {}
  for i, dim in ipairs(oldDims) do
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
--- Returns nil without a grouping.
local function buildGroups(ships, dims)
  if #dims == 0 then return nil end

  local purposeMap = purposeLabels()
  local sizeMap    = sizeLabels()

  local orderLabels = {}
  local sorterType = usp.menuMap.propertySorterType
  local sectorInverse = (sorterType == "sectorinverse")
  local placeSorts    = {}  -- the positions in sorts[] that follow the sector sort button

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
      elseif dim == "class" then
        local dimKey = data.class
        local label = classLabel(dimKey)
        table.insert(keys,   dimKey)
        table.insert(labels, label)
        table.insert(sorts,  label)
        table.insert(sorts,  dimKey)
      elseif dim == "symbol" then
        local dimKey = data.symbol
        table.insert(keys,   dimKey)
        table.insert(labels, symbolText(dimKey))
        table.insert(sorts,  symbolSortText(dimKey))
      elseif dim == "order" or dim == "current" then
        local dimKey = (dim == "order") and data.orderId or data.currentId
        orderLabels[dimKey] = orderLabels[dimKey] or orderLabel(dimKey)
        table.insert(keys,   dimKey)
        table.insert(labels, orderLabels[dimKey])
        table.insert(sorts,  orderLabels[dimKey])
        table.insert(sorts,  dimKey)  -- two orders can have the same name
      elseif usp.yesNo[dim] then
        local dimKey = data[dim]
        table.insert(keys,   dimKey)
        table.insert(labels, dimensionLabel(dim) .. ReadText(1001, 120) .. " " .. usp.yesNoLabel(dimKey))
        table.insert(sorts,  (dimKey == "yes") and 0 or 1)
      elseif usp.facts[dim] then
        local fact, dimKey = usp.facts[dim], data[dim]
        local label = fact.label(dimKey)
        table.insert(keys,   dimKey)
        table.insert(labels, (fact.titled and (dimensionLabel(dim) .. ReadText(1001, 120) .. " ") or "") .. label)
        table.insert(sorts,  fact.order and indexOf(fact.order, dimKey) or label)
        if dim == "system" then placeSorts[#sorts] = true end
        table.insert(sorts,  dimKey)
      elseif dim == "sector" then
        local dimKey = data.sectorName
        table.insert(keys,   dimKey)
        table.insert(labels, dimKey)
        table.insert(sorts,  dimKey)
        placeSorts[#sorts] = true
      elseif dim == "owner" then
        local dimKey = data.place.owner
        local label = ownerLabel(dimKey)
        table.insert(keys,   dimKey)
        table.insert(labels, label)
        table.insert(sorts,  label)
        table.insert(sorts,  dimKey)
      elseif dim == "relation" then
        local dimKey = data.place.relation
        table.insert(keys,   dimKey)
        table.insert(labels, relationLabel(dimKey))
        table.insert(sorts,  indexOf(RELATION_ORDER, dimKey))
      elseif dim == "prefix" then
        local dimKey = data.prefix
        table.insert(keys,   dimKey)
        table.insert(labels, (dimKey == NO_PREFIX) and ReadText(PAGE_ID, 141) or dimKey)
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
        elseif sectorInverse and placeSorts[i] then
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

--- Ships per header key of the groups, with the upper levels when hierarchical.
local function countHeaders(tab, groups)
  local counts = {}
  for _, group in ipairs(groups or {}) do
    for level = tab.hierarchical and 1 or #group.keyParts, #group.keyParts do
      local key = table.concat(group.keyParts, KEY_SEPARATOR, 1, level)
      counts[key] = (counts[key] or 0) + #group.ships
    end
  end
  return counts
end

--- Puts the border on a ship of the tab and expands its group with all levels above it.
local function revealShip(tab, ships, groups, component64)
  for _, ship in ipairs(ships) do
    if ConvertStringTo64Bit(tostring(ship)) == component64 then
      usp.menuMap.highlightedbordercomponent = component64
      usp.menuMap.highlightedborderstationcategory = nil
      usp.menuMap.highlightedconstruction = nil
      usp.menuMap.selectedconstruction = nil
    end
  end
  for _, group in ipairs(groups or {}) do
    for _, ship in ipairs(group.ships) do
      if ConvertStringTo64Bit(tostring(ship)) == component64 then
        for level = 1, #group.keyParts do
          tab.groupExpandState[table.concat(group.keyParts, KEY_SEPARATOR, 1, level)] = nil
        end
        return
      end
    end
  end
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

--- A click on a button draws the panel again before the name field is closed: the typed name is taken at the start of a draw.
local function takeTypedName()
  local typed = usp.typedName
  usp.typedName = nil
  if not typed or typed.text == tabName(typed.tab) then return end
  typed.tab.name = typed.text
  saveDisplayConfig()
  placeExtraTabs()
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
      copy.folded = false
      table.insert(usp.tabs, i + 1, copy)
      saveDisplayConfig()
      placeExtraTabs()
      showTab(i + 1)
      return
    end
  end
end

local function isRemoveQuestionOpen(tab)
  return usp.removingTab ~= nil and usp.removingTab == tab and getElapsedTime() <= usp.removingUntil
end

--- The question can still be shown after its time, see redrawLater.
local function removeTab()
  if not isRemoveQuestionOpen(usp.tab) then
    usp.menuMap.refreshInfoFrame()
    return
  end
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
  if activeTab() == nil or not (Helper.isComponentClass(entry.classid, "ship") or Helper.isComponentClass(entry.classid, "spacesuit")) then return end
  usp.entries[tostring(entry.id)] = {
    id = entry.id, name = entry.name, classid = entry.classid, purpose = entry.purpose, sector = entry.sector,
  }
end

local function isVanillaTabShown()
  for _, cat in ipairs(usp.menuMapConfig.propertyCategories or {}) do
    if cat.category == "unassignedships" then return true end
  end
  return false
end

--- 8.00 does not tell when a list is closed without a choice: after a while the panel is drawn again anyway.
--- The hold is a table of our own, so that the hold (true) of another field of the map stays.
local function holdForList()
  local menu = usp.menuMap
  if usp.isV9 then menu.noupdate, usp.listOpen = true, true return end
  local hold = {}
  menu.noupdate, usp.listHold = hold, hold
  Helper.addDelayedOneTimeCallbackOnUpdate(function()
    if menu.noupdate == hold then menu.noupdate = false end
  end, false, getElapsedTime() + LIST_TIME)
end

--- Waits up to a minute while a list of the panel is open or the map is minimized.
local function redrawLater(seconds, isNeeded, attempts)
  attempts = attempts or 60
  Helper.addDelayedOneTimeCallbackOnUpdate(function()
    local menu = usp.menuMap
    if not (menu.shown and menu.infoTableMode == "propertyowned" and activeTab()) or (isNeeded and not isNeeded()) then return end
    if not menu.noupdate and not menu.minimized then  -- drawn while minimized, the panel covers the view and the map cannot be restored
      menu.refreshInfoFrame()
    elseif attempts > 1 then
      redrawLater(1, isNeeded, attempts - 1)
    end
  end, false, getElapsedTime() + seconds)
end

local function currentSectorKey()
  usp.sectors, usp.movingSectors = {}, nil
  local macros = {}
  for macro in pairs(getMovingSectors()[CURRENT_SECTOR]) do table.insert(macros, macro) end
  table.sort(macros)
  return table.concat(macros, " ")
end

--- The map does not draw the panel again for every new selection: looked at while the open tab shows the current sector.
local function watchCurrentSector()
  if usp.watch and usp.watch.time > getElapsedTime() then return end
  local watch = { time = getElapsedTime() + 0.3 }
  usp.watch = watch
  Helper.addDelayedOneTimeCallbackOnUpdate(function()
    if usp.watch ~= watch then return end  -- a redraw of the same frame has started another one
    usp.watch = nil
    local menu, tab = usp.menuMap, activeTab()
    if not (menu.shown and menu.infoTableMode == "propertyowned" and tab and getChoices(tab.filterSector).set[CURRENT_SECTOR]) then return end
    if not menu.noupdate and not menu.minimized and currentSectorKey() ~= usp.shownSector then menu.refreshInfoFrame() end
    watchCurrentSector()
  end, false, watch.time)
end

--- The map can come back to the original tab although it is hidden by now.
function usp.leaveHiddenTab()
  usp.sectors, usp.movingSectors = {}, nil  -- a click on the map can have filled them since the last draw
  if usp.menuMap.propertyMode == "unassignedships" and not isVanillaTabShown() then usp.menuMap.propertyMode = MODE end
end

--- A click on an unassigned ship on the map opens the vanilla tab: stay in ours when it shows the ship.
function usp.selectTab(component64, newMode)
  if newMode ~= "unassignedships" then return nil end
  usp.sectors, usp.movingSectors = {}, nil  -- the watch of the current sector can have filled them
  local name, purpose, classid = GetComponentData(component64, "name", "primarypurpose", "classid")
  local data = newShipData({ id = component64, id64 = component64, name = name, classid = classid, purpose = purpose })
  local tab = activeTab()
  -- The ship is selected after this call: its sector is the current one.
  getMovingSectors()[CURRENT_SECTOR] = { [data.place.macro] = true }
  if tab and passesFilter(tab, data) then
    -- Without a change of the tab only the map of 9.00 draws the panel again. The ship is selected after this call.
    -- Also for a visible ship: it can be in another, collapsed group by the next draw.
    usp.shipToReveal, usp.revealTab = component64, tab
    if usp.hiddenShips[tostring(component64)] or not usp.isV9 then
      redrawLater(0.1, function() return usp.shipToReveal == component64 end)
    end
    return { newmode = tab.mode }
  end
  if isVanillaTabShown() then return nil end
  for _, other in ipairs(usp.tabs) do
    if passesFilter(other, data) then
      usp.shipToReveal, usp.revealTab = component64, other
      return { newmode = other.mode }
    end
  end
  return { newmode = tab and tab.mode or MODE }
end

-- *** display callback ***

local UNFOLD_TEXTS = { groups = 124, ships = 114, collapse = 113 }

--- What the button for all does next: "groups" opens the groups, then "ships" the ships with a "+" of the game, then "collapse" folds both.
--- groups, groupKeys: only those that can be collapsed. Open ships count only where they can be seen. nil without anything to fold.
local function readUnfold(tab, groups, groupKeys, ships, infoTableData)
  local carriers, hasGroups = {}, #groups > 0
  local anyGroupClosed, anyShipOpen, anyShipClosed = false, false, false
  local function addShip(ship, isVisible)
    local key = tostring(ship)
    local docked = infoTableData.dockedships[key] or {}
    if #docked == 0 and not (usp.isV9 and #(infoTableData.constructions[key] or {}) > 0) or not isShownByMap(ship) then return end
    table.insert(carriers, key)
    local isOpen = usp.menuMap.isPropertyExtended(key)
    anyShipOpen, anyShipClosed = anyShipOpen or isOpen and isVisible, anyShipClosed or not isOpen
    for _, entry in ipairs(docked) do addShip(entry.component, isVisible and isOpen) end  -- a docked ship can carry ships too
  end
  for _, group in ipairs(hasGroups and groups or { { ships = ships, keyParts = {} } }) do
    local isVisible = true
    for level = tab.hierarchical and 1 or #group.keyParts, #group.keyParts do
      isVisible = isVisible and tab.groupExpandState[table.concat(group.keyParts, KEY_SEPARATOR, 1, level)] ~= false
    end
    anyGroupClosed = anyGroupClosed or not isVisible
    for _, ship in ipairs(group.ships) do addShip(ship, isVisible) end
  end
  if #carriers == 0 and not hasGroups then return nil end
  local step = "collapse"
  if not anyShipOpen then
    if anyGroupClosed then
      step = "groups"
    elseif anyShipClosed then
      step = "ships"
    end
  end
  return { tab = tab, groupKeys = groupKeys, carriers = carriers, step = step }
end

local function toggleUnfold(unfold)
  local menu, isCollapse = usp.menuMap, unfold.step == "collapse"
  -- Only the groups shown: those hidden by a filter or a search keep their state.
  for key in pairs(unfold.groupKeys) do
    if isCollapse then unfold.tab.groupExpandState[key] = false else unfold.tab.groupExpandState[key] = nil end
  end
  if unfold.step ~= "groups" then
    for _, key in ipairs(unfold.carriers) do
      menu.extendedproperty[key] = not isCollapse or nil
      if not isCollapse then menu.extendeddockedships[key] = nil end
    end
  end
  usp.shipToReveal = nil
  menu.refreshInfoFrame()
end

--- Square button, centred in a cell of any shape. availableHeight and properties.x are scaled pixels;
--- the column widths must be final. Text needs scaling = true in its own properties.
function usp.createSquareButton(cell, availableHeight, properties)
  local x = properties.x or 0
  local availableWidth = cell:getColSpanWidth() - x
  local side = math.floor(math.min(availableWidth, availableHeight))
  properties.scaling, properties.width, properties.height = false, side, side
  properties.x = x + math.floor((availableWidth - side) / 2)
  properties.y = math.floor((availableHeight - side) / 2)
  return cell:createButton(properties)
end

--- Puts the button for all in front of the title in the given row. A cell cannot change its kind: a new row takes its place.
local function addUnfoldButton(titleTable, index)
  local unfold, title, last = usp.unfold, titleTable.rows[index], titleTable.numcolumns
  if not unfold or not title or title[1].type ~= "text" or title[1].colspan ~= last then return end
  local text, height = title[1].properties, title:getHeight()
  local row = titleTable:addRow("usp_title_row", title.properties)
  table.remove(titleTable.rows)
  titleTable.rows[index], row.index = row, index
  usp.createSquareButton(row[1], height, { affectRowHeight = false, cellBGColor = text.cellBGColor,
    x = usp.isV9 and Helper.standardContainerOffset or 0, mouseOverText = ReadText(PAGE_ID, UNFOLD_TEXTS[unfold.step]) })
    :setText(unfold.step == "collapse" and "-" or "+", { scaling = true, halign = "center" })
  row[1].handlers.onClick = function() toggleUnfold(unfold) end
  row[2]:setColSpan(last - 1):createText(text.text, text)
end

--- 9.00: the name of the tab is the last title of the tab strip, which is drawn after the list.
function usp.onTabStripDrawn(_, _, tabtable)
  if not activeTab() then return end
  for index = #tabtable.rows, 2, -1 do
    local cell = tabtable.rows[index][1]
    if cell.type == "text" and cell.colspan == tabtable.numcolumns then return addUnfoldButton(tabtable, index) end
  end
end

--- The lists of model, pilot, hull and system. addFilter, usedOptions: as in displayTabData, which has no room for more names.
function usp.addFactFilters(factsRow, sectorRow, totalCols, addFilter, usedOptions)
  local facts = usp.facts
  addFilter(factsRow, 1, 2, "model", usedOptions("filterModel", function(data) return data.model end, facts.model.label), "filterModel", facts.model.label)
  addFilter(factsRow, 3, 2, "pilot", usp.getFactOptions("pilot"), "filterPilot", facts.pilot.label)
  addFilter(factsRow, 5, totalCols - 4, "hull", usp.getFactOptions("hull"), "filterHull", facts.hull.label)
  addFilter(sectorRow, 1, 2, "system", usedOptions("filterSystem", function(data) return data.system end, facts.system.label), "filterSystem", facts.system.label)
end

--- Fired at the end of createPropertyOwned, after the vanilla unassigned-ships
--- section. For a tab of ours: its settings, then the ships that pass its filter.
function usp.displayTabData(numDisplayed, instance, ftable, infoTableData)
  local tab = activeTab()
  if not isRemoveQuestionOpen(tab) then usp.removingTab = nil end
  if usp.revealTab ~= tab then usp.shipToReveal = nil end
  if tab == nil then
    return { numdisplayed = numDisplayed }
  end
  usp.tab = tab
  usp.listOpen = false
  usp.unfold = nil
  usp.hiddenShips = {}

  local constructions = readConstructions(infoTableData.constructionShips)
  if tab.checkFilter then
    tab.checkFilter = false
    if dropUnusedFilters(tab, infoTableData.unassignedShips, constructions) then
      saveDisplayConfig()
      placeExtraTabs()
    end
  end
  local dims   = groupingDims(tab)
  local ships  = filterShips(tab, infoTableData.unassignedShips, #dims > 0 or not usp.isV9)
  local groups = buildGroups(ships, dims)
  trace(string.format("tab %s: %d of %d ships, %d groups", tab.mode, #ships, #infoTableData.unassignedShips, groups and #groups or 0))
  local maxIcons  = infoTableData.maxIcons
  local totalCols = 5 + maxIcons
  local cfg       = usp.menuMapConfig
  local rowHeight = cfg.mapRowHeight  or 30
  local fontSize  = cfg.mapFontSize   or Helper.standardFontSize
  local noneText  = "-- " .. ReadText(1001, 34) .. " --"
  local isNested  = tab.hierarchical and #dims > 1
  local hierarchyLevels = isNested and #dims or 0
  local counts    = countHeaders(tab, groups)
  if usp.shipToReveal then
    if usp.menuMap.isSelectedComponent(usp.shipToReveal) then revealShip(tab, ships, groups, usp.shipToReveal) end
    usp.shipToReveal = nil
  end

  local function applyChange()
    usp.menuMap.noupdate = false
    saveDisplayConfig()
    placeExtraTabs()
    usp.menuMap.refreshInfoFrame()
  end
  -- properties: more properties of the list, such as textOverride for the text of the closed list.
  -- onChange returns false when nothing has changed: no redraw then.
  local function addDropDown(row, col, colSpan, options, startOption, properties, onChange)
    properties.startOption, properties.height = startOption, rowHeight
    properties.optionWidth = math.max(row[col]:setColSpan(colSpan):getColSpanWidth(), Helper.scaleX(260))  -- the last column is narrow
    row[col]:createDropDown(options, properties):setTextProperties({ fontsize = fontSize })
    row[col].handlers.onDropDownActivated = holdForList
    row[col].handlers.onDropDownDeactivated = function() usp.menuMap.noupdate, usp.listOpen = false, false end  -- 9.00 only
    row[col].handlers.onDropDownConfirmed = function(_, id)
      usp.listOpen = false
      if onChange(id) == false then
        usp.menuMap.noupdate = false
      else
        applyChange()
      end
    end
  end
  local function addButton(row, col, colSpan, text, mouseOverText, active, onClick)
    row[col]:setColSpan(colSpan):createButton({ height = rowHeight, active = active, mouseOverText = mouseOverText }):setText(text, { halign = "center", fontsize = fontSize })
    row[col].handlers.onClick = onClick
  end
  local function addSquareButton(row, col, mouseOverText, active, onClick)
    usp.createSquareButton(row[col], Helper.scaleY(rowHeight), { active = active, mouseOverText = mouseOverText })
    row[col].handlers.onClick = onClick
    return row[col]
  end

  -- *** Head: always one row ***
  local canCollapse = tab.collapsible and groups ~= nil and #groups > 0
  if canCollapse and tab.collapseAllOnNextRender then
    for key in pairs(counts) do tab.groupExpandState[key] = false end
    tab.collapseAllOnNextRender = false
  end
  usp.unfold = readUnfold(tab, canCollapse and groups or {}, canCollapse and counts or {}, ships, infoTableData)
  if not usp.isV9 then  -- 8.00 leaves the line with the name of the tab to the list
    local nameRow = ftable:addRow(false, { fixed = true, bgColor = Color["row_background_blue"] })
    nameRow[1]:setColSpan(totalCols):createText(tabName(tab), Helper.headerRowCenteredProperties)
    addUnfoldButton(ftable, #ftable.rows)
  end
  local tabRow = ftable:addRow("usp_tab_row", { fixed = true })
  if usp.isV9 and hierarchyLevels > 0 then
    ftable.columndata[1].width = ftable.columndata[1].width + hierarchyLevels * Helper.standardContainerOffset
    ftable.columndata[#ftable.columndata].width = ftable.columndata[#ftable.columndata].width + hierarchyLevels * Helper.standardContainerOffset
    ftable.columndata[2].width = ftable.columndata[2].width - hierarchyLevels * Helper.standardContainerOffset
    ftable.columndata[3].width = ftable.columndata[3].width - hierarchyLevels * Helper.standardContainerOffset
  end
  if usp.removingTab then
    tabRow[1]:setColSpan(2):createText(ReadText(PAGE_ID, 111), { fontsize = fontSize, color = Color["text_warning"] })
    addButton(tabRow, 3, 2, ReadText(1001, 7937), "", true, removeTab)  -- "Remove"
    addButton(tabRow, 5, totalCols - 4, ReadText(1001, 64), "", true, function()  -- "Cancel"
      usp.removingTab = nil
      usp.menuMap.refreshInfoFrame()
    end)
  else
    local rule = ruleText(tab)
    addSquareButton(tabRow, 1, ReadText(PAGE_ID, tab.folded and 109 or 112), true, function()
      tab.folded = not tab.folded
      applyChange()
    end):setIcon(tab.folded and "widget_arrow_right_01" or "widget_arrow_down_01")
    tabRow[2]:setColSpan(totalCols - 3):createText(rule, { fontsize = fontSize, mouseOverText = rule })
    local isFull = #usp.tabs >= MAX_TABS
    local centred = { scaling = true, halign = "center", fontsize = fontSize }
    addSquareButton(tabRow, totalCols - 1, isFull and string.format(ReadText(PAGE_ID, 115), MAX_TABS) or ReadText(PAGE_ID, 105), not isFull, addTab):setText("+", centred)
    addSquareButton(tabRow, totalCols, ReadText(PAGE_ID, (tab.id > 1) and 106 or 116), tab.id > 1, function()
      usp.removingTab = tab
      local untilTime = getElapsedTime() + QUESTION_TIME
      usp.removingUntil = untilTime
      redrawLater(QUESTION_TIME + 0.1, function() return usp.removingTab == tab and usp.removingUntil == untilTime end)
      usp.menuMap.refreshInfoFrame()
    end):setText("X", centred)
  end

  if not tab.folded then
    -- *** Icon and name ***
    local nameRow = ftable:addRow("usp_name_row", { fixed = true })
    addDropDown(nameRow, 1, 2, getIconOptions(tab, infoTableData.unassignedShips), (tab.icon ~= "") and tab.icon or "automatic", { mouseOverText = ReadText(PAGE_ID, 117) }, function(id)
      local icon = (id ~= "automatic") and id or ""
      if icon == tab.icon then return false end
      tab.icon = icon
    end)
    nameRow[3]:setColSpan(totalCols - 2):createEditBox({ height = rowHeight, maxChars = math.max(50, select(2, tabName(tab):gsub("[^\128-\191]", ""))), description = ReadText(PAGE_ID, 104), mouseOverText = ReadText(PAGE_ID, 118) }):setText(tabName(tab), { fontsize = fontSize })
    nameRow[3].handlers.onEditBoxActivated = function() usp.menuMap.noupdate = true end
    nameRow[3].handlers.onTextChanged = function(_, text) usp.typedName = { tab = tab, text = text } end
    nameRow[3].handlers.onEditBoxDeactivated = function(_, text, textchanged, isconfirmed, isClick)
      usp.typedName = nil
      -- Enter keeps the automatic name as the name of the player, also when it is typed again; a click elsewhere does not.
      if not textchanged and not (isconfirmed and not isClick and tab.name == "") then
        if not usp.listOpen then usp.menuMap.noupdate = false end
        return
      end
      -- Escape hands over an empty text that is not confirmed.
      if isconfirmed or text ~= "" then tab.name = text end
      if usp.listOpen then
        -- 9.00 opens a clicked list before it closes this field: the panel is drawn again once the list is closed.
        saveDisplayConfig()
        placeExtraTabs()
        redrawLater(0.1)
      else
        applyChange()
      end
    end

    -- *** Filter: type, class and size; behaviour and current order; yes or no; model, pilot and hull; owner; system and sector; name prefix and symbol, if used ***
    local unassigned = infoTableData.unassignedShips
    local filterRow = ftable:addRow("usp_filter_row", { fixed = true })
    local orderRow = ftable:addRow("usp_order_row", { fixed = true })
    local yesNoRow = ftable:addRow("usp_yesno_row", { fixed = true })
    local factsRow = ftable:addRow("usp_facts_row", { fixed = true })
    local ownerRow = ftable:addRow("usp_owner_row", { fixed = true })
    local sectorRow = ftable:addRow("usp_sector_row", { fixed = true })
    -- A click on an item switches it on or off.
    local function addFilter(row, col, colSpan, dim, options, key, getLabel, mouseOverText)
      local filter, dimLabel = tab[key], dimensionLabel(dim) .. ReadText(1001, 120) .. " "
      local choices = getChoices(filter)
      for _, option in ipairs(options) do
        if choices.set[option.id] then option.text = TICK .. option.text end
      end
      local text = (filter == ALL) and (dimLabel .. ReadText(1001, 2963)) or choicesText(filter, getLabel)  -- "All"
      local mouseOver = dimLabel .. ((filter == ALL) and ReadText(1001, 2963) or text) .. "\n" .. ReadText(PAGE_ID, 122)
      local isTitled = usp.yesNo[dim] or dim == "prefix" or usp.facts[dim] and usp.facts[dim].titled
      if isTitled and filter ~= ALL then text = dimLabel .. text end
      addDropDown(row, col, colSpan, options, choices.list[1] or ALL, { mouseOverText = mouseOver .. (mouseOverText and ("\n" .. mouseOverText) or "") }, function(id)
        local newFilter = toggleChoice(filter, id, options)
        if newFilter == filter then return false end
        takeTypedName()  -- before the filter changes the automatic name
        tab[key] = newFilter
        tab.checkFilter = true
        if not usp.options.keepTabNames then tab.name = "" end
      end)
      if #choices.list > 1 then
        local font = Helper.standardFont
        local scaledSize = Helper.scaleFont(font, fontSize)
        if TruncateText(text, font, scaledSize, row[col]:getColSpanWidth() - 2 * Helper.scaleY(rowHeight)) ~= text then
          text = (isTitled and dimLabel or "") .. getLabel(choices.list[1]) .. " +" .. (#choices.list - 1)
        end
      end
      row[col].properties.textOverride = text
    end
    local function usedOptions(key, readValue, getLabel, getText, always)
      return getUsedFilterOptions(widerFilter(tab, key), unassigned, constructions, readValue, tab[key], getLabel, getText, always)
    end
    addFilter(filterRow, 1, 2, "purpose", getFilterOptions(PURPOSE_ORDER, purposeLabels()), "filterType", purposeLabel)
    addFilter(filterRow, 3, 2, "class", usedOptions("filterClass", function(data) return data.class end, classLabel), "filterClass", classLabel)
    addFilter(filterRow, 5, totalCols - 4, "size", getFilterOptions(SIZE_ORDER, sizeLabels()), "filterSize", string.upper)
    addFilter(orderRow, 1, 2, "order", usedOptions("filterOrder", function(data) return data.orderId end, orderLabel), "filterOrder", orderLabel, ReadText(PAGE_ID, 119))
    addFilter(orderRow, 3, totalCols - 2, "current", usedOptions("filterCurrent", function(data) return data.currentId end, orderLabel), "filterCurrent", orderLabel)
    addFilter(yesNoRow, 1, 2, "inventory", usp.getYesNoOptions(), "filterInventory", usp.yesNoLabel, ReadText(PAGE_ID, 150))
    addFilter(yesNoRow, 3, 2, "failed", usp.getYesNoOptions(), "filterFailed", usp.yesNoLabel)
    addFilter(yesNoRow, 5, totalCols - 4, "docked", usp.getYesNoOptions(), "filterDocked", usp.yesNoLabel)
    usp.addFactFilters(factsRow, sectorRow, totalCols, addFilter, usedOptions)
    addFilter(ownerRow, 1, 2, "relation", getRelationOptions(tab), "filterRelation", relationLabel, ReadText(PAGE_ID, 123))
    addFilter(ownerRow, 3, totalCols - 2, "owner", usedOptions("filterOwner", function(data) return data.place.owner end, ownerLabel), "filterOwner", ownerLabel)
    addFilter(sectorRow, 3, totalCols - 2, "sector", usedOptions("filterSector", function(data) return data.place.macro end, sectorSortText, sectorText, { CURRENT_SECTOR, PLAYER_SECTOR }), "filterSector", sectorText, ReadText(PAGE_ID, 149))
    if usp.hasPrefixes then
      local prefixRow = ftable:addRow("usp_prefix_row", { fixed = true })
      addFilter(prefixRow, 1, totalCols, "prefix", usedOptions("filterPrefix", function(data) return data.prefixChoice end, usp.prefixSortText, usp.prefixText), "filterPrefix", usp.prefixText, prefixRuleText())
    end
    if usp.hasSymbols() then
      local symbolRow = ftable:addRow("usp_symbol_row", { fixed = true })
      addFilter(symbolRow, 1, totalCols, "symbol", usedOptions("filterSymbol", function(data) return data.symbol end, symbolSortText, symbolText), "filterSymbol", symbolText)
    end

    -- *** Grouping: up to three levels ***
    local groupingRow = ftable:addRow("usp_grouping_row", { fixed = true })
    for level, place in ipairs({ { 1, 2 }, { 3, 2 }, { 5, totalCols - 4 } }) do
      local dim = dims[level]
      local title = ReadText(PAGE_ID, (level == 1) and 100 or 107) .. " " .. (dim and dimensionLabel(dim) or ReadText(1042, 10011))
      local properties = { active = level <= #dims + 1, textOverride = (dim and level == 3) and dimensionLabel(dim) or title, mouseOverText = title }
      if dim == "prefix" then properties.mouseOverText = title .. "\n" .. prefixRuleText() end
      if dim == "order" then properties.mouseOverText = title .. "\n" .. ReadText(PAGE_ID, 119) end
      addDropDown(groupingRow, place[1], place[2], getGroupingOptions(dims, level), dim or "none", properties, function(id)
        if id == (dim or "none") then return false end
        -- All groups collapsed: the new ones start collapsed too.
        local allCollapsed = tab.collapsible and next(counts) ~= nil
        for key in pairs(counts) do
          if tab.groupExpandState[key] ~= false then allCollapsed = false end
        end
        tab.groupingMode            = changeGrouping(dims, level, id)
        tab.collapseAllOnNextRender = allCollapsed and tab.groupingMode ~= "none"
        tab.groupExpandState        = {}
      end)
    end

    -- *** Collapsible and nested groups ***
    if #dims > 0 then
      local groupsRow = ftable:addRow("usp_groups_row", { fixed = true })
      local function addCheckBox(col, x, textId, key)
        groupsRow[col]:createCheckBox(tab[key], { height = rowHeight, width = rowHeight, x = x })
        groupsRow[col].handlers.onClick = function(_, checked)
          tab[key] = checked
          tab.groupExpandState = {}
          applyChange()
        end
        groupsRow[col + 1]:setColSpan((col == 1) and 1 or (totalCols - col)):createText(ReadText(PAGE_ID, textId), { fontsize = fontSize })
      end
      addCheckBox(1, 0, 101, "collapsible")
      if #dims > 1 then addCheckBox(3, groupsRow[3]:getColSpanWidth() / Helper.uiScale - rowHeight, 102, "hierarchical") end
    end
  end

  --- The section of the map; on 8.00 row by row, as its section starts with a header even without a name.
  local function addShipSection(id, sectionShips)
    if #sectionShips == 0 and not usp.isV9 then  -- the section of 8.00 would add a title without text
      ftable:addRow(false, {})[2]:setColSpan(totalCols - 1):createText(noneText)
      return
    end
    if usp.isV9 then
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
  if #dims == 0 then
    addShipSection("usp_ships_flat", ships)
  else
    local numDims = #dims

    local function hideShips(groupShips)
      for _, ship in ipairs(groupShips) do usp.hiddenShips[tostring(ConvertStringTo64Bit(tostring(ship)))] = true end
    end

    -- Render one group-header row with optional +/- toggle button and left-aligned label.
    -- container: the table or rowGroup to add the row into.
    local function renderGroupHeader(container, partialKey, label, isExpanded)
      label = label .. " (" .. (counts[partialKey] or 0) .. ")"
      local headerRow
      if usp.tab.collapsible then
        headerRow = container:addRow("usp_hdr_" .. partialKey, Helper.headerRowProperties)
        headerRow[1]:createButton({ width = rowHeight }):setText(isExpanded and "-" or "+", { halign = "center" })
        headerRow[1].handlers.onClick = function()
          usp.shipToReveal = nil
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
      if isNested then
        -- ── Hierarchical rendering: nested headers, one level per dimension ──
        -- Each level-N header is indented with (N-1) * 4 spaces, matching vanilla fleet depth.
        -- Collapsing a level-N header hides all deeper headers and ships below it.
        -- v9: each non-top level header is placed inside the parent level's rowGroup,
        --     and ships are placed in a rowGroup below the deepest one.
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
          -- v9: a row group of their own below the header, as in createPropertySection: indents their buttons.
          -- v8: iteration=numDims prepends spaces to each ship name.
          local shipIteration = usp.isV9 and 0 or numDims
          if isChainVisible(group.keyParts, numDims) then
            numDisplayed = renderShipRows(usp.isV9 and rowGroups[numDims]:addRowGroup({}) or nil,
              group.ships, shipIteration)
          else
            hideShips(group.ships)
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
          else
            hideShips(group.ships)
          end
        end
      end
    else
      local emptyRow = ftable:addRow(false, {})
      emptyRow[1]:setColSpan(totalCols):createText(ReadText(PAGE_ID, (#infoTableData.unassignedShips > 0) and 1001 or 1000))
    end
  end

  if usp.options.showConstruction then
    usp.menuMap.createConstructionSection(instance, "usp_constructionships", ftable, ReadText(1001, 8328), filterConstructions(tab, constructions))
  end

  if getChoices(tab.filterSector).set[CURRENT_SECTOR] then
    usp.shownSector = currentSectorKey()
    watchCurrentSector()
  end
  usp.entries, usp.sectors, usp.movingSectors = {}, {}, nil
  return { numdisplayed = numDisplayed }
end

--- 8.00: a click on the map or on an object in the list closes an open list without telling so.
local function releaseListOnClick()
  if usp.isV9 then return end
  local menu = usp.menuMap
  local onMouseDown, updateSelectedComponents = menu.onRenderTargetMouseDown, menu.updateSelectedComponents
  local function release()
    if usp.listHold and menu.noupdate == usp.listHold then menu.noupdate = false end
  end
  menu.onRenderTargetMouseDown = function(...)
    release()
    return onMouseDown(...)
  end
  menu.updateSelectedComponents = function(modified, keepSelection, changedComponent, ...)
    if changedComponent then release() end
    return updateSelectedComponents(modified, keepSelection, changedComponent, ...)
  end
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
    "createPropertyOwned_on_start",
    function()
      takeTypedName()
      usp.leaveHiddenTab()
    end)
  menuMap.registerCallback(
    "createPropertyOwned_on_every_playerobject",
    usp.collectShip)
  menuMap.registerCallback(
    "createPropertyOwned_on_createPropertySection_unassignedships",
    usp.displayTabData)
  menuMap.registerCallback(
    "createPropertyOwned_on_tabtable_end",
    usp.onTabStripDrawn)
  menuMap.registerCallback(
    "onRenderTargetSelect_on_propertyowned_newmode",
    usp.selectTab)

  usp.setupTab()
  guardTabColumn()
  releaseListOnClick()

  RegisterEvent("UnassignedPlus.ConfigChanged", function()
    local hadPrefixes = usp.hasPrefixes
    readOptions()
    if usp.hasPrefixes ~= hadPrefixes then
      -- The levels of these tabs change, so the collapsed groups belong to other keys.
      for _, tab in ipairs(usp.tabs) do
        if string.find(tab.groupingMode, "prefix", 1, true) then tab.groupExpandState = {} end
      end
    end
    local wasSaving = usp.saveConfig
    usp.setupTab()
    if usp.saveConfig and not wasSaving then saveDisplayConfig() end
  end)
end

Register_OnLoad_Init(Init)
