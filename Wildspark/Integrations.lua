-- WildSpark : hooks for other UI addons.
-- LibDataBroker launchers let Naowh Forever show WildSpark and its modules in the Top Bar
-- and in the minimap button flyout, and let EllesmereUI DataBars show them as broker blocks.
-- EllesmereUI also gets a WildSpark section in its options panel (EllesmereUI plugin API).
-- Everything here is optional: WildSpark works the same without either addon.

local _, ns = ...

local ICONS = "Interface\\AddOns\\WildSpark\\Media\\Icons\\"
local TENT_ICON = "Interface\\AddOns\\WildSpark\\WildFireKitEmbedded\\media\\tent_closed_48"
local PLUGIN_ID = "WildSpark"

local function LDB()
    local ok, lib = pcall(LibStub, "LibDataBroker-1.1", true)
    if ok and type(lib) == "table" then return lib end
    return nil
end

local function OpenPage(key)
    if type(ns.OpenModulePage) == "function" then pcall(ns.OpenModulePage, key) end
end

local function ToggleMenu()
    if type(ns.ToggleMenu) == "function" then pcall(ns.ToggleMenu) end
end

-- State and switches of WildSpark and each module. Safe when a module is not loaded.
local function WildSparkOn()
    return ns.db ~= nil and ns.db.enabled ~= false
end
local function SetWildSpark(on)
    if ns.db and type(ns.SetOption) == "function" then ns.SetOption("enabled", on and true or false) end
end

local function TargetOn()
    local m = ns.WildTarget
    return (m and m.IsEnabled and m.IsEnabled()) and true or false
end
local function SetTarget(on)
    local m = ns.WildTarget
    if m and m.SetEnabled then m.SetEnabled(on and true or false) end
end

local function LayersOn()
    local m = ns.WildLayers
    return (m and m.IsEnabled and m.IsEnabled()) and true or false
end
local function SetLayers(on)
    local m = ns.WildLayers
    if m and m.SetEnabled then m.SetEnabled(on and true or false) end
end

local function GroupsOn()
    local m = ns.WildGroups
    return (m and m.IsEnabled and m.IsEnabled()) and true or false
end
local function SetGroups(on)
    local m = ns.WildGroups
    if m and m.SetEnabled then m.SetEnabled(on and true or false) end
end

local function InfoOn()
    local m = ns.WildInfo
    return (m and m.IsEnabled and m.IsEnabled()) and true or false
end
local function SetInfo(on)
    local m = ns.WildInfo
    if m and m.SetEnabled then m.SetEnabled(on and true or false) end
end

local function BuffsOn()
    local m = _G.WildBuffs
    return (m and m.IsEnabled and m.IsEnabled()) and true or false
end
local function SetBuffs(on)
    local m = _G.WildBuffs
    if m and m.SetEnabled then m.SetEnabled(on and true or false) end
end

local function FireOn()
    local k = ns.kit
    return (k and k.IsEnabled and k:IsEnabled()) and true or false
end
local function SetFire(on)
    local k = ns.kit
    if k and k.SetEnabled then k:SetEnabled(on and true or false) end
end

local function RollsOn()
    local m = ns.WildLootRolls
    return (m and m.IsEnabled and m.IsEnabled()) and true or false
end
local function SetRolls(on)
    local m = ns.WildLootRolls
    if m and m.SetEnabled then m.SetEnabled(on and true or false) end
end

---------------------------------------------------------------------------
-- LibDataBroker launchers: Naowh Forever Top Bar, Naowh minimap flyout,
-- EllesmereUI DataBars broker blocks and other broker displays
---------------------------------------------------------------------------

local function LauncherClick(openFn, toggleFn)
    return function(_, button)
        if button == "RightButton" then
            pcall(toggleFn)
        else
            pcall(openFn)
        end
    end
end

local function LauncherTooltip(title, stateFn, leftText, rightText)
    return function(tip)
        if not tip then return end
        tip:AddLine(title, 1, 0.82, 0.25)
        tip:AddLine(stateFn() and "Enabled" or "Disabled", 0.75, 0.75, 0.73)
        tip:AddLine(leftText, 1, 1, 1)
        tip:AddLine(rightText, 1, 1, 1)
    end
end

local function EnsureLauncher(name, label, icon, openFn, toggleFn, stateFn, leftText, rightText)
    local ldb = LDB()
    if not ldb then return nil end
    local existing = ldb:GetDataObjectByName(name)
    if existing then return existing end
    local ok, obj = pcall(ldb.NewDataObject, ldb, name, {
        type = "launcher",
        label = label,
        icon = icon,
    })
    if not ok or not obj then return nil end
    obj.OnClick = LauncherClick(openFn, toggleFn)
    obj.OnTooltipShow = LauncherTooltip(label, stateFn, leftText, rightText)
    return obj
