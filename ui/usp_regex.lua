-- Small regular expression matcher; Lua has only patterns.
-- Supports: . [] [^] \d \w \s \D \W \S \b ^ $ | () (?:) * + ? {m,n}, lazy forms and a leading (?i).

local MAX_STEPS = 20000

local ESCAPED_SETS = {
  d = function(c) return c:find("^%d$") ~= nil end,
  s = function(c) return c:find("^%s$") ~= nil end,
  -- Every letter outside ASCII counts as a word character.
  w = function(c) return c:find("^[%w_]$") ~= nil or #c > 1 end,
}
for _, name in ipairs({ "d", "s", "w" }) do
  local set = ESCAPED_SETS[name]
  ESCAPED_SETS[name:upper()] = function(c) return not set(c) end
end
local ESCAPED_CHARS = { t = "\t", n = "\n", r = "\r" }

local function toChars(text)
  local chars = {}
  for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = c end
  return chars
end

-- A node is function(state, i, continue) -> end position or nil.

local function single(test)
  return function(state, i, continue)
    local c = state.chars[i]
    if c and test(c) then return continue(i + 1) end
  end
end

local function sequence(nodes)
  local function run(state, i, continue, n)
    if not nodes[n] then return continue(i) end
    return nodes[n](state, i, function(j) return run(state, j, continue, n + 1) end)
  end
  return function(state, i, continue) return run(state, i, continue, 1) end
end

local function alternatives(nodes)
  return function(state, i, continue)
    for _, node in ipairs(nodes) do
      state.steps = state.steps + 1
      if state.steps > MAX_STEPS then return nil end
      local last = node(state, i, continue)
      if last then return last end
    end
  end
end

local function capture(node, index)
  return function(state, i, continue)
    local before = state.captures[index]
    local last = node(state, i, function(j)
      local inner = state.captures[index]
      state.captures[index] = { i, j - 1 }
      local result = continue(j)
      if not result then state.captures[index] = inner end
      return result
    end)
    if not last then state.captures[index] = before end
    return last
  end
end

local function repeated(node, min, max, lazy)
  local function run(state, i, continue, count)
    state.steps = state.steps + 1
    if state.steps > MAX_STEPS then return nil end
    local function more()
      if count >= max then return nil end
      return node(state, i, function(j)
        if j == i and count >= min then return nil end
        return run(state, j, continue, count + 1)
      end)
    end
    if count < min then return more() end
    if lazy then return continue(i) or more() end
    return more() or continue(i)
  end
  return function(state, i, continue) return run(state, i, continue, 0) end
end

local function isWordAt(state, i)
  return state.chars[i] ~= nil and ESCAPED_SETS.w(state.chars[i])
end

