-- Loads the chosen walk-grid part at login, and the /questdb command that chooses it.
--
-- The walk grid ships as three load-on-demand addons, QuestDB_Walk32, QuestDB_Walk16 and
-- QuestDB_Walkfull (the packager moves each Walk/QuestDB_Walk<detail> folder out to its own addon
-- folder). Exactly one is loaded, once, when QuestDB itself has loaded and its saved setting is
-- readable; 32 unless the player chose another. A part cannot be unloaded, so a new choice takes
-- effect on the next /reload. The operator, 2026-11-18: "build all 3, then let the user chose wich
-- one is loaded on the next reload [...] have the 32y one load by default."
local ADDON = ...
local lib = LibStub("LibQuestDB-1.0", true)
if not lib or not lib.SetWalkDetail then return end

-- C_AddOns.LoadAddOn on every client QuestDB ships for (classic_era, classic_anniversary and forever
-- AddOnsDocumentation.lua); the bare global is the older spelling.
local function loadAddOn(name)
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if not load then return false, "NO_LOADER" end
    return load(name)
end

local function say(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffFF8000QuestDB|r: " .. msg)
end

-- Load the chosen part; when it will not load (missing or disabled) and it is not the default, the
-- default instead, so a route map is there whenever one can be. Says so in chat only on failure.
function lib:LoadWalkPart()
    local _, chosen = self:GetWalkDetail()
    local tried = { chosen }
    if chosen ~= self.WALK_DETAIL_DEFAULT then tried[2] = self.WALK_DETAIL_DEFAULT end
    for _, detail in ipairs(tried) do
        local ok, reason = loadAddOn("QuestDB_Walk" .. detail)
        if ok then
            self.walkDetail = detail
            if detail ~= chosen then
                say(("walk map %s did not load, using %s instead."):format(chosen, detail))
            end
            return detail
        end
        self.walkLoadFailure = reason
    end
    say(("no walk map loaded (%s): routes fall back to the road network."):format(tostring(self.walkLoadFailure)))
    return nil
end

local function label(detail)
    return detail == "full" and "full detail" or (detail .. " yd")
end

local function slash(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(%S*)")
    if cmd ~= "walk" then
        say("/questdb walk -- show the walk map detail; /questdb walk 32 | 16 | full -- choose it for the next /reload.")
        return
    end
    local loaded, chosen = lib:GetWalkDetail()
    if arg == "" then
        say(("walk map loaded: %s; next /reload loads: %s. Choices: 32 (smallest), 16, full (largest)."):format(
            loaded and label(loaded) or "none", label(chosen)))
    elseif lib:SetWalkDetail(arg) then
        say(("walk map %s chosen; it loads on the next /reload."):format(label(arg)))
    else
        say("walk map detail must be 32, 16 or full.")
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    if type(QuestDBSettings) ~= "table" then QuestDBSettings = {} end
    -- A lib:SetWalkDetail made before this event (a consumer at its own file load) wrote into a
    -- table of the library's own; carry that choice into the saved variable rather than drop it.
    -- It wins over the saved value because it was made this session.
    local earlier = lib.walkSettings
    if type(earlier) == "table" and earlier ~= QuestDBSettings and earlier.walkDetail ~= nil then
        QuestDBSettings.walkDetail = earlier.walkDetail
    end
    lib.walkSettings = QuestDBSettings
    lib:LoadWalkPart()
end)

SLASH_QUESTDB1 = "/questdb"
SlashCmdList.QUESTDB = slash
