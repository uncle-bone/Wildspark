-- WildInfo: aotc.gg WoW Forever rankings in player tooltips.
-- Adapted from the aotc.gg addon (version 1.1.0-20261220) for WildInfo.
-- Data packages live in Data_US/EU/KR/TW.lua and are refreshed weekly with
-- .github/scripts/update_wildinfo_rankings.py. Options are stored in
-- WildDropsCharDB (rankings, rankingsAotc, aotcShow) and edited in WildInfo's
-- settings tab.

local _, addonNS = ...
local core = addonNS.WildDropsCore
local R = addonNS.WildInfoRankings or {}
addonNS.WildInfoRankings = R
local Lookup, Text, Inspect = R.Lookup, R.Text, R.Inspect
local Aotc = {}
R.Aotc = Aotc
addonNS.WildInfoAotc = Aotc

local MAX_LEVEL = 60
local LINE_KEYS = { "hk", "kd", "ft" }
local KNOWN_RAIDS = { "Onyxia's Lair", "Barrow Deeps", "Hyjal Summit" }
local REGIONS = { [1] = "us", [2] = "kr", [3] = "eu", [4] = "tw" }

local state = { region = nil, prepared = false }
local cachedRaidNames, cachedDataDate

local function settings()
  return (core and core.db) or _G.WildDropsCharDB
end

-- Values hidden by Midnight's addon restrictions ("secret values") may be
-- passed around but not read. Treat them as absent.
local function readable(value)
  if issecretvalue and issecretvalue(value) then
    return nil
  end
  return value
end

local function resolveRegion()
  if state.region then
    return state.region
  end
  local index = type(GetCurrentRegion) == "function" and readable(GetCurrentRegion()) or nil
  state.region = REGIONS[index]
  return state.region
end

local function regionData()
  local all = addonNS.WildInfoAotcData
  local region = resolveRegion()
  return all and region and all[region] or nil, all, region
end

-- Names -----------------------------------------------------------------------

-- Character names on Forever have regionally unique names with a surname:
-- UnitName and UnitNameUnmodified return the first name and the surname
-- apart ("Ana", "Vel" for "Ana Vel"). Elsewhere the second return is the realm.
local function surnameSeparator()
  local consts = Constants and Constants.CharacterNameSeparatorConsts
  local separator = consts and readable(consts.CHARACTERNAME_SURNAME_SEPARATOR)
  if type(separator) == "string" and separator ~= "" then
    return separator
  end
  return " "
end

local function regionalNames()
  return RegionalUniqueNamesEnabled ~= nil and readable(RegionalUniqueNamesEnabled()) == true
end

local function nonEmpty(value)
  value = readable(value)
  if type(value) == "string" and value ~= "" then
    return value
  end
  return nil
end

local function withoutRealm(name)
  name = nonEmpty(name)
  return name and nonEmpty((name:gsub("%-.*$", "")))
end

local function joined(name, second)
  name = withoutRealm(name)
  second = nonEmpty(second)
  if not name or not second or not regionalNames() then
    return name
  end
  local separator = surnameSeparator()
  if name:find(separator, 1, true) then
    return name
  end
  return name .. separator .. second
end

local function fullName(unit)
  if not unit then
    return nil
  end
  local util = NameUtil and NameUtil.GetUnmodifiedUnitFullName
  if util then
    local ok, whole = pcall(util, unit)
    whole = ok and withoutRealm(whole) or nil
    if whole then
      return whole
    end
  end
  if UnitNameUnmodified then
    local whole = joined(UnitNameUnmodified(unit))
    if whole then
      return whole
    end
  end
  return joined(UnitName(unit))
end

Aotc.FullName = fullName
R.FullName = fullName

-- Saved options ---------------------------------------------------------------

function Aotc.RankingsEnabled()
  local db = settings()
  return db == nil or (db.enabled ~= false and db.rankings ~= false)
end

function Aotc.AotcEnabled()
  local db = settings()
  return db == nil or db.rankingsAotc ~= false
end

function Aotc.LineShown(key)
  local db = settings()
  local show = db and db.aotcShow
  return type(show) ~= "table" or show[key] ~= false
end

