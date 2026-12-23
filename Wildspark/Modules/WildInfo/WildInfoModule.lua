-- WildInfo: focused mob-tooltip integration for WildSpark.
-- The database records percentage chances. Rare-drop rows are enabled by default.
local _, addonNS = ...
local core = addonNS.WildInfoCore
local module = {}
addonNS.WildInfo = module

local function settings()
    return (core and core.db) or _G.WildInfoCharDB
end

function module.IsEnabled()
    local db = settings()
    return db ~= nil and db.enabled ~= false
end

function module.SetEnabled(enabled)
    local db = settings()
    if not db then return end
    local on = enabled and true or false
    if (db.enabled ~= false) == on then return end
    db.enabled = on
    if addonNS.WildInfoCasterInfo and addonNS.WildInfoCasterInfo.Refresh then
        pcall(addonNS.WildInfoCasterInfo.Refresh)
    end
    if not core then return end
    if not on then
        if core.ReleaseData then core.ReleaseData() end
    elseif core.dataReleased then
        local stream = DEFAULT_CHAT_FRAME
        if stream and stream.AddMessage then
            stream:AddMessage(core.PREFIX .. "Reload the UI (/reload) to turn WildInfo back on.")
        end
    elseif core.Refresh then
        core.Refresh()
    end
end

function module.IsTooltipEnabled()
    local db = settings()
    return module.IsEnabled() and db.tooltip ~= false
end

function module.SetTooltipEnabled(enabled)
    local db = settings()
    if not db then return end
    db.tooltip = enabled and true or false
    if core and core.Refresh then core.Refresh() end
end

function module.GetGatherSourcesEnabled()
    local db = settings()
    return db == nil or db.gatherSources ~= false
end

function module.SetGatherSourcesEnabled(enabled)
    local db = settings()
    if not db then return end
    db.gatherSources = enabled and true or false
end

function module.GetQuestDropsEnabled()
    local db = settings()
    return db == nil or db.showQuestDrops ~= false
end

function module.SetQuestDropsEnabled(enabled)
    local db = settings()
    if not db then return end
    db.showQuestDrops = enabled and true or false
    if core and core.Refresh then core.Refresh() end
end

function module.GetNormalDropsEnabled()
    local db = settings()
    return db == nil or db.showNormalDrops ~= false
end

function module.SetNormalDropsEnabled(enabled)
    local db = settings()
    if not db then return end
    db.showNormalDrops = enabled and true or false
    if core and core.Refresh then core.Refresh() end
end

function module.GetShowRare()
    local db = settings()
    return db and db.showRare ~= false or false
end

function module.SetShowRare(enabled)
    local db = settings()
    if not db then return end
    db.showRare = enabled and true or false
    if core and core.Refresh then core.Refresh() end
end

function module.GetRespawnEnabled()
    local db = settings()
    return db ~= nil and db.respawnEnabled ~= false
end

function module.SetRespawnEnabled(enabled)
    local db = settings()
    if not db then return end
    db.respawnEnabled = enabled and true or false
    if core and core.Refresh then core.Refresh() end
    if addonNS.CampNet then addonNS.CampNet.Apply() end
end

function module.GetBuffCastersEnabled()
    local db = settings()
    return module.IsEnabled() and db ~= nil and db.buffCasters ~= false
end

function module.SetBuffCastersEnabled(enabled)
    local db = settings()
    if not db then return end
    db.buffCasters = enabled and true or false
    if addonNS.WildInfoCasterInfo and addonNS.WildInfoCasterInfo.Refresh then
        pcall(addonNS.WildInfoCasterInfo.Refresh)
    end
end

function module.GetBuffCasterDebuffs()
    local db = settings()
    return db == nil or db.buffCastersDebuffs ~= false
end

function module.SetBuffCasterDebuffs(enabled)
    local db = settings()
    if not db then return end
    db.buffCastersDebuffs = enabled and true or false
    if addonNS.WildInfoCasterInfo and addonNS.WildInfoCasterInfo.Refresh then
        pcall(addonNS.WildInfoCasterInfo.Refresh)
    end
end

function module.GetBuffCasterOthers()
    local db = settings()
    return db ~= nil and db.buffCastersOthers == true
end

