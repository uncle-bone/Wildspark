-- Core.lua - WildGS integrated into WildSpark WildInfo.
-- Namespace, saved settings inside WildInfoCharDB.gearScore, and compatibility layer.
-- The tab and module name is WildGS. The saved key stays gearScore so existing
-- character settings keep working.
--
-- Forever runs on the retail engine (12.x API, interface 16001):
--   1. RegisterEvent with an unknown event THROWS. -> NS.RegisterEvents()
--   2. Some unit values are "secret" in combat: comparing them or using them as
--      table keys throws. -> NS.Safe()
--   3. Saved settings stay in WildInfoCharDB.gearScore so the single WildSpark
--      addon carries everything in its existing SavedVariables.

local _, addonNS = ...
local NS = addonNS.WildGS or {}
addonNS.WildGS = NS

NS.ADDON_NAME = "WildSpark"
NS.VERSION = "1.6.4"

-- =========================================================
-- 1. SETTINGS (inside WildInfoCharDB.gearScore)
-- =========================================================
local DB_DEFAULTS = {
  showItemTooltip = true,      -- item GearScore in item tooltips
  showItemDelta = true,        -- GearScore gain compared with the worn item
  showItemLevelTooltip = true, -- item level in item tooltips
  showUnitTooltip = true,      -- player GearScore in player tooltips
  showItemLevel = true,        -- average item level next to the score
  showTalentTooltip = true,    -- main talent tree and points (Fire 0/48/3)
  showTargetTooltip = true,    -- target of hovered players (Target: You / Name)
  autoInspect = true,          -- inspect players automatically on mouseover
  inspectNearby = true,        -- inspect nearby players one by one, out of combat
  showPaperDoll = true,        -- GearScore/iLvl on the character sheet
  showInspect = true,          -- GearScore/iLvl on the inspect window
  showEnchants = true,         -- enchant names next to equipment slots
  showTalentButton = true,     -- Talents button on the inspect window
  showGroupFinder = true,      -- known GearScore in the Group Finder
  shareScore = true,           -- share your GearScore with guild, group and addon users
}

function NS.DB()
  local root = rawget(_G, "WildInfoCharDB")
  if type(root) ~= "table" then
    root = {}
    _G.WildInfoCharDB = root
  end
  if type(root.gearScore) ~= "table" then
    root.gearScore = {}
  end
  local db = root.gearScore
  for key, default in pairs(DB_DEFAULTS) do
    if db[key] == nil then
      db[key] = default
    end
  end
  db.history = nil -- history curve removed in GearScore Forever 1.6.3
  return db
end

function NS.GetOption(key)
  return NS.DB()[key]
end

function NS.SetOption(key, value)
  local db = NS.DB()
  db[key] = value
  if NS.Enabled() and NS.RefreshDisplays then NS.RefreshDisplays() end
  return value
end

-- =========================================================
-- 2. SECRET VALUES
-- =========================================================
local issecret = issecretvalue or function() return false end

-- Returns v, or nil when v is a secret value that cannot be read.
function NS.Safe(v)
  if v == nil or issecret(v) then return nil end
  return v
end

-- GearScore stops all runtime work while its WildInfo module is disabled.
function NS.Enabled()
  local core = addonNS.WildInfoCore
  if core and core.IsActive then return core.IsActive() end
  if core and core.db then return core.db.enabled ~= false end
  return true
end

-- Safe UnitGUID: nil when the unit does not exist or the GUID is secret.
function NS.GUID(unit)
  local ok, guid = pcall(UnitGUID, unit)
  if not ok then return nil end
  return NS.Safe(guid)
end

-- =========================================================
-- 3. ITEM API
-- =========================================================
NS.GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
NS.GetDetailedItemLevelInfo = (C_Item and C_Item.GetDetailedItemLevelInfo)
  or GetDetailedItemLevelInfo

function NS.RequestItem(item)
  if C_Item and C_Item.RequestLoadItemDataByID then
    pcall(C_Item.RequestLoadItemDataByID, item)
  end
end

-- =========================================================
-- 4. EVENTS
-- =========================================================
local eventFrame = CreateFrame("Frame")
local handlers = {}

eventFrame:SetScript("OnEvent", function(_, event, ...)
  if not NS.Enabled() then return end
  local fn = handlers[event]
  if fn then fn(...) end
end)

-- Registers each event in a pcall: an event missing from this client is ignored
-- instead of breaking the addon load.
function NS.RegisterEvents(map)
  for event, fn in pairs(map) do
    if pcall(eventFrame.RegisterEvent, eventFrame, event) then
      handlers[event] = fn
    end
  end
end

-- =========================================================
-- 5. CHAT
-- =========================================================
local PREFIX = "|cff5aa5e6WildGS|r : "

function NS.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(msg))
end

function NS.ColorText(text, r, g, b)
  return string.format("|cff%02x%02x%02x%s|r",
    math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5), text)
end
