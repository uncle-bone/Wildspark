-- WildInfo core: settings, refresh hooks and shared helpers.
-- Tooltip features that remain: NPC abilities and creature details (Abilities),
-- buff and debuff casters (CasterInfo), gathering sources (WhereToGather) and
-- Warcraft Logs rankings (Rankings/Wcl).

local ADDON_NAME, addonNS = ...
local ns = addonNS.WildInfoCore or {}
addonNS.WildInfoCore = ns

ns.PREFIX = "|cffffd100WildInfo:|r "

ns.defaults = {
    enabled = true,
    tooltip = true, -- show WildInfo NPC details on creature tooltips
    gatherSources = true, -- show WhereToGather lines on crafting material tooltips
    rankings = true, -- show player ranking lines on player tooltips
    rankingsWcl = true, -- include the embedded Warcraft Logs US PvE rankings
    buffCasters = true, -- show buff/debuff casters on aura tooltips
    buffCastersDebuffs = true, -- include debuff auras
    buffCastersOthers = false, -- also show casters on other units
    buffCastersNative = true, -- use the game's caster line (works with AuraContainer tooltips)
    hideCityNameplates = false, -- hide friendly nameplates in cities
}

-- ns.db is the saved settings table, available from ADDON_LOADED on.
ns.dataReleased = false

-- Runtime modules must use IsActive: a module turned off while data is
-- released stays inactive until /reload reloads the data files.
function ns.IsActive()
    return ns.db ~= nil and ns.db.enabled ~= false and not ns.dataReleased
end

local issecretvalue = issecretvalue -- nil on clients without secret values
function ns.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) == true
end

-- NPC ID from a unit GUID, or nil (players, objects, or a GUID we may not read).
function ns.GetNpcID(guid)
    if not guid or ns.IsSecret(guid) then return end
    local unitType, _, _, _, _, npcID = strsplit("-", guid)
    if unitType == "Creature" or unitType == "Vehicle" then
        return tonumber(npcID)
    end
end

-------------------------------------------------------------------------------
-- Module hooks and refresh
-------------------------------------------------------------------------------

local loginHandlers, refreshHandlers, settingHandlers = {}, {}, {}
local eventFrame = CreateFrame("Frame")

-- Module handlers run isolated: an error in one module must not stop the others.
-- Each distinct error is printed once, since the game hides Lua errors by default.
local reportedErrors = {}
local function ReportError(err)
    err = tostring(err)
    ns.errorCount = (ns.errorCount or 0) + 1
    ns.lastError = err
    if not reportedErrors[err] then
        reportedErrors[err] = true
        local debugPrint = addonNS.DebugPrint
        if debugPrint then debugPrint(ns.PREFIX .. "|cffff4040error:|r " .. err) end
    end
    local handler = geterrorhandler and geterrorhandler()
    if handler then handler(err) end
end

-- xpcall in Lua 5.1 takes no arguments for the function. Passing them through
-- upvalues instead of a closure keeps this allocation-free.
local runFn, runA, runB, runC, runD
local function Run()
    return runFn(runA, runB, runC, runD)
end

local function SafeCall(fn, a, b, c, d)
    runFn, runA, runB, runC, runD = fn, a, b, c, d
    xpcall(Run, ReportError)
end

-- fn() runs once at PLAYER_LOGIN, in file load order, after the core is set up.
function ns.OnLogin(fn)
    loginHandlers[#loginHandlers + 1] = fn
end

-- fn() runs on every refresh.
function ns.OnRefresh(fn)
    refreshHandlers[#refreshHandlers + 1] = fn
end

-- fn(value) runs right when the setting changes through ns.SetOption.
function ns.OnSettingChanged(key, fn)
    settingHandlers[key] = settingHandlers[key] or {}
    table.insert(settingHandlers[key], fn)
end

-- Changes a saved setting, applies it immediately and refreshes everything.
function ns.SetOption(key, value)
    ns.db[key] = value
    if not ns.IsActive() then return end
    for _, fn in ipairs(settingHandlers[key] or {}) do SafeCall(fn, value) end
    ns.Refresh()
end

function ns.Refresh()
    if not ns.IsActive() then return end
    for _, fn in ipairs(refreshHandlers) do SafeCall(fn) end
end

-- Turn WildInfo off for real: drop every large reference table. Turning it back
-- on needs /reload, which reloads the data files.
function ns.ReleaseData()
    if ns.dataReleased then return end
    ns.dataReleased = true
    if addonNS.WildInfoNameplates and addonNS.WildInfoNameplates.Shutdown then
        pcall(addonNS.WildInfoNameplates.Shutdown)
    end
    if addonNS.WildInfoWcl and addonNS.WildInfoWcl.CacheStatic then
        pcall(addonNS.WildInfoWcl.CacheStatic)
    end
    ns.GatherSources = nil
    addonNS.WildInfoWclData = nil
    addonNS.WildInfoAbilitiesNpcData, addonNS.WildInfoAbilitiesSpellData, addonNS.WildInfoAbilitiesSpellSchools = nil, nil, nil
    addonNS.WildInfoAbilitiesWagoDescriptions, addonNS.WildInfoAbilitiesWagoExtraDetails, addonNS.WildInfoAbilitiesOverlay = nil, nil, nil
    _G.WildInfoAbilitiesNpcData, _G.WildInfoAbilitiesSpellData, _G.WildInfoAbilitiesSpellSchools = nil, nil, nil
    _G.WildInfoAbilitiesWagoDescriptions, _G.WildInfoAbilitiesWagoExtraDetails, _G.WildInfoAbilitiesOverlay = nil, nil, nil
    local abilities = addonNS.WildInfoAbilities
    if abilities then
        abilities.Abilities = nil
        abilities.InstanceNpcMetadata = nil
        if abilities.HideDungeonWindow then pcall(abilities.HideDungeonWindow) end
    end
    collectgarbage("collect")
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local loadedName = ...
        if type(loadedName) ~= "string" or strlower(loadedName) ~= strlower(ADDON_NAME) then return end
        if type(WildInfoCharDB) ~= "table" then WildInfoCharDB = {} end
        ns.db = WildInfoCharDB
        for key, value in pairs(ns.defaults) do
            if ns.db[key] == nil then ns.db[key] = value end
        end
        -- Drop settings of removed tooltip features.
        ns.db.showQuestDrops, ns.db.showNormalDrops, ns.db.showRare = nil, nil, nil
        ns.db.respawnEnabled, ns.db.rankingsAotc, ns.db.aotcShow = nil, nil, nil
        if type(ns.db.gearScore) ~= "table" then ns.db.gearScore = {} end
        if type(ns.db.wclShow) ~= "table" then ns.db.wclShow = {} end
        if type(ns.db.buffCasters) ~= "boolean" then ns.db.buffCasters = true end
        if type(ns.db.buffCastersDebuffs) ~= "boolean" then ns.db.buffCastersDebuffs = true end
        if type(ns.db.buffCastersOthers) ~= "boolean" then ns.db.buffCastersOthers = false end
        if type(ns.db.buffCastersNative) ~= "boolean" then ns.db.buffCastersNative = true end
        self:UnregisterEvent("ADDON_LOADED")
        if not ns.IsActive() then ns.ReleaseData() end
    elseif event == "PLAYER_LOGIN" then
        if ns.IsActive() then
            for _, fn in ipairs(loginHandlers) do SafeCall(fn) end
        else
            ns.ReleaseData()
        end
    end
end)