-- The known Forever raids, in the site's order, then any other raids in the
-- loaded region package, each once.
function Aotc.RaidNames()
  if cachedRaidNames and not regionData() then
    return cachedRaidNames
  end
  local names, seen = {}, {}
  for _, name in ipairs(KNOWN_RAIDS) do
    seen[name] = true
    names[#names + 1] = name
  end
  local data = regionData()
  local list = type(data) == "table" and type(data.raids) == "table" and data.raids.list
  if type(list) == "table" then
    for i = 1, #list do
      local name = type(list[i]) == "table" and list[i].name
      if type(name) == "string" and name ~= "" and not seen[name] then
        seen[name] = true
        names[#names + 1] = name
      end
    end
  end
  cachedRaidNames = names
  return names
end

function Aotc.AnyShown()
  if not (core and core.IsActive and core.IsActive()) then
    return false
  end
  if not Aotc.RankingsEnabled() or not Aotc.AotcEnabled() then
    return false
  end
  for _, key in ipairs(LINE_KEYS) do
    if Aotc.LineShown(key) then
      return true
    end
  end
  for _, name in ipairs(Aotc.RaidNames()) do
    if Aotc.LineShown("raid:" .. name) then
      return true
    end
  end
  return false
end

function Aotc.WantsLive()
  return Aotc.LineShown("hk")
end

function Aotc.Filter(entries, raids)
  local db = settings()
  local show = db and db.aotcShow
  if type(show) ~= "table" then
    return entries, raids
  end
  local keptEntries
  if entries then
    keptEntries = {}
    for key, value in pairs(entries) do
      if show[key] ~= false then
        keptEntries[key] = value
      end
    end
  end
  local keptRaids
  if raids then
    keptRaids = {}
    for _, raid in ipairs(raids) do
      if show["raid:" .. raid.name] ~= false then
        keptRaids[#keptRaids + 1] = raid
      end
    end
  end
  return keptEntries, keptRaids
end

-- Snapshot date of the loaded region package ("YYYY-MM-DD"), for the options
-- note. Falls back to the region's package date returned by Lookup.dataDate.
function Aotc.DataDate()
  if cachedDataDate and not regionData() then
    return cachedDataDate
  end
  local data, all, region = regionData()
  local raw = data and data.computedAt
  if type(raw) ~= "string" or raw == "" then
    raw = Lookup.dataDate and Lookup.dataDate(all, region) or nil
  end
  if type(raw) == "string" and #raw >= 10 then
    cachedDataDate = raw:sub(1, 10)
    return cachedDataDate
  end
  return cachedDataDate or "unknown"
end

-- Keep option labels available after ReleaseData drops the region tables.
function Aotc.CacheStatic()
  if not cachedRaidNames then cachedRaidNames = Aotc.RaidNames() end
  if not cachedDataDate or cachedDataDate == "unknown" then cachedDataDate = Aotc.DataDate() end
end

-- Lookup ----------------------------------------------------------------------

local function applyLive(info, unit, request)
  info.source = "package"
  local data = regionData()
  if not data or not Inspect or not info.player or info.level ~= MAX_LEVEL then
    return
  end
  if not Aotc.WantsLive() then
    return
  end
  local live
  if readable(UnitIsUnit(unit, "player")) then
    live = Inspect.own(info.guid, info.classId, request)
  else
    live = Inspect.cached(info.guid)
    if not live and request then
      Inspect.request(unit, info.guid, info.classId)
    end
  end
  if not live then
    return
  end
  local hk = Aotc.LineShown("hk") and Lookup.hkCell(data, live.hk) or nil
  if not hk then
    return
  end
  local entries = {}
  for key, value in pairs(info.entries or {}) do
    entries[key] = value
  end
  entries.hk = hk or entries.hk
  info.entries = entries
  info.live = live
  info.source = "live"
end

local function lookupUnit(unit, request)
  local _, all, region = regionData()
  local info = {
    name = fullName(unit),
    guid = readable(UnitGUID(unit)),
    level = readable(UnitLevel(unit)),
    classId = readable(select(3, UnitClass(unit))),
    player = readable(UnitIsPlayer(unit)),
  }
  info.id = Lookup.guidId(info.guid)
  if info.player and info.level == MAX_LEVEL then
    info.entries = Lookup.find(all, region, info.classId, info.name, info.id)
    info.raids = info.name and Lookup.raidClears(all, region, Text.slug(info.name)) or nil
  end
  if info.player and type(info.level) == "number" and info.level >= 1 and info.level < MAX_LEVEL then
    local bracket = info.name and Lookup.kdBracket(all, region, info.classId, info.name, info.level)
    info.entries = bracket and { kd = bracket } or nil
  end
  pcall(applyLive, info, unit, request)
  return info
end

-- Tooltip ---------------------------------------------------------------------

local measurer
local function textWidth(text)
  if not measurer then
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(1, 1)
    frame:SetPoint("TOPLEFT")
    frame:SetAlpha(0)
    measurer = frame:CreateFontString(nil, "ARTWORK", "GameTooltipText")
    measurer:SetPoint("TOPLEFT")
  end
  measurer:SetText(text)
  local width
  if measurer.GetUnboundedStringWidth then
    width = measurer:GetUnboundedStringWidth()
  else
    width = measurer:GetStringWidth()
  end
  width = readable(width)
  return type(width) == "number" and width or 0
end

local function showLines(tooltip, lines)
  Text.layout(lines, textWidth)
  for _, line in ipairs(lines) do
    local lr, lg, lb = Text.rgb(line.leftColor)
    if line.right then
      local rr, rg, rb = Text.rgb(line.rightColor)
      tooltip:AddDoubleLine(line.left, line.right, lr, lg, lb, rr, rg, rb)
    else
      tooltip:AddLine(line.left, lr, lg, lb)
    end
  end
end

local UNIT_FALLBACKS = { "mouseover", "target", "focus" }

local function unitGUID(token)
  local ok, guid = pcall(UnitGUID, token)
  if not ok then
    return nil
  end
  return readable(guid)
end

-- Forever returns a secret unit token from GameTooltip:GetUnit() for units
-- outside the player's party/raid. The tooltip data still carries a readable
-- GUID in the open world, so match it against readable tokens first.
local function unitOf(tooltip, data)
  if tooltip ~= GameTooltip then
    return nil
  end
  local guid = data and readable(data.guid) or nil
  if type(guid) == "string" and guid ~= "" then
    if unitGUID("player") == guid then
      return "player"
    end
    for _, token in ipairs(UNIT_FALLBACKS) do
      if unitGUID(token) == guid then
        return token
      end
    end
    if UnitTokenFromGUID then
      local ok, token = pcall(UnitTokenFromGUID, guid)
      token = ok and readable(token) or nil
      if type(token) == "string" and token ~= "" then
        return token
      end
    end
  end
  if tooltip.GetUnit then
    local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
    unit = ok and readable(unit) or nil
    if type(unit) == "string" and unit ~= "" then
      return unit
    end
  end
  return nil
end

local function tooltipData(tooltip)
  if tooltip ~= GameTooltip or not tooltip.GetPrimaryTooltipData then
    return nil
  end
  local ok, data = pcall(tooltip.GetPrimaryTooltipData, tooltip)
  return ok and data or nil
end

local function addLines(tooltip, unit)
  if not unit or not Aotc.AnyShown() then
    return false
  end
  local info = lookupUnit(unit, Aotc.WantsLive())
  local entries, raids = Aotc.Filter(info.entries, info.raids)
  local lines = Text.tooltipLines(entries, info.classId, raids)
  if not lines and Text.tooltipLines(info.entries, info.classId, info.raids) then
    -- The character has data, only in lines that are hidden.
    return false
  end
  if not lines then
    local _, all, region = regionData()
    if info.player and info.level == MAX_LEVEL and Lookup.keyMode(all, region) then
      lines = Inspect and Inspect.inFlight(info.guid) and Text.scanningLines() or Text.noDataLines()
    else
      return false
    end
  end
  showLines(tooltip, lines)
  return true
end

local function safeAdd(tooltip, unit)
  if not (core and core.IsActive and core.IsActive()) then
    return false
  end
  local ok, added = pcall(addLines, tooltip, unit)
  if not ok then
    Aotc.lastError = added
  end
  return ok and added == true
end

local function hookTooltip()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
      safeAdd(tooltip, unitOf(tooltip, data))
    end)
  elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip)
      if safeAdd(tooltip, unitOf(tooltip)) then
        tooltip:Show()
      end
    end)
  end
