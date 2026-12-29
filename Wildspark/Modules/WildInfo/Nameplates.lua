-- WildInfo: hide friendly nameplates in cities.
-- The option is WildInfoCharDB.hideCityNameplates. It hides friendly player,
-- pet and NPC nameplates while the player is in a city and shows them again
-- when leaving. Enemy nameplates stay visible. The game's nameplate CVars are
-- not changed, so the game's own nameplate options stay as the player set them.

local _, addonNS = ...
local ns = addonNS.WildInfoCore or {}
addonNS.WildInfoCore = ns
local module = {}
addonNS.WildInfoNameplates = module

local EMPTY = {}
local MAX_MAP_CLIMB = 8

-- uiMapIDs of capital cities: Forever/Classic capitals (1453-1458) and other
-- client map IDs. C_Map.IsCityMap() is checked too, for any city it knows.
local CITY_MAP_IDS = {
    [1453] = true, [1454] = true, [1455] = true, [1456] = true,
    [1457] = true, [1458] = true,
    [1519] = true, [1497] = true, [1537] = true, [1637] = true,
    [1638] = true, [1657] = true, [1651] = true, [1681] = true,
    [103] = true, [110] = true, [111] = true, [125] = true,
    [627] = true, [4395] = true,
}

-- Fallback for clients without map data. English zone names only.
local CITY_NAMES = {
    ["stormwind city"] = true, ["stormwind"] = true,
    ["ironforge"] = true,
    ["darnassus"] = true,
    ["the exodar"] = true, ["exodar"] = true,
    ["orgrimmar"] = true,
    ["thunder bluff"] = true,
    ["undercity"] = true,
    ["silvermoon city"] = true, ["silvermoon"] = true,
    ["shattrath city"] = true, ["shattrath"] = true,
    ["dalaran"] = true,
}

local EVENT_NAMES = {
    "PLAYER_ENTERING_WORLD",
    "ZONE_CHANGED",
    "ZONE_CHANGED_INDOORS",
    "ZONE_CHANGED_NEW_AREA",
    "NAME_PLATE_UNIT_ADDED",
    "NAME_PLATE_UNIT_REMOVED",
}

local frame, ticker
local installed = false

local function IsSecret(value)
    if type(ns.IsSecret) == "function" then return ns.IsSecret(value) end
    local fn = rawget(_G, "issecretvalue")
    if type(fn) ~= "function" then return false end
    local ok, secret = pcall(fn, value)
    return ok and secret == true
end

local function MapIsCity(mapID)
    local id = tonumber(mapID)
    if not id or id <= 0 then return false end
    local hasMap = type(C_Map) == "table"
    for _ = 1, MAX_MAP_CLIMB do
        if CITY_MAP_IDS[id] then return true end
        if hasMap and type(C_Map.IsCityMap) == "function" then
            local ok, isCity = pcall(C_Map.IsCityMap, id)
            if ok and isCity == true then return true end
        end
        if not (hasMap and type(C_Map.GetMapInfo) == "function") then break end
        local ok, info = pcall(C_Map.GetMapInfo, id)
        if not ok or type(info) ~= "table" then break end
        local parent = tonumber(info.parentMapID)
        if not parent or parent <= 0 or parent == id then break end
        id = parent
    end
    return false
end

function module.IsInCity()
    local pvpType
    if type(C_PvP) == "table" and type(C_PvP.GetZonePVPInfo) == "function" then
        local ok, value = pcall(C_PvP.GetZonePVPInfo)
        if ok then pvpType = value end
    elseif type(_G.GetZonePVPInfo) == "function" then
        local ok, value = pcall(_G.GetZonePVPInfo)
        if ok then pvpType = value end
    end
    if pvpType == "sanctuary" then return true end

    if type(C_Map) == "table" and type(C_Map.GetBestMapForUnit) == "function" then
        local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
        if ok and MapIsCity(mapID) then return true end
    end

    local real = type(_G.GetRealZoneText) == "function" and _G.GetRealZoneText() or nil
    local zone = type(_G.GetZoneText) == "function" and _G.GetZoneText() or nil
    if type(real) == "string" and CITY_NAMES[real:lower()] then return true end
    if type(zone) == "string" and CITY_NAMES[zone:lower()] then return true end
    return false
end

local function OptionEnabled()
    local db = ns.db or rawget(_G, "WildInfoCharDB")
    return type(db) == "table" and db.hideCityNameplates == true
end

local function ShouldHide()
    return installed and type(ns.IsActive) == "function" and ns.IsActive()
        and OptionEnabled() and module.IsInCity()
end

local function RestoreAlpha(unitFrame)
    local saved = unitFrame.wildInfoSavedAlpha
    if saved ~= nil then
        pcall(unitFrame.SetAlpha, unitFrame, saved)
        unitFrame.wildInfoSavedAlpha = nil
    end
end

local function Restore(unitFrame, show)
    if not unitFrame then return end
    RestoreAlpha(unitFrame)
    if unitFrame.wildInfoHidden then
        unitFrame.wildInfoHidden = nil
        if show then pcall(unitFrame.Show, unitFrame) end
    end
