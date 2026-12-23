local _, addonNS = ...
local addon = addonNS.WildInfoAbilities or {}
addonNS.WildInfoAbilities = addon
local L = addon.L
local descriptionKeyBinding = "CLICK WildInfoAbilitiesDescriptionKeyButton:LeftButton"

local state = {
    coreLoaded = false,
    tooltipHookRegistered = false,
    tooltipHookMethod = nil,
    debugEnabled = false,
}

addon.State = state

local function getDatabase()
    return addon.DB() or {}
end

local function reportStatus()
    local database = getDatabase()
    local coreStatus = state.coreLoaded and L["loaded"] or L["not loaded"]
    local tooltipStatus = L[state.tooltipHookMethod or "not registered"]
    local npcDataStatus = state.npcDataCount and string.format(L["%d NPCs loaded"], state.npcDataCount) or L["NPC data not loaded"]
    local descriptionKey = database.descriptionModifier or GetBindingKey(descriptionKeyBinding) or L["not set"]
    DEFAULT_CHAT_FRAME:AddMessage(string.format(
        L["WildInfo abilities: core %s, tooltip callback %s, %s, description key %s, debug %s, %s."],
        coreStatus,
        tooltipStatus,
        npcDataStatus,
        descriptionKey,
        state.debugEnabled and L["on"] or L["off"],
        database.enabled and L["enabled"] or L["disabled"]
    ))
end

SLASH_WILDINFOABILITIES1 = "/wia"
SLASH_WILDINFOABILITIES2 = "/wildinfoabilities"
SLASH_WILDINFOABILITIES3 = "/fna"
SLASH_WILDINFOABILITIES4 = "/forevernpcabilities"
SlashCmdList.WILDINFOABILITIES = function(message)
    local command = string.lower((message or ""):match("^%s*(.-)%s*$"))
    local database = getDatabase()

    if command == "on" then
        database.enabled = true
        DEFAULT_CHAT_FRAME:AddMessage(L["WildInfo abilities enabled."])
    elseif command == "off" then
        database.enabled = false
        DEFAULT_CHAT_FRAME:AddMessage(L["WildInfo abilities disabled."])
    elseif command == "toggle" then
        database.enabled = not database.enabled
        DEFAULT_CHAT_FRAME:AddMessage(database.enabled and L["WildInfo abilities enabled."] or L["WildInfo abilities disabled."])
    elseif command == "debug" then
        state.debugEnabled = not state.debugEnabled
        DEFAULT_CHAT_FRAME:AddMessage(state.debugEnabled and L["WildInfo abilities tooltip debug enabled; hover an NPC."] or L["WildInfo abilities tooltip debug disabled."])
    elseif command == "dungeon" then
        if addon.ToggleDungeonWindow then addon.ToggleDungeonWindow() end
    elseif command == "options" then
        if not addon.OpenOptions or not addon.OpenOptions() then
            DEFAULT_CHAT_FRAME:AddMessage(L["WildInfo abilities options could not be opened."])
        end
    elseif command == "" or command == "status" then
        reportStatus()
    else
        DEFAULT_CHAT_FRAME:AddMessage(L["WildInfo abilities: use /wia status, /wia debug, /wia on, /wia off, /wia toggle, /wia dungeon, or /wia options. Set the description key in the WildInfo tab."])
    end
end