end

local function OpenFireSettings()
    local k = ns.kit
    if k and k.OpenSettings then k:OpenSettings() end
end

local function RegisterLaunchers()
    EnsureLauncher("WildSpark", "WildSpark", ICONS .. "WildSpark",
        ToggleMenu, function() SetWildSpark(not WildSparkOn()) end, WildSparkOn,
        "Left-click: open settings", "Right-click: turn WildSpark on or off")
    EnsureLauncher("WildTarget", "WildTarget", ICONS .. "WildTarget",
        function() OpenPage("target") end, function() SetTarget(not TargetOn()) end, TargetOn,
        "Left-click: open WildTarget settings", "Right-click: turn WildTarget on or off")
    EnsureLauncher("WildLayers", "WildLayers", ICONS .. "WildLayers",
        function()
            if type(_G.WildLayers_Toggle) == "function" then _G.WildLayers_Toggle() else OpenPage("layers") end
        end,
        function() SetLayers(not LayersOn()) end, LayersOn,
        "Left-click: show or hide WildLayers", "Right-click: turn WildLayers on or off")
    EnsureLauncher("WildGroups", "WildGroups", ICONS .. "WildGroups",
        function() OpenPage("groups") end, function() SetGroups(not GroupsOn()) end, GroupsOn,
        "Left-click: open WildGroups settings", "Right-click: turn WildGroups on or off")
    EnsureLauncher("WildInfo", "WildInfo", ICONS .. "WildInfo",
        function() OpenPage("info") end, function() SetInfo(not InfoOn()) end, InfoOn,
        "Left-click: open WildInfo settings", "Right-click: turn WildInfo on or off")
    EnsureLauncher("WildBuffs", "WildBuffs", ICONS .. "WildBuffs",
        function() OpenPage("buffs") end, function() SetBuffs(not BuffsOn()) end, BuffsOn,
        "Left-click: open WildBuffs settings", "Right-click: turn WildBuffs on or off")
    EnsureLauncher("WildRolls", "WildRolls", ICONS .. "WildRolls",
        function() OpenPage("lootrolls") end, function() SetRolls(not RollsOn()) end, RollsOn,
        "Left-click: open WildRolls settings", "Right-click: turn WildRolls on or off")
    -- WildFire uses the launcher made by its own kit when that one exists.
    local fireName = (ns.kit and ns.kit.prefix) or "CampingKit"
    EnsureLauncher(fireName, "WildFire", TENT_ICON,
        OpenFireSettings, function() SetFire(not FireOn()) end, FireOn,
        "Left-click: open WildFire settings", "Right-click: turn WildFire on or off")
end

---------------------------------------------------------------------------
-- EllesmereUI plugin: WildSpark section in the EllesmereUI options panel
---------------------------------------------------------------------------

local pluginAttempted = false

local function ToggleControl(text, get, set, tip)
    return { text = text, get = get, set = set, tip = tip, toggle = true }
end

local function ButtonControl(text, run)
    return { text = text, run = run }
end