function module.SetBuffCasterOthers(enabled)
    local db = settings()
    if not db then return end
    db.buffCastersOthers = enabled and true or false
    if addonNS.WildInfoCasterInfo and addonNS.WildInfoCasterInfo.Refresh then
        pcall(addonNS.WildInfoCasterInfo.Refresh)
    end
end

function module.GetBuffCasterNative()
    local db = settings()
    return db == nil or db.buffCastersNative ~= false
end

function module.SetBuffCasterNative(enabled)
    local db = settings()
    if not db then return end
    db.buffCastersNative = enabled and true or false
    if addonNS.WildInfoCasterInfo and addonNS.WildInfoCasterInfo.Refresh then
        pcall(addonNS.WildInfoCasterInfo.Refresh)
    end
end

function module.GetRankingsEnabled()
    local aotc = addonNS.WildInfoAotc
    return aotc ~= nil and aotc.RankingsEnabled() or false
end

function module.SetRankingsEnabled(enabled)
    local db = settings()
    if not db then return end
    db.rankings = enabled and true or false
    if core and core.Refresh then core.Refresh() end
end

function module.GetAotcEnabled()
    local aotc = addonNS.WildInfoAotc
    return aotc ~= nil and aotc.AotcEnabled() or false
end

function module.SetAotcEnabled(enabled)
    local db = settings()
    if not db then return end
    db.rankingsAotc = enabled and true or false
    if core and core.Refresh then core.Refresh() end
end

function module.GetAotcLineShown(key)
    local aotc = addonNS.WildInfoAotc
    return aotc ~= nil and aotc.LineShown(key) or false
end

function module.SetAotcLineShown(key, enabled)
    local db = settings()
    if not db then return end
    if type(db.aotcShow) ~= "table" then db.aotcShow = {} end
    db.aotcShow[key] = enabled and true or false
    if core and core.Refresh then core.Refresh() end
end

function module.GetAotcRaidNames()
    local aotc = addonNS.WildInfoAotc
    return aotc ~= nil and aotc.RaidNames() or {}
end

function module.GetRankingsDataDate()
    local aotc = addonNS.WildInfoAotc
    return aotc ~= nil and aotc.DataDate() or "unknown"
end

function module.GetWclEnabled()
    local wcl = addonNS.WildInfoWcl
    return wcl ~= nil and wcl.Enabled() or false
end

function module.SetWclEnabled(enabled)
    local db = settings()
    if not db then return end
    db.rankingsWcl = enabled and true or false
    if core and core.Refresh then core.Refresh() end
end

function module.GetWclLineShown(key)
    local wcl = addonNS.WildInfoWcl
    return wcl ~= nil and wcl.LineShown(key) or false
end

function module.SetWclLineShown(key, enabled)
    local db = settings()
    if not db then return end
    if type(db.wclShow) ~= "table" then db.wclShow = {} end
    db.wclShow[key] = enabled and true or false
    if core and core.Refresh then core.Refresh() end
end

function module.GetWclDataDate()
    local wcl = addonNS.WildInfoWcl
    return wcl ~= nil and wcl.DataDate() or "unknown"
end

function module.GetGearScoreOption(key)
    local gs = addonNS.WildGS
    return gs ~= nil and gs.GetOption(key) or nil
end

function module.SetGearScoreOption(key, value)
    local gs = addonNS.WildGS
    if gs then return gs.SetOption(key, value) end
end

function module.BuildGearScorePanel(parent, width, onSizeChanged)
    local gs = addonNS.WildGS
    return gs ~= nil and gs.BuildOptionsPanel ~= nil and gs.BuildOptionsPanel(parent, width, onSizeChanged) or nil
end

function module.GetAbilitiesDataDate()
    local overlay = addonNS.WildInfoAbilitiesOverlay or _G.WildInfoAbilitiesOverlay
    return overlay ~= nil and overlay.dataDate or "unknown"
end

function module.OpenAbilitiesWindow()
    local abilities = addonNS.WildInfoAbilities
    if abilities and abilities.ShowDungeonWindow then
        abilities.ShowDungeonWindow()
        return true
    end
    return false
end

function module.BuildAbilitiesPanel(parent, width, onSizeChanged)
    local abilities = addonNS.WildInfoAbilities
    return abilities ~= nil and abilities.BuildOptionsPanel ~= nil and abilities.BuildOptionsPanel(parent, width, onSizeChanged) or nil
end