end

local function Hide(unitFrame)
    if unitFrame.wildInfoSavedAlpha == nil then
        local ok, alpha = pcall(unitFrame.GetAlpha, unitFrame)
        unitFrame.wildInfoSavedAlpha = (ok and type(alpha) == "number") and alpha or 1
    end
    pcall(unitFrame.SetAlpha, unitFrame, 0)
    pcall(unitFrame.Hide, unitFrame)
    unitFrame.wildInfoHidden = true
end

local function IsFriendly(unit)
    if type(unit) ~= "string" or unit == "" or unit == "preview" then return false end
    if type(UnitIsUnit) == "function" then
        local ok, same = pcall(UnitIsUnit, unit, "player")
        if ok and not IsSecret(same) and same == true then return false end
    end
    if type(UnitIsFriend) ~= "function" then return false end
    local ok, friendly = pcall(UnitIsFriend, "player", unit)
    if not ok or IsSecret(friendly) then return false end
    return friendly == true
end

local function UnitFrameOf(plate)
    if not plate then return nil end
    local ok, unitFrame = pcall(function() return plate.UnitFrame end)
    if ok then return unitFrame end
end

local function UnitOf(plate)
    if not plate then return nil end
    local ok, unit = pcall(function()
        return plate.namePlateUnitToken or plate.unitToken
    end)
    if ok and unit then return unit end
    local unitFrame = UnitFrameOf(plate)
    return unitFrame and unitFrame.unit or nil
end

local function ApplyPlate(plate, hide)
    local unitFrame = UnitFrameOf(plate)
    if not unitFrame then return end
    local unit = UnitOf(plate)
    if hide and unit and IsFriendly(unit) then
        Hide(unitFrame)
    else
        Restore(unitFrame, true)
    end
end

local function Apply()
    if not installed then return end
    if not (type(ns.IsActive) == "function" and ns.IsActive()) then
        module.RestoreAll()
        return
    end
    local getPlates = type(C_NamePlate) == "table" and C_NamePlate.GetNamePlates
    local ok, plates = pcall(getPlates or function() return EMPTY end)
    if not ok or type(plates) ~= "table" then plates = EMPTY end
    local hide = ShouldHide()
    for _, plate in ipairs(plates) do ApplyPlate(plate, hide) end
end

function module.RestoreAll()
    local getPlates = type(C_NamePlate) == "table" and C_NamePlate.GetNamePlates
    if type(getPlates) ~= "function" then return end
    local ok, plates = pcall(getPlates)
    if not ok or type(plates) ~= "table" then return end
    for _, plate in ipairs(plates) do
        local unitFrame = UnitFrameOf(plate)
        if unitFrame then Restore(unitFrame, true) end
    end
end

local function DelayedApply()
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(0.25, function()
            if installed then Apply() end
        end)
    end
end

local function OnEvent(_, event, arg)
    if not installed then return end
    if event == "NAME_PLATE_UNIT_ADDED" then
        local unit = arg
        if type(unit) ~= "string" then return end
        local getPlate = type(C_NamePlate) == "table" and C_NamePlate.GetNamePlateForUnit
        local ok, plate = pcall(getPlate or function() return nil end, unit)
        if not ok or not plate then return end
        local unitFrame = UnitFrameOf(plate)
        if not unitFrame then return end
        Restore(unitFrame, true) -- clear a hide left on a reused frame
        if ShouldHide() and IsFriendly(unit) then Hide(unitFrame) end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        -- The driver may already have released the UnitFrame; when it is still
        -- here, put its alpha back and keep the hidden marker so a reused frame
        -- is shown again in NAME_PLATE_UNIT_ADDED.
        local getPlate = type(C_NamePlate) == "table" and C_NamePlate.GetNamePlateForUnit
        local ok, plate = pcall(getPlate or function() return nil end, arg)
        if not ok or not plate then return end
        local unitFrame = UnitFrameOf(plate)
        if unitFrame then RestoreAlpha(unitFrame) end
    else
        Apply()
        DelayedApply()
    end
end

function module.Install()
    if installed then return end
    installed = true
    if not frame then
        frame = CreateFrame("Frame")
        frame:SetScript("OnEvent", OnEvent)
    end
    for _, event in ipairs(EVENT_NAMES) do frame:RegisterEvent(event) end
    if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        ticker = C_Timer.NewTicker(2, function()
            if installed and OptionEnabled() then Apply() end
        end)
    end
    Apply()
    DelayedApply()
end

function module.Shutdown()
    if not installed then return end
    installed = false
    if frame then
        frame:UnregisterAllEvents()
        frame:SetScript("OnEvent", nil)
    end
    if ticker then
        pcall(ticker.Cancel, ticker)
        ticker = nil
    end
    module.RestoreAll()
end

if type(ns.OnLogin) == "function" then ns.OnLogin(module.Install) end
if type(ns.OnRefresh) == "function" then
    ns.OnRefresh(function()
        if installed then Apply() end
    end)
end
