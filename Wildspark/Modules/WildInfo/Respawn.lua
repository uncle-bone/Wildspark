-- WildInfo respawn tooltip text.
-- Shows the generated Classic reference timers only (WildInfoRespawnDB).
-- It does not record deaths or spawns in game.

local _, addonNS = ...
local ns = addonNS.WildInfoCore or {}
addonNS.WildInfoCore = ns

local function Duration(seconds)
    seconds = math.max(0, math.floor(seconds + 0.5))
    if seconds >= 3600 then
        local hours = math.floor(seconds / 3600)
        local minutes = math.floor((seconds % 3600) / 60)
        return string.format("%dh %dm", hours, minutes)
    elseif seconds >= 60 then
        return string.format("%dm %ds", math.floor(seconds / 60), seconds % 60)
    end
    return string.format("%ds", seconds)
end

local function GetReferenceRespawnText(npcID)
    local database = addonNS.WildInfoRespawnDB
    local record = type(database) == "table" and database[npcID]
    if type(record) ~= "table" then return end

    local detail
    if record.event then
        detail = "event-triggered; timer unknown"
    elseif type(record.exact) == "number" then
        detail = "about " .. Duration(record.exact)
    elseif type(record.min) == "number" and type(record.max) == "number" then
        detail = Duration(record.min) .. "–" .. Duration(record.max)
    end
    if not detail then return end
    return "Classic reference respawn: " .. detail .. " (not verified for WoW Forever)"
end

function ns.GetRespawnText(npcID)
    if not ns.IsActive() or ns.db.respawnEnabled == false then return end
    return GetReferenceRespawnText(npcID)
end