local function parse(chars, ignoreCase)
  local pos, groups = 1, 0
  local parseAlternatives

  local function literal(c)
    if ignoreCase then
      c = c:lower()
      return function(x) return x:lower() == c end
    end
    return function(x) return x == c end
  end

  local function parseSet()
    local negated = chars[pos] == "^"
    if negated then pos = pos + 1 end
    local tests, first = {}, true
    while true do
      local c = chars[pos]
      if not c then error("missing ]", 0) end
      if c == "]" and not first then break end
      first = false
      pos = pos + 1
      local set
      if c == "\\" then
        c = chars[pos] or error("\\ at the end", 0)
        pos = pos + 1
        set = ESCAPED_SETS[c]
        c = ESCAPED_CHARS[c] or c
      end
      if set then
        tests[#tests + 1] = set
      elseif chars[pos] == "-" and chars[pos + 1] and chars[pos + 1] ~= "]" then
        local from, to = c, chars[pos + 1]
        pos = pos + 2
        if to == "\\" then
          to = chars[pos] or error("\\ at the end", 0)
          pos = pos + 1
        end
        if #from == #to and from > to then error("range " .. from .. "-" .. to, 0) end
        tests[#tests + 1] = function(x)
          if #x ~= #from and #x ~= #to then return false end
          if x >= from and x <= to then return true end
          if not ignoreCase then return false end
          local low, up = x:lower(), x:upper()
          return (low >= from and low <= to) or (up >= from and up <= to)
        end
      else
        tests[#tests + 1] = literal(c)
      end
    end
    pos = pos + 1
    return function(x)
      for _, test in ipairs(tests) do
        if test(x) then return not negated end
      end
      return negated
    end
  end

  local function parseAtom()
    local c = chars[pos]
    pos = pos + 1
    if c == "." then return single(function() return true end) end
    if c == "[" then return single(parseSet()) end
    if c == "^" then return function(_, i, continue) if i == 1 then return continue(i) end end, true end
    if c == "$" then return function(state, i, continue) if i == #state.chars + 1 then return continue(i) end end, true end
    if c == "(" then
      local index
      if chars[pos] == "?" then
        if chars[pos + 1] ~= ":" then error("(? is not supported", 0) end
        pos = pos + 2
      else
        groups = groups + 1
        index = groups
      end
      local node = parseAlternatives()
      if chars[pos] ~= ")" then error("missing )", 0) end
      pos = pos + 1
      return index and capture(node, index) or node
    end
    if c == "\\" then
      c = chars[pos] or error("\\ at the end", 0)
      pos = pos + 1
      if c == "b" then
        return function(state, i, continue)
          if isWordAt(state, i - 1) ~= isWordAt(state, i) then return continue(i) end
        end, true
      end
      if ESCAPED_SETS[c] then return single(ESCAPED_SETS[c]) end
      if ESCAPED_CHARS[c] then return single(literal(ESCAPED_CHARS[c])) end
      if c:find("^%w$") then error("\\" .. c .. " is not supported", 0) end
      return single(literal(c))
    end
    if c == "*" or c == "+" or c == "?" then error("nothing to repeat before " .. c, 0) end
    return single(literal(c))
  end

  local function parseQuantifier()
    local c = chars[pos]
    if c == "*" then pos = pos + 1 return 0, math.huge end
    if c == "+" then pos = pos + 1 return 1, math.huge end
    if c == "?" then pos = pos + 1 return 0, 1 end
    if c == "{" then
      local min, comma, max, length = table.concat(chars, "", pos):match("^{(%d+)(,?)(%d*)}()")
      if not min then return nil end
      pos = pos + length - 1
      min = tonumber(min)
      max = (comma == "") and min or tonumber(max) or math.huge
      if max < min then error("{m,n} with n below m", 0) end
      return min, max
    end
  end

  local function parseSequence()
    local nodes = {}
    while chars[pos] and chars[pos] ~= "|" and chars[pos] ~= ")" do
      local node, isAnchor = parseAtom()
      local min, max = parseQuantifier()
      if min then
        if isAnchor then error("an anchor cannot be repeated", 0) end
        local lazy = chars[pos] == "?"
        if lazy then pos = pos + 1 end
        node = repeated(node, min, max, lazy)
      end
      nodes[#nodes + 1] = node
    end
    return sequence(nodes)
  end

  function parseAlternatives()
    local nodes = { parseSequence() }
    while chars[pos] == "|" do
      pos = pos + 1
      nodes[#nodes + 1] = parseSequence()
    end
    return (#nodes == 1) and nodes[1] or alternatives(nodes)
  end

  local root = parseAlternatives()
  if chars[pos] then error("unexpected " .. chars[pos], 0) end
  return root, groups
end

--- Returns function(text) -> first group, or the whole match without groups, or nil (plus true when it took too long); for a bad expression nil and the reason.
function UnassignedPlusRegex(expression)
  local ignoreCase = expression:sub(1, 4) == "(?i)"
  local ok, root, groups = pcall(parse, toChars(ignoreCase and expression:sub(5) or expression), ignoreCase)
  if not ok then return nil, root end
  return function(text)
    local state = { chars = toChars(text), captures = {}, steps = 0 }
    for i = 1, #state.chars + 1 do
      local fine, last = pcall(root, state, i, function(j) return j end)
      if not fine then return nil, true end
      if last then
        local group = state.captures[1] or (groups == 0) and { i, last - 1 }
        return group and table.concat(state.chars, "", group[1], group[2]) or nil
      end
      if state.steps > MAX_STEPS then return nil, true end
    end
  end
end