local function CreateEUIPlugin()
    local function BuildModule(key, title, description, section, controls)
        local spec = {
            key = key,
            title = title,
            description = description,
            pages = { "Settings" },
        }
        spec.buildPage = function(_, parent, yOffset)
            local E = _G.EllesmereUI
            local W = E and E.Widgets
            if not W then return 0 end
            local y = yOffset or 0
            local _, h
            _, h = W:SectionHeader(parent, section, y)
            y = y - (h or 0)
            for i = 1, #controls do
                local c = controls[i]
                if c.toggle then
                    _, h = W:Toggle(parent, c.text, y, c.get, c.set, c.tip)
                elseif c.run then
                    _, h = W:Button(parent, c.text, y, c.run)
                end
                y = y - (h or 0)
            end
            return math.abs(y)
        end
        return spec
    end

    local function InfoTooltipOn()
        local m = ns.WildInfo
        return (m and m.IsTooltipEnabled and m.IsTooltipEnabled()) and true or false
    end
    local function InfoRankingsOn()
        local m = ns.WildInfo
        return (m and m.GetRankingsEnabled and m.GetRankingsEnabled()) and true or false
    end
    local function InfoCastersOn()
        local m = ns.WildInfo
        return (m and m.GetBuffCastersEnabled and m.GetBuffCastersEnabled()) and true or false
    end

    local general = BuildModule("General", "WildSpark",
        "Glow for nodes, minimap nodes and all WildSpark modules.", "WILDSPARK", {
            ToggleControl("Enable WildSpark", WildSparkOn, SetWildSpark),
            ToggleControl("Show minimap button",
                function() return not (ns.db and ns.db.minimap and ns.db.minimap.hide) end,
                function(v)
                    if type(ns.ShowMinimapButton) == "function" then ns.ShowMinimapButton(v and true or false) end
                end),
            ToggleControl("Show glow preview",
                function() return (ns.IsPreviewing and ns.IsPreviewing()) and true or false end,
                function(v)
                    if v then
                        if type(ns.StartPreview) == "function" then ns.StartPreview() end
                    elseif type(ns.StopPreview) == "function" then ns.StopPreview() end
                end),
            ButtonControl("Open WildSpark settings", function() OpenPage("look") end),
        })

    local target = BuildModule("WildTarget", "WildTarget",
        "Boss box with target marks, minimap target and focus.", "WILDTARGET", {
            ToggleControl("Enable WildTarget", TargetOn, SetTarget),
            ButtonControl("Open WildTarget page", function() OpenPage("target") end),
        })

    local layers = BuildModule("WildLayers", "WildLayers",
        "Layer swapping, hosting and the WildLayers box.", "WILDLAYERS", {
            ToggleControl("Enable WildLayers", LayersOn, SetLayers),
            ButtonControl("Open WildLayers page", function() OpenPage("layers") end),
            ButtonControl("Open WildLayers options", function()
                local m = ns.WildLayers
                if m and m.OpenOptions then m.OpenOptions() end
            end),
        })

    local groups = BuildModule("WildGroups", "WildGroups",
        "Group finder with ratings, notes and raid tools.", "WILDGROUPS", {
            ToggleControl("Enable WildGroups", GroupsOn, SetGroups),
            ButtonControl("Open WildGroups page", function() OpenPage("groups") end),
        })

    local info = BuildModule("WildInfo", "WildInfo",
        "NPC ability tooltips, Warcraft Logs rankings and WildGS GearScore.", "WILDINFO", {
            ToggleControl("Enable WildInfo", InfoOn, SetInfo),
            ToggleControl("Show NPC ability tooltips", InfoTooltipOn, function(v)
                local m = ns.WildInfo
                if m and m.SetTooltipEnabled then m.SetTooltipEnabled(v and true or false) end
            end),
            ToggleControl("Show rankings", InfoRankingsOn, function(v)
                local m = ns.WildInfo
                if m and m.SetRankingsEnabled then m.SetRankingsEnabled(v and true or false) end
            end),
            ToggleControl("Show buff casters", InfoCastersOn, function(v)
                local m = ns.WildInfo
                if m and m.SetBuffCastersEnabled then m.SetBuffCastersEnabled(v and true or false) end
            end),
            ButtonControl("Open WildInfo page", function() OpenPage("info") end),
        })

    local buffs = BuildModule("WildBuffs", "WildBuffs",
        "Class buff buttons and reminders.", "WILDBUFFS", {
            ToggleControl("Enable WildBuffs", BuffsOn, SetBuffs),
            ButtonControl("Open WildBuffs page", function() OpenPage("buffs") end),
        })

    local fire = BuildModule("WildFire", "WildFire",
        "Camping kit with camp sharing, map pins and camp search.", "WILDFIRE", {
            ToggleControl("Enable WildFire", FireOn, SetFire),
            ButtonControl("Open WildFire page", function() OpenPage("camping") end),
        })

    local rolls = BuildModule("WildRolls", "WildRolls",
        "Loot roll frame and loot received alert.", "WILDROLLS", {
            ToggleControl("Enable WildRolls", RollsOn, SetRolls),
            ButtonControl("Open WildRolls page", function() OpenPage("lootrolls") end),
            ButtonControl("Move loot rolls (Edit Mode)", function()
                local m = ns.WildLootRolls
                if m and m.TogglePlacement then m.TogglePlacement() end
            end),
        })

    return {
        label = "WildSpark",
        position = "bottom",
        modules = { general, target, layers, groups, info, buffs, fire, rolls },
    }
end

local function TryRegisterEUI()
    if pluginAttempted then return true end
    local E = _G.EllesmereUI
    if not (type(E) == "table" and type(E.RegisterPlugin) == "function") then return false end
    pluginAttempted = true
    if type(E.IsPluginRegistered) == "function" and E.IsPluginRegistered(PLUGIN_ID) then return true end
    pcall(E.RegisterPlugin, PLUGIN_ID, CreateEUIPlugin())
    return true
end

RegisterLaunchers()

if not TryRegisterEUI() then
    local watcher = CreateFrame("Frame")
    watcher:RegisterEvent("ADDON_LOADED")
    watcher:RegisterEvent("PLAYER_LOGIN")
    watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
    watcher:SetScript("OnEvent", function(self, event, arg1)
        if event == "ADDON_LOADED" and arg1 ~= "EllesmereUI" then return end
        if TryRegisterEUI() then self:UnregisterAllEvents() end
        if event == "PLAYER_ENTERING_WORLD" then self:UnregisterAllEvents() end
    end)
end