end

local function setupModifierRedraw()
  local frame = CreateFrame("Frame")
  frame:RegisterEvent("MODIFIER_STATE_CHANGED")
  frame:SetScript("OnEvent", function(_, event, key)
    if event ~= "MODIFIER_STATE_CHANGED" then
      return
    end
    if type(key) ~= "string" or not key:find("SHIFT", 1, true) then
      return
    end
    local wcl = addonNS.WildInfoWcl
    if not Aotc.AnyShown() and not (wcl and wcl.AnyShown()) then
      return
    end
    if not (GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown()) then
      return
    end
    local token = unitOf(GameTooltip, tooltipData(GameTooltip))
    if token and readable(UnitGUID(token)) ~= nil and readable(UnitIsPlayer(token)) then
      pcall(GameTooltip.SetUnit, GameTooltip, token)
    end
  end)
end

local function setup()
  local data = regionData()
  if data and not state.prepared then
    local _, all, region = regionData()
    if Lookup.format(all, region) == Lookup.FORMAT and Lookup.keyMode(all, region) then
      Lookup.prepare(data)
      state.prepared = true
    end
  end
  if Inspect then
    Inspect.onResult = function(_, guid)
      if Aotc.AnyShown() and GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown() then
        local token = unitOf(GameTooltip, tooltipData(GameTooltip))
        if token and readable(UnitGUID(token)) == guid then
          pcall(GameTooltip.SetUnit, GameTooltip, token)
        end
      end
    end
    Inspect.start()
  end
  setupModifierRedraw()
  hookTooltip()
end

if core and core.OnLogin then
  core.OnLogin(setup)
end
