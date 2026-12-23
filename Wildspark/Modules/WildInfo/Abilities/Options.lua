local _, addonNS = ...
local addon = addonNS.WildInfoAbilities or {}
addonNS.WildInfoAbilities = addon
local L = addon.L

function addon.BuildOptionsPanel(parent, width, onSizeChanged)
    width = math.max(440, tonumber(width) or 560)

local descriptionKeyBinding = "CLICK WildInfoAbilitiesDescriptionKeyButton:LeftButton"
local defaultSpellIconSize = 16
local minimumSpellIconSize = 8
local maximumSpellIconSize = 32

local defaultAbilityColors = {
    name = {r = 1, g = 0.82, b = 0},
    description = {r = 1, g = 1, b = 1},
    details = {r = 0.85, g = 0.85, b = 0.85},
    poison = {r = 0.596078, g = 0.870588, b = 0},
    curse = {r = 0.690196, g = 0.196078, b = 0.909804},
    disease = {r = 0.913725, g = 0.447059, b = 0.090196},
    magic = {r = 0, g = 0.482353, b = 0.956863},
    physical = {r = 0.898039, g = 0.011765, b = 0.086275},
}

local previousDefaultAbilityColors = {
    poison = {{r = 0, g = 1, b = 0}},
    curse = {{r = 0.65, g = 0.35, b = 1}},
    disease = {{r = 0.75, g = 0.48, b = 0.24}},
    magic = {
        {r = 0.35, g = 0.65, b = 1},
        {r = 0, g = 0.462745, b = 0.921569},
    },
    physical = {{r = 1, g = 0.25, b = 0.25}},
}

local function migrateDefaultAbilityColors(colors)
    for key, previousColors in pairs(previousDefaultAbilityColors) do
        local color = colors[key]
        if type(color) == "table" then
            for _, previousColor in ipairs(previousColors) do
                if color.r == previousColor.r
                    and color.g == previousColor.g
                    and color.b == previousColor.b
                then
                    local defaultColor = defaultAbilityColors[key]
                    color.r = defaultColor.r
                    color.g = defaultColor.g
                    color.b = defaultColor.b
                    break
                end
            end
        end
    end
end

local function getDatabase()
    return addon.DB() or {}
end

local function getAbilityColor(colorKey)
    local colors = getDatabase().colors
    local defaultColor = defaultAbilityColors[colorKey]
    local color = colors[colorKey]
    if type(color) ~= "table" then
        return defaultColor.r, defaultColor.g, defaultColor.b
    end
    return color.r or defaultColor.r, color.g or defaultColor.g, color.b or defaultColor.b
end

local refreshCurrentTooltip
local refreshTooltipPreview

local updateBorderStylePreviews

local function setAbilityColor(colorKey, r, g, b)
    local colors = getDatabase().colors
    colors[colorKey] = {
        r = r,
        g = g,
        b = b,
    }
    if updateBorderStylePreviews then
        updateBorderStylePreviews()
    end
    refreshCurrentTooltip()
end

local function resetAbilityColors()
    local colors = getDatabase().colors
    for key, defaultColor in pairs(defaultAbilityColors) do
        colors[key] = {
            r = defaultColor.r,
            g = defaultColor.g,
            b = defaultColor.b,
        }
    end
    if updateBorderStylePreviews then
        updateBorderStylePreviews()
    end
    refreshCurrentTooltip()
end

local function getBindingText()
    local modifier = getDatabase().descriptionModifier
    if modifier then
        return modifier
    end

    local key1, key2 = GetBindingKey(descriptionKeyBinding)
    if key1 and key2 then
        return key1 .. L[" or "] .. key2
    end
    return key1 or key2 or L["Not set"]
end

local function updateBindingText(button)
    button:SetText(L["Details key: "] .. getBindingText())
    if refreshTooltipPreview then
        refreshTooltipPreview()
    end
end

local function clearBinding()
    local key1, key2 = GetBindingKey(descriptionKeyBinding)
    if key1 then
        SetBinding(key1)
    end
    if key2 then
        SetBinding(key2)
    end
    SaveBindings(GetCurrentBindingSet())
end

local function saveBinding(key)
    clearBinding()
    if key and not SetBinding(key, descriptionKeyBinding) then
        DEFAULT_CHAT_FRAME:AddMessage(L["WildInfo abilities: could not assign that key."])
        return false
    end
    SaveBindings(GetCurrentBindingSet())
    getDatabase().descriptionModifier = nil
    return true
end

local function saveModifier(modifier)
    clearBinding()
    getDatabase().descriptionModifier = modifier
    return true
end

local contentPanel = CreateFrame("Frame", nil, parent)
contentPanel:SetSize(width, 1370)
local optionsPanel = contentPanel

local sectionSpacing = 20

local function setOptionTooltip(frame, title, text)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0)
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function createCycleControl(name, choices, getValue, setValue, title, text, parent)
    local control = CreateFrame("Frame", name, parent or contentPanel, "SettingsDropdownWithButtonsTemplate")
    control:SetSize(240, 25)
    control:EnableMouse(true)
    setOptionTooltip(control, title, text)

    local dropdown = control.Dropdown
    dropdown:SetWidth(179)
    setOptionTooltip(dropdown, title, text)
    control.PreviousButton = control.DecrementButton
    control.NextButton = control.IncrementButton

    -- Keep the existing wraparound behavior when the native menu updates its steppers.
    function control:SetSteppersEnabled()
        self.DecrementButton:Enable()
        self.IncrementButton:Enable()
    end

    dropdown:SetupMenu(function(_, menu)
        for _, choice in ipairs(choices) do
            menu:CreateRadio(choice.text, function(value)
                return getValue() == value
            end, function(value)
                setValue(value)
            end, choice.value)
        end
    end)

    function control:Refresh()
        dropdown:GenerateMenu()
    end

    local function setupArrow(button, direction)
        setOptionTooltip(button, title, text)
        button:SetScript("OnClick", function()
            local current = getValue()
            local nextIndex = 1
            for index, choice in ipairs(choices) do
                if choice.value == current then
                    nextIndex = (index - 1 + direction) % #choices + 1
                    break
                end
            end
            setValue(choices[nextIndex].value)
            control:Refresh()
        end)
    end

    setupArrow(control.PreviousButton, -1)
    setupArrow(control.NextButton, 1)
    control:SetScript("OnShow", control.Refresh)
    control:Refresh()
    return control
end

local title = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText(L["Ability options"])

local titleUnderline = contentPanel:CreateTexture(nil, "ARTWORK")
titleUnderline:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 12, -8)
titleUnderline:SetHeight(1)
titleUnderline:SetAtlas("Options_HorizontalDivider")

local function setContentWidth(width)
    contentPanel:SetWidth(width)
    titleUnderline:SetWidth(math.max(1, width - 44))
end

setContentWidth(width)

local description = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
description:SetPoint("TOPLEFT", titleUnderline, "BOTTOMLEFT", -12, -12)
description:SetWidth(580)
description:SetJustifyH("LEFT")
-- description:SetText("Set a key to hold while hovering over an NPC to show ability descriptions.")

local languageLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
languageLabel:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -16)
languageLabel:SetText(L["Language"])

StaticPopupDialogs["WILDINFO_ABILITIES_RELOAD_LANGUAGE"] = {
    text = L["The language change will take effect after reloading the UI. Reload now?"],
    button1 = YES,
    button2 = NO,
    OnAccept = function() ReloadUI() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

local languageDropdown = createCycleControl(
    "WildInfoAbilitiesLanguageDropdown",
    {
        {value = "AUTO", text = L["Automatic"]},
        {value = "enUS", text = L["English"]},
        {value = "deDE", text = L["German"]},
    },
    function() return getDatabase().language end,
    function(value)
        getDatabase().language = value
        StaticPopup_Show("WILDINFO_ABILITIES_RELOAD_LANGUAGE")
    end,
    L["Language"],
    L["Choose the addon language. Automatic uses the game client's language. Changes take effect after reloading the UI."]
)
languageDropdown:SetPoint("TOPLEFT", languageLabel, "BOTTOMLEFT", 8, -4)

local tooltipPreviewLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
tooltipPreviewLabel:SetPoint("TOPLEFT", languageLabel, "TOPLEFT", 304, 0)
tooltipPreviewLabel:SetText(L["Tooltip preview"])

local previewSpells = {
    {spellID = 133, label = L["Normal"], texture = "Interface\\Icons\\Spell_Fire_FlameBolt", castInfo = L["In combat"] .. string.format(L[" every %ds"], 8)},
    {spellID = 589, label = L["Magic"], texture = "Interface\\Icons\\Spell_Shadow_ShadowWordPain", castInfo = L["Out of combat"]},
    {spellID = 6546, label = L["Bleed"], texture = "Interface\\Icons\\Ability_Gouge", castInfo = L["In combat"] .. string.format(L[" every %d-%ds"], 12, 15)},
    {spellID = 3427, label = L["Disease"], texture = "Interface\\Icons\\Spell_Nature_NullifyDisease", castInfo = L["On pull"]},
    {spellID = 14868, label = L["Curse"], texture = "Interface\\Icons\\Spell_Shadow_CurseOfSargeras", castInfo = L["When target casts"]},
    {spellID = 744, label = L["Poison"], texture = "Interface\\Icons\\Ability_Poisons", castInfo = L["At low health"] .. string.format(L[" every %ds"], 20)},
}
local selectedPreviewSpell = previewSpells[1]
local previewChoices = {}
for _, spell in ipairs(previewSpells) do
    previewChoices[#previewChoices + 1] = {value = spell, text = spell.label}
end
local previewSpellDropdown = createCycleControl(
    "WildInfoAbilitiesPreviewSpellDropdown",
    previewChoices,
    function() return selectedPreviewSpell end,
    function(value)
        selectedPreviewSpell = value
        refreshTooltipPreview()
    end,
    L["Preview ability"],
    L["Choose the type of ability shown in the tooltip preview."]
)
previewSpellDropdown:SetPoint("TOPLEFT", tooltipPreviewLabel, "BOTTOMLEFT", 8, -4)

local previewKeyCheck = CreateFrame("CheckButton", nil, contentPanel, "InterfaceOptionsCheckButtonTemplate")
previewKeyCheck:SetPoint("TOPLEFT", previewSpellDropdown, "BOTTOMLEFT", -12, -4)
previewKeyCheck.Text:SetText(L["Preview description"])
previewKeyCheck.Text:SetTextColor(1, 1, 1)
setOptionTooltip(previewKeyCheck, L["Preview description"], L["Show the preview as if the description key were active."])

local tooltipPreview = CreateFrame("GameTooltip", "WildInfoAbilitiesOptionsPreview", contentPanel, "GameTooltipTemplate")
tooltipPreview:SetOwner(contentPanel, "ANCHOR_NONE")
tooltipPreview:ClearAllPoints()
tooltipPreview:SetPoint("TOPLEFT", previewKeyCheck, "BOTTOMLEFT", 4, -6)
tooltipPreview:SetWidth(240)

refreshTooltipPreview = function()
    if not optionsPanel:IsVisible() then
        return
    end
    tooltipPreview:SetOwner(contentPanel, "ANCHOR_NONE")
    tooltipPreview:ClearAllPoints()
    tooltipPreview:SetPoint("TOPLEFT", previewKeyCheck, "BOTTOMLEFT", 4, -6)
    addon.RenderTooltipPreview(tooltipPreview, not not previewKeyCheck:GetChecked(), selectedPreviewSpell)
end
previewKeyCheck:SetScript("OnClick", refreshTooltipPreview)

refreshCurrentTooltip = function()
    refreshTooltipPreview()
    if GameTooltip:IsShown() then
        local _, unit = GameTooltip:GetUnit()
        if not (type(issecretvalue) == "function" and issecretvalue(unit)) and unit then
            local exists = UnitExists(unit)
            if not (type(issecretvalue) == "function" and issecretvalue(exists)) and exists then
                GameTooltip:SetUnit(unit)
            end
        end
    end
end

local creatureHeader = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
creatureHeader:SetPoint("TOPLEFT", tooltipPreview, "BOTTOMLEFT", 0, -24)
creatureHeader:SetText(L["Creature details"])

local detailsShowLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
detailsShowLabel:SetPoint("TOPLEFT", creatureHeader, "BOTTOMLEFT", 0, -14)
detailsShowLabel:SetText(L["Details Show"])

local detailsShowDropdown = createCycleControl(
    "WildInfoAbilitiesDetailsShowDropdown",
    {
        {value = "IN_TOOLTIP", text = L["In the Tooltip"]},
        {value = "BESIDE_IT", text = L["Beside It"]},
    },
    function() return getDatabase().detailsShow end,
    function(value)
        getDatabase().detailsShow = value
        refreshCurrentTooltip()
    end,
    L["Details Show"],
    L["Show ability details inside the unit tooltip or in a separate tooltip beside it."]
)
detailsShowDropdown:SetPoint("TOPLEFT", detailsShowLabel, "BOTTOMLEFT", 8, -4)

local creatureOptionChecks = {}
local creatureOptionDefs = {
    {
        key = "showArmor",
        label = L["Armor and Damage Reduction"],
        tooltip = L["Show the NPC's armor and damage reduction against your level."],
    },
    {
        key = "showImmunities",
        label = L["Immunities and Resistances"],
        tooltip = L["Show school and mechanic immunities plus resistances when known."],
    },
    {
        key = "showPetFamily",
        label = L["Pet Family"],
        tooltip = L["Show hunter pet family, tameability and attack speed for beasts."],
    },
    {
        key = "higherRankAlert",
        label = L["Higher Rank Alert"],
        tooltip = L["Alert hunters when a tameable beast teaches a higher rank than the current pet knows."],
    },
    {
        key = "alsoInInstances",
        label = L["Also in Instances"],
        tooltip = L["Show creature details in dungeon and raid tooltips too. Turn off to hide them inside instances."],
    },
    {
        key = "keyHint",
        label = L["Key Hint"],
        tooltip = L["Show the details key hint under ability lists."],
    },
}

local function refreshCreatureOptionChecks()
    local database = getDatabase()
    for _, entry in ipairs(creatureOptionChecks) do
        entry.check:SetChecked(database[entry.key] ~= false)
    end
end

local previousCreatureCheck = detailsShowDropdown
for index, option in ipairs(creatureOptionDefs) do
    local optionKey = option.key
    local checkbox = CreateFrame("CheckButton", nil, contentPanel, "InterfaceOptionsCheckButtonTemplate")
    checkbox:SetPoint("TOPLEFT", previousCreatureCheck, "BOTTOMLEFT", index == 1 and -8 or 0, -8)
    checkbox.Text:SetText(option.label)
    checkbox.Text:SetTextColor(1, 1, 1)
    setOptionTooltip(checkbox, option.label, option.tooltip)
    checkbox:SetScript("OnShow", function(self)
        self:SetChecked(getDatabase()[optionKey] ~= false)
    end)
    checkbox:SetScript("OnClick", function(self)
        getDatabase()[optionKey] = self:GetChecked()
        refreshCurrentTooltip()
    end)
    creatureOptionChecks[#creatureOptionChecks + 1] = {key = optionKey, check = checkbox}
    previousCreatureCheck = checkbox
end

local resetCreatureOptionsButton = CreateFrame("Button", nil, contentPanel, "UIPanelButtonTemplate")
resetCreatureOptionsButton:SetSize(210, 24)
resetCreatureOptionsButton:SetPoint("TOPLEFT", previousCreatureCheck, "BOTTOMLEFT", 0, -12)
resetCreatureOptionsButton:SetText(L["Reset creature options"])
setOptionTooltip(resetCreatureOptionsButton, L["Reset creature options"], L["Restore the default creature detail options."])
resetCreatureOptionsButton:SetScript("OnClick", function()
    local database = getDatabase()
    database.showArmor = true
    database.showImmunities = true
    database.showPetFamily = true
    database.higherRankAlert = true
    database.alsoInInstances = true
    database.keyHint = true
    database.detailsShow = "IN_TOOLTIP"
    refreshCreatureOptionChecks()
    detailsShowDropdown:Refresh()
    refreshCurrentTooltip()
end)

local unitTypesLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
unitTypesLabel:SetPoint("TOPLEFT", languageDropdown, "BOTTOMLEFT", -8, -sectionSpacing)
unitTypesLabel:SetText(L["Show abilities for"])

local enemyUnitsCheck = CreateFrame("CheckButton", nil, contentPanel, "InterfaceOptionsCheckButtonTemplate")
enemyUnitsCheck:SetPoint("TOPLEFT", unitTypesLabel, "BOTTOMLEFT", -4, -4)
enemyUnitsCheck.Text:SetText(L["Enemy units"])
enemyUnitsCheck.Text:SetTextColor(1, 1, 1)
setOptionTooltip(enemyUnitsCheck, L["Enemy units"], L["Show known abilities for hostile NPCs."])
enemyUnitsCheck:SetScript("OnShow", function(self)
    self:SetChecked(getDatabase().showEnemyUnits)
end)
enemyUnitsCheck:SetScript("OnClick", function(self)
    getDatabase().showEnemyUnits = self:GetChecked()
    refreshCurrentTooltip()
end)

local friendlyUnitsCheck = CreateFrame("CheckButton", nil, contentPanel, "InterfaceOptionsCheckButtonTemplate")
friendlyUnitsCheck:SetPoint("TOPLEFT", enemyUnitsCheck, "BOTTOMLEFT", 0, -4)
friendlyUnitsCheck.Text:SetText(L["Friendly units"])
friendlyUnitsCheck.Text:SetTextColor(1, 1, 1)
setOptionTooltip(friendlyUnitsCheck, L["Friendly units"], L["Show known abilities for friendly NPCs."])
friendlyUnitsCheck:SetScript("OnShow", function(self)
    self:SetChecked(getDatabase().showFriendlyUnits)
end)
friendlyUnitsCheck:SetScript("OnClick", function(self)
    getDatabase().showFriendlyUnits = self:GetChecked()
    refreshCurrentTooltip()
end)

local neutralUnitsCheck = CreateFrame("CheckButton", nil, contentPanel, "InterfaceOptionsCheckButtonTemplate")
neutralUnitsCheck:SetPoint("TOPLEFT", friendlyUnitsCheck, "BOTTOMLEFT", 0, -4)
neutralUnitsCheck.Text:SetText(L["Neutral units"])
neutralUnitsCheck.Text:SetTextColor(1, 1, 1)
setOptionTooltip(neutralUnitsCheck, L["Neutral units"], L["Show known abilities for neutral NPCs."])
neutralUnitsCheck:SetScript("OnShow", function(self)
    self:SetChecked(getDatabase().showNeutralUnits)
end)
neutralUnitsCheck:SetScript("OnClick", function(self)
    getDatabase().showNeutralUnits = self:GetChecked()
    refreshCurrentTooltip()
end)

local hotkeyModeLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
hotkeyModeLabel:SetPoint("TOPLEFT", neutralUnitsCheck, "BOTTOMLEFT", 4, -sectionSpacing)
hotkeyModeLabel:SetText(L["Hotkey mode"])

local hotkeyModeDropdown = createCycleControl(
    "WildInfoAbilitiesHotkeyModeDropdown",
    {
        {value = "HOLD", text = L["Hold"]},
        {value = "TOGGLE", text = L["Toggle"]},
    },
    function() return getDatabase().hotkeyMode end,
    function(value)
        getDatabase().hotkeyMode = value
        if addon.SetHotkeyMode then
            addon.SetHotkeyMode(value)
        end
    end,
    L["Hotkey mode"],
    L["Hold mode shows descriptions only while the key is held. Toggle mode switches descriptions on or off each time the key is pressed."]
)
hotkeyModeDropdown:SetPoint("TOPLEFT", hotkeyModeLabel, "BOTTOMLEFT", 8, -4)

local bindingButton = CreateFrame("Button", nil, contentPanel, "UIMenuButtonStretchTemplate")
bindingButton:SetSize(hotkeyModeDropdown:GetWidth() + 16, 24)
bindingButton:SetPoint("TOPLEFT", hotkeyModeDropdown, "BOTTOMLEFT", -8, -8)
bindingButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
setOptionTooltip(bindingButton, L["Details key"], L["Choose the key used to show ability details, or right-click to clear the binding."])
bindingButton:HookScript("OnShow", function(self)
    updateBindingText(self)
end)
bindingButton:SetScript("OnClick", function(self, mouseButton)
    if mouseButton == "RightButton" then
        saveModifier(nil)
        updateBindingText(self)
        return
    end

    self:EnableKeyboard(true)
    self:SetPropagateKeyboardInput(false)
    self:SetText(L["Press a key (Esc to cancel)"])
    self:SetScript("OnKeyDown", function(button, key)
        button:SetPropagateKeyboardInput(false)
        if key == "ESCAPE" then
            button:SetScript("OnKeyDown", nil)
            button:EnableKeyboard(false)
            updateBindingText(button)
            return
        end

        local modifierKeys = {
            LSHIFT = "SHIFT",
            RSHIFT = "SHIFT",
            LCTRL = "CTRL",
            RCTRL = "CTRL",
            LALT = "ALT",
            RALT = "ALT",
        }
        local modifier = modifierKeys[key]
        if modifier then
            button:SetScript("OnKeyDown", nil)
            button:EnableKeyboard(false)
            saveModifier(modifier)
            DEFAULT_CHAT_FRAME:AddMessage(string.format(L["WildInfo abilities description key set to %s."], modifier))
            updateBindingText(button)
            return
        end

        local modifiers = {}
        if IsControlKeyDown() then
            modifiers[#modifiers + 1] = "CTRL"
        end
        if IsAltKeyDown() then
            modifiers[#modifiers + 1] = "ALT"
        end
        if IsShiftKeyDown() then
            modifiers[#modifiers + 1] = "SHIFT"
        end
        modifiers[#modifiers + 1] = key
        local binding = table.concat(modifiers, "-")

        button:SetScript("OnKeyDown", nil)
        button:EnableKeyboard(false)
        if saveBinding(binding) then
            DEFAULT_CHAT_FRAME:AddMessage(string.format(L["WildInfo abilities description key set to %s."], binding))
        end
        updateBindingText(button)
    end)
end)

local bindingHelp = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
bindingHelp:SetPoint("TOPLEFT", bindingButton, "BOTTOMLEFT", 0, -8)
bindingHelp:SetWidth(580)
bindingHelp:SetJustifyH("LEFT")
bindingHelp:SetText(L["Click to assign a key, key combination, or modifier by itself. Right-click to clear it."])

local sortLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
sortLabel:SetPoint("TOPLEFT", bindingHelp, "BOTTOMLEFT", 0, -sectionSpacing)
sortLabel:SetText(L["Ability order"])

local sortDropdown = createCycleControl(
    "WildInfoAbilitiesSortDropdown",
    {
        {value = "DEFAULT", text = L["Default"]},
        {value = "ALPHABETICAL", text = L["Alphabetical"]},
        {value = "ID", text = L["ID"]},
    },
    function() return getDatabase().abilitySortOrder end,
    function(value)
        getDatabase().abilitySortOrder = value
        refreshCurrentTooltip()
    end,
    L["Ability order"],
    L["Sort known and observed abilities separately by their default order, name, or spell ID."]
)
sortDropdown:SetPoint("TOPLEFT", sortLabel, "BOTTOMLEFT", 8, -4)

local detailsLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
detailsLabel:SetPoint("TOPLEFT", sortDropdown, "BOTTOMLEFT", -8, -sectionSpacing)
detailsLabel:SetText(L["Ability details"])

local detailDisplayDropdown = createCycleControl(
    "WildInfoAbilitiesDetailDisplayDropdown",
    {
        {value = "ALWAYS", text = L["Always"]},
        {value = "KEY", text = L["While key is active"]},
    },
    function() return getDatabase().detailDisplayMode end,
    function(value)
        getDatabase().detailDisplayMode = value
        refreshCurrentTooltip()
    end,
    L["Ability detail display"],
    L["Choose whether enabled ability details are always shown or shown while the description key is active. Uncheck all details to hide them."]
)
detailDisplayDropdown:SetPoint("TOPLEFT", detailsLabel, "BOTTOMLEFT", 8, -4)

local detailLayoutDropdown = createCycleControl(
    "WildInfoAbilitiesDetailLayoutDropdown",
    {
        {value = "UNDER", text = L["Under name"]},
        {value = "INLINE", text = L["Inline"]},
    },
    function() return getDatabase().detailLayout end,
    function(value)
        getDatabase().detailLayout = value
        refreshCurrentTooltip()
    end,
    L["Ability detail layout"],
    L["Choose whether range, cast time, and spell school appear on the ability name line or underneath it."]
)
detailLayoutDropdown:SetPoint("TOPLEFT", detailDisplayDropdown, "BOTTOMLEFT", 0, -4)

local detailOptions = {
    {key = "range", label = L["Show Range"]},
    {key = "castTime", label = L["Show Cast time"]},
    {key = "spellSchool", label = L["Show Spell school"]},
    {key = "dispelType", label = L["Show Dispel type"]},
    {key = "cooldown", label = L["Show Cooldown"]},
    {key = "cost", label = L["Show Resource cost"]},
    {key = "castInfo", label = L["Show Cast condition"]},
}

for index, option in ipairs(detailOptions) do
    local optionKey = option.key
    local checkbox = CreateFrame("CheckButton", nil, contentPanel, "InterfaceOptionsCheckButtonTemplate")
    checkbox:SetPoint("TOPLEFT", detailLayoutDropdown, "BOTTOMLEFT", -8, -4 - (index - 1) * 28)
    checkbox.Text:SetText(option.label)
    checkbox.Text:SetTextColor(1, 1, 1)
    local detailTooltips = {
        range = {L["Show Range"], L["Include the ability's range in its tooltip when range details are enabled."]},
        castTime = {L["Show Cast time"], L["Include the ability's cast time in its tooltip when cast-time details are enabled."]},
        spellSchool = {L["Show Spell school"], L["Include the ability's spell school in its tooltip when spell-school details are enabled."]},
        dispelType = {L["Show Dispel type"], L["Include the ability's dispel type, such as Magic, Poison, Curse, or Disease."]},
        cooldown = {L["Show Cooldown"], L["Include the ability's Wago cooldown when available."]},
        cost = {L["Show Resource cost"], L["Include the ability's resource cost when available."]},
        castInfo = {L["Show Cast condition"], L["Include ForeverDB cast conditions and repeat timers when available."]},
    }
    setOptionTooltip(checkbox, detailTooltips[optionKey][1], detailTooltips[optionKey][2])
    checkbox:SetScript("OnShow", function(self)
        self:SetChecked(getDatabase().details[optionKey])
    end)
    checkbox:SetScript("OnClick", function(self)
        getDatabase().details[optionKey] = self:GetChecked()
        refreshCurrentTooltip()
    end)
end

local alwaysShowDescriptionsCheck = CreateFrame("CheckButton", nil, contentPanel, "InterfaceOptionsCheckButtonTemplate")
alwaysShowDescriptionsCheck:SetPoint("TOPLEFT", detailLayoutDropdown, "BOTTOMLEFT", -8, -4 - #detailOptions * 28)
alwaysShowDescriptionsCheck.Text:SetText(L["Always show ability descriptions"])
alwaysShowDescriptionsCheck.Text:SetTextColor(1, 1, 1)
setOptionTooltip(alwaysShowDescriptionsCheck, L["Always show ability descriptions"], L["Show available ability descriptions without holding the description key."])
alwaysShowDescriptionsCheck:SetScript("OnShow", function(self)
    self:SetChecked(getDatabase().alwaysShowDescriptions)
end)
alwaysShowDescriptionsCheck:SetScript("OnClick", function(self)
    getDatabase().alwaysShowDescriptions = self:GetChecked()
    refreshCurrentTooltip()
end)

local appearanceOptions = {
    {
        key = "colorAbilityNames",
        label = L["Color ability names by dispel type"],
        tooltip = L["Use the poison, curse, disease, magic, and bleed colors for ability names."],
    },
}

local lastAppearanceCheck = alwaysShowDescriptionsCheck
for index, option in ipairs(appearanceOptions) do
    local optionKey = option.key
    local checkbox = CreateFrame("CheckButton", nil, contentPanel, "InterfaceOptionsCheckButtonTemplate")
    checkbox:SetPoint("TOPLEFT", alwaysShowDescriptionsCheck, "BOTTOMLEFT", 0, -4 - (index - 1) * 28)
    checkbox.Text:SetText(option.label)
    checkbox.Text:SetTextColor(1, 1, 1)
    setOptionTooltip(checkbox, option.label, option.tooltip)
    checkbox:SetScript("OnShow", function(self)
        self:SetChecked(getDatabase()[optionKey])
    end)
    checkbox:SetScript("OnClick", function(self)
        getDatabase()[optionKey] = self:GetChecked()
        refreshCurrentTooltip()
    end)
    lastAppearanceCheck = checkbox
end

local hideKnownAbilitiesLineCheck = CreateFrame("CheckButton", nil, contentPanel, "InterfaceOptionsCheckButtonTemplate")
hideKnownAbilitiesLineCheck:SetPoint("TOPLEFT", lastAppearanceCheck, "BOTTOMLEFT", 0, -4)
hideKnownAbilitiesLineCheck.Text:SetText(L["Show the \"Known abilities\" line"])
hideKnownAbilitiesLineCheck.Text:SetTextColor(1, 1, 1)
setOptionTooltip(hideKnownAbilitiesLineCheck, L["Show the \"Known abilities\" line"], L["Show the heading above cataloged abilities in unit tooltips."])
hideKnownAbilitiesLineCheck:SetScript("OnShow", function(self)
    self:SetChecked(not getDatabase().hideKnownAbilitiesLine)
end)
hideKnownAbilitiesLineCheck:SetScript("OnClick", function(self)
    getDatabase().hideKnownAbilitiesLine = not self:GetChecked()
    refreshCurrentTooltip()
end)

local hideAbilityIconsCheck = CreateFrame("CheckButton", nil, contentPanel, "InterfaceOptionsCheckButtonTemplate")
hideAbilityIconsCheck:SetPoint("TOPLEFT", hideKnownAbilitiesLineCheck, "BOTTOMLEFT", 0, -4)
hideAbilityIconsCheck.Text:SetText(L["Show ability icons"])
hideAbilityIconsCheck.Text:SetTextColor(1, 1, 1)
setOptionTooltip(hideAbilityIconsCheck, L["Show ability icons"], L["Show spell icons beside abilities in NPC tooltips."])
hideAbilityIconsCheck:SetScript("OnShow", function(self)
    self:SetChecked(not getDatabase().hideAbilityIcons)
end)
hideAbilityIconsCheck:SetScript("OnClick", function(self)
    getDatabase().hideAbilityIcons = not self:GetChecked()
    refreshCurrentTooltip()
end)
lastAppearanceCheck = hideAbilityIconsCheck

local borderStyleLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
borderStyleLabel:SetPoint("TOPLEFT", lastAppearanceCheck, "BOTTOMLEFT", 0, -sectionSpacing)
borderStyleLabel:SetText(L["Ability icon border texture"])

local borderStyleChoices = {}
for _, value in ipairs(addon.AbilityIconBorderStyleOrder) do
    borderStyleChoices[#borderStyleChoices + 1] = {value = value, text = addon.AbilityIconBorderStyles[value].label}
end
local borderStyleDropdown = createCycleControl(
    "WildInfoAbilitiesBorderStyleDropdown",
    borderStyleChoices,
    function() return getDatabase().abilityIconBorderStyle end,
    function(value)
        getDatabase().abilityIconBorderStyle = value
        updateBorderStylePreviews()
        refreshCurrentTooltip()
    end,
    L["Ability icon border texture"],
    L["Choose the game texture used for ability icon borders, or select None to hide them."]
)
borderStyleDropdown:SetPoint("TOPLEFT", borderStyleLabel, "BOTTOMLEFT", 8, -4)

local borderPreviewLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
borderPreviewLabel:SetPoint("TOPLEFT", borderStyleDropdown, "BOTTOMLEFT", -8, -12)
borderPreviewLabel:SetText(L["Preview (click to select)"])
borderPreviewLabel:SetTextColor(1, 1, 1)

local borderPreviewContainer = CreateFrame("Frame", nil, contentPanel)
borderPreviewContainer:SetPoint("TOPLEFT", borderPreviewLabel, "BOTTOMLEFT", 0, -4)
local borderPreviewColumnCount = 5
local borderPreviewRowHeight = 64
borderPreviewContainer:SetSize(
    400,
    math.ceil(#addon.AbilityIconBorderStyleOrder / borderPreviewColumnCount) * borderPreviewRowHeight + 4
)

local borderPreviewButtons = {}
for index, styleKey in ipairs(addon.AbilityIconBorderStyleOrder) do
    local previewStyleKey = styleKey
    local style = addon.AbilityIconBorderStyles[styleKey]
    local row = math.floor((index - 1) / borderPreviewColumnCount)
    local column = (index - 1) % borderPreviewColumnCount
    local button = CreateFrame("Button", nil, borderPreviewContainer)
    button:SetSize(76, 64)
    button:SetPoint("TOPLEFT", borderPreviewContainer, "TOPLEFT", column * 78, -row * borderPreviewRowHeight)
    local tooltipText = styleKey == "NONE"
        and L["Click to hide ability icon borders."]
        or L["Click to use this border texture."]
    if style.dispelAtlases then
        tooltipText = tooltipText .. L[" In NPC tooltips, it uses the matching dispel frame, or the regular aura frame when no dispel type is known."]
    end
    setOptionTooltip(button, style.label, tooltipText)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("TOPLEFT", button, "TOPLEFT", 0, -2)
    icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    icon:SetTexCoord(4 / 64, 60 / 64, 4 / 64, 60 / 64)

    local glow = button:CreateTexture(nil, "BACKGROUND")
    glow:SetPoint("CENTER", icon, "CENTER")
    glow:SetSize(48, 48)
    glow:SetTexture("Interface\\AddOns\\WildSpark\\Modules\\WildInfo\\Abilities\\SelectionGlow")
    glow:SetVertexColor(1, 0.82, 0, 0.65)

    local border
    if styleKey ~= "NONE" then
        border = button:CreateTexture(nil, "OVERLAY")
        border:SetPoint("CENTER", icon, "CENTER")
        if style.previewAtlas then
            border:SetAtlas(style.previewAtlas)
        elseif style.atlas then
            border:SetAtlas(style.atlas)
        else
            border:SetTexture(style.texture)
        end
        border:SetBlendMode(style.blendMode or "BLEND")
        border:SetSize(24 * style.scale, 24 * style.scale)
    end

    local label = button:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    label:SetPoint("TOP", icon, "BOTTOM", 0, -6)
    label:SetSize(76, 28)
    label:SetJustifyH("CENTER")
    label:SetText(style.label)

    button:SetScript("OnClick", function()
        getDatabase().abilityIconBorderStyle = previewStyleKey
        borderStyleDropdown:Refresh()
        updateBorderStylePreviews()
        refreshCurrentTooltip()
    end)

    borderPreviewButtons[#borderPreviewButtons + 1] = {
        border = border,
        glow = glow,
        label = label,
        styleKey = previewStyleKey,
    }
end

updateBorderStylePreviews = function()
    local r, g, b = getAbilityColor("name")
    local selectedStyle = getDatabase().abilityIconBorderStyle
    for _, preview in ipairs(borderPreviewButtons) do
        local style = addon.AbilityIconBorderStyles[preview.styleKey]
        if preview.styleKey == selectedStyle then
            preview.glow:Show()
        else
            preview.glow:Hide()
        end
        if preview.border then
            if style.tint == false then
                preview.border:SetVertexColor(1, 1, 1)
            else
                preview.border:SetVertexColor(r, g, b)
            end
        end
        preview.label:SetTextColor(
            preview.styleKey == selectedStyle and 1 or 0.85,
            preview.styleKey == selectedStyle and 0.82 or 0.85,
            preview.styleKey == selectedStyle and 0 or 0.85
        )
    end
end
updateBorderStylePreviews()

local colorLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
colorLabel:SetPoint("TOPLEFT", borderPreviewContainer, "BOTTOMLEFT", 0, -sectionSpacing)
colorLabel:SetText(L["Tooltip colors"])

local function updateColorSwatch(button, colorKey)
    local r, g, b = getAbilityColor(colorKey)
    button.colorTexture:SetVertexColor(r, g, b)
end

local colorSwatches = {}
local colorOptions = {
    {key = "name", label = L["Ability name"]},
    {key = "description", label = L["Ability description"]},
    {key = "details", label = L["Ability details"]},
    {key = "poison", label = L["Poison names"]},
    {key = "curse", label = L["Curse names"]},
    {key = "disease", label = L["Disease names"]},
    {key = "magic", label = L["Magic names"]},
    {key = "physical", label = L["Bleed names"]},
}

local function openAbilityColorPicker(colorKey, swatch)
    local r, g, b = getAbilityColor(colorKey)
    local function applyColor()
        local newR, newG, newB = ColorPickerFrame:GetColorRGB()
        setAbilityColor(colorKey, newR, newG, newB)
        updateColorSwatch(swatch, colorKey)
    end
    local function cancelColor(previousValues)
        if previousValues then
            setAbilityColor(colorKey, previousValues.r, previousValues.g, previousValues.b)
            updateColorSwatch(swatch, colorKey)
        end
    end

    if type(ColorPickerFrame.SetupColorPickerAndShow) == "function" then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r,
            g = g,
            b = b,
            hasOpacity = false,
            swatchFunc = applyColor,
            cancelFunc = cancelColor,
        })
    elseif type(ColorPickerFrame.SetColorRGB) == "function" then
        ColorPickerFrame:SetColorRGB(r, g, b)
        ColorPickerFrame.previousValues = {r = r, g = g, b = b}
        ColorPickerFrame.func = applyColor
        ColorPickerFrame.cancelFunc = cancelColor
        ColorPickerFrame:Show()
    else
        DEFAULT_CHAT_FRAME:AddMessage(L["WildInfo abilities: this client does not provide a supported color picker."])
    end
end

local colorColumnWidth = 190
local colorColumnCount = 3
for index, option in ipairs(colorOptions) do
    local label = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    label:SetText(option.label)
    label:SetTextColor(1, 1, 1)
    local row = math.floor((index - 1) / colorColumnCount)
    local column = (index - 1) % colorColumnCount
    label:SetPoint("TOPLEFT", colorLabel, "BOTTOMLEFT", column * colorColumnWidth + 22, -8 - row * 28)

    local swatch = CreateFrame("Button", nil, contentPanel)
    swatch:SetSize(16, 16)
    swatch:SetPoint("RIGHT", label, "LEFT", -6, 0)
    swatch:SetNormalTexture("Interface\\ChatFrame\\ChatFrameColorSwatch")
    swatch:GetNormalTexture():SetDrawLayer("BORDER")
    swatch:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    swatch.colorTexture = swatch:CreateTexture(nil, "ARTWORK")
    swatch.colorTexture:SetSize(10, 10)
    swatch.colorTexture:SetPoint("CENTER")
    swatch.colorTexture:SetTexture("Interface\\Buttons\\WHITE8X8")
    setOptionTooltip(swatch, option.label, string.format(L["Choose the color used for %s text in NPC tooltips."], addon.isGerman and option.label or string.lower(option.label)))
    swatch:SetScript("OnShow", function(self)
        updateColorSwatch(self, option.key)
    end)
    swatch:SetScript("OnClick", function()
        openAbilityColorPicker(option.key, swatch)
    end)
    updateColorSwatch(swatch, option.key)
    colorSwatches[option.key] = swatch
end

local resetColorsButton = CreateFrame("Button", nil, contentPanel, "UIPanelButtonTemplate")
resetColorsButton:SetSize(180, 24)
local colorRowCount = math.ceil(#colorOptions / colorColumnCount)
resetColorsButton:SetPoint("TOPLEFT", colorLabel, "BOTTOMLEFT", 0, -8 - colorRowCount * 28)
resetColorsButton:SetText(L["Reset colors to default"])
setOptionTooltip(resetColorsButton, L["Reset colors to default"], L["Restore the default tooltip text colors."])
resetColorsButton:SetScript("OnClick", function()
    resetAbilityColors()
    for key, swatch in pairs(colorSwatches) do
        updateColorSwatch(swatch, key)
    end
end)

local iconSizeLabel = contentPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
iconSizeLabel:SetPoint("TOPLEFT", resetColorsButton, "BOTTOMLEFT", 0, -sectionSpacing)
iconSizeLabel:SetText(L["Spell icon size"])

local iconSizeSlider = CreateFrame("Frame", "WildInfoAbilitiesIconSizeSlider", contentPanel, "MinimalSliderWithSteppersTemplate")
iconSizeSlider:SetPoint("TOPLEFT", iconSizeLabel, "BOTTOMLEFT", 0, -12)
iconSizeSlider:SetSize(240, 24)
local sliderLabel = MinimalSliderWithSteppersMixin.Label
iconSizeSlider:Init(getDatabase().spellIconSize, minimumSpellIconSize, maximumSpellIconSize,
    maximumSpellIconSize - minimumSpellIconSize, {
        [sliderLabel.Right] = function(value) return string.format("%d px", math.floor(value + 0.5)) end,
        [sliderLabel.Min] = function() return tostring(minimumSpellIconSize) end,
        [sliderLabel.Max] = function() return tostring(maximumSpellIconSize) end,
    })
iconSizeSlider.MinText:ClearAllPoints()
iconSizeSlider.MinText:SetPoint("TOP", iconSizeSlider.Slider, "BOTTOMLEFT", 0, -4)
iconSizeSlider.MaxText:ClearAllPoints()
iconSizeSlider.MaxText:SetPoint("TOP", iconSizeSlider.Slider, "BOTTOMRIGHT", 0, -4)
for _, frame in ipairs({iconSizeSlider.Slider, iconSizeSlider.Back, iconSizeSlider.Forward}) do
    setOptionTooltip(frame, L["Spell icon size"], L["Choose the size of spell icons shown beside abilities in NPC tooltips."])
end
iconSizeSlider:HookScript("OnShow", function(self)
    self:SetValue(getDatabase().spellIconSize)
end)
iconSizeSlider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
    local size = math.floor(value + 0.5)
    getDatabase().spellIconSize = size
    refreshCurrentTooltip()
end)

local resetIconSizeButton = CreateFrame("Button", nil, contentPanel, "UIPanelButtonTemplate")
resetIconSizeButton:SetSize(180, 24)
resetIconSizeButton:SetPoint("TOPLEFT", iconSizeSlider, "BOTTOMLEFT", 0, -24)
resetIconSizeButton:SetText(L["Reset size to default"])
setOptionTooltip(resetIconSizeButton, L["Reset spell icon size"], L["Restore the default spell icon size of 16 pixels."])
resetIconSizeButton:SetScript("OnClick", function()
    iconSizeSlider:SetValue(defaultSpellIconSize)
end)

local instancePanel = CreateFrame("Frame", nil, contentPanel)
instancePanel:SetPoint("TOPLEFT", contentPanel, "TOPLEFT", 0, -1385)
instancePanel:SetSize(width, 430)
instancePanel.name = L["Instance window"]

local instanceTitle = instancePanel:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
instanceTitle:SetPoint("TOPLEFT", 16, -16)
instanceTitle:SetText(L["Instance window"])

local instanceUnderline = instancePanel:CreateTexture(nil, "ARTWORK")
instanceUnderline:SetPoint("TOPLEFT", instanceTitle, "BOTTOMLEFT", 12, -8)
instanceUnderline:SetHeight(1)
instanceUnderline:SetAtlas("Options_HorizontalDivider")
instancePanel:SetScript("OnSizeChanged", function(_, width)
    instanceUnderline:SetWidth(math.max(1, width - 44))
end)

local dungeonLayoutLabel = instancePanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
dungeonLayoutLabel:SetPoint("TOPLEFT", instanceUnderline, "BOTTOMLEFT", -12, -12)
dungeonLayoutLabel:SetText(L["Instance window layout"])

local updateInstancePreview
local dungeonLayoutDropdown = createCycleControl(
    "WildInfoAbilitiesDungeonLayoutDropdown",
    {
        {value = "LIST_COMBINED", text = L["List"]},
        {value = "LIST_PANEL", text = L["List and ability panel"]},
        {value = "CLASSIC", text = L["Single NPC selector"]},
    },
    function() return getDatabase().dungeonLayout end,
    function(value)
        getDatabase().dungeonLayout = value
        updateInstancePreview(true)
        if addon.UpdateDungeonWindowLayout then
            addon.UpdateDungeonWindowLayout()
        end
    end,
    L["Instance window layout"],
    L["Choose how mobs and their abilities are displayed in the instance window."],
    instancePanel
)
dungeonLayoutDropdown:SetPoint("TOPLEFT", dungeonLayoutLabel, "BOTTOMLEFT", 8, -4)

local dungeonOpacityLabel = instancePanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
dungeonOpacityLabel:SetPoint("TOPLEFT", dungeonLayoutDropdown, "BOTTOMLEFT", -8, -sectionSpacing)
dungeonOpacityLabel:SetText(L["Instance window frame opacity"])

local dungeonOpacitySlider = CreateFrame("Frame", "WildInfoAbilitiesDungeonOpacitySlider", instancePanel, "MinimalSliderWithSteppersTemplate")
dungeonOpacitySlider:SetPoint("TOPLEFT", dungeonOpacityLabel, "BOTTOMLEFT", 0, -12)
dungeonOpacitySlider:SetSize(240, 24)
dungeonOpacitySlider:Init(getDatabase().dungeonBackgroundOpacity, 0, 100, 100, {
    [sliderLabel.Right] = function(value) return string.format("%d%%", math.floor(value + 0.5)) end,
    [sliderLabel.Min] = function() return "0%" end,
    [sliderLabel.Max] = function() return "100%" end,
})
dungeonOpacitySlider.MinText:ClearAllPoints()
dungeonOpacitySlider.MinText:SetPoint("TOP", dungeonOpacitySlider.Slider, "BOTTOMLEFT", 0, -4)
dungeonOpacitySlider.MaxText:ClearAllPoints()
dungeonOpacitySlider.MaxText:SetPoint("TOP", dungeonOpacitySlider.Slider, "BOTTOMRIGHT", 0, -4)
for _, frame in ipairs({dungeonOpacitySlider.Slider, dungeonOpacitySlider.Back, dungeonOpacitySlider.Forward}) do
    setOptionTooltip(frame, L["Instance window frame opacity"], L["Set the opacity of the background, border, close button, and scrollbar. Zero hides them."])
end
dungeonOpacitySlider:HookScript("OnShow", function(self)
    self:SetValue(getDatabase().dungeonBackgroundOpacity)
end)
dungeonOpacitySlider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
    getDatabase().dungeonBackgroundOpacity = math.floor(value + 0.5)
    updateInstancePreview()
    if addon.UpdateDungeonWindowAppearance then
        addon.UpdateDungeonWindowAppearance()
    end
end)

local function createInstanceDisplayCheck(name, label, description, setting, anchor, inverted)
    local check = CreateFrame("CheckButton", name, instancePanel, "InterfaceOptionsCheckButtonTemplate")
    check:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    check.Text:SetText(label)
    check.Text:SetTextColor(1, 1, 1)
    setOptionTooltip(check, label, description)
    check:SetScript("OnShow", function(self)
        self:SetChecked((not not getDatabase()[setting]) ~= (inverted == true))
    end)
    check:SetScript("OnClick", function(self)
        getDatabase()[setting] = (not not self:GetChecked()) ~= (inverted == true)
        if setting == "dungeonShowNpcsWithNoAbilities" then
            getDatabase().dungeonShowNpcsWithNoAbilitiesUserChoice = true
        end
        updateInstancePreview(true)
        if addon.UpdateDungeonWindowNpcRows then
            addon.UpdateDungeonWindowNpcRows()
        end
        if setting == "dungeonShowNpcsWithNoAbilities" and addon.RefreshDungeonWindowNpcList then
            addon.RefreshDungeonWindowNpcList()
        end
        if addon.RefreshDungeonWindow then
            addon.RefreshDungeonWindow()
        end
    end)
    return check
end

local showInstancePortraitsCheck = createInstanceDisplayCheck(
    "WildInfoAbilitiesShowInstanceNpcPortraitsCheck",
    L["Show NPC portraits"],
    L["Show available NPC portraits in the instance mob lists."],
    "dungeonShowNpcPortraits",
    dungeonOpacitySlider
)
showInstancePortraitsCheck:ClearAllPoints()
showInstancePortraitsCheck:SetPoint("TOPLEFT", dungeonOpacitySlider, "BOTTOMLEFT", -4, -30)
local showInstanceLevelsCheck = createInstanceDisplayCheck(
    "WildInfoAbilitiesShowInstanceNpcLevelsCheck",
    L["Show NPC levels"],
    L["Show available levels and boss or elite icons in the instance mob lists."],
    "dungeonShowNpcLevels",
    showInstancePortraitsCheck
)
local hideInstanceNpcNameCheck = createInstanceDisplayCheck(
    "WildInfoAbilitiesHideInstanceNpcNameCheck",
    L["Show NPC names in tooltip"],
    L["Show NPC names in tooltip above abilities in the instance window."],
    "dungeonHideNpcName",
    showInstanceLevelsCheck,
    true
)
local hideInstanceKnownCheck = createInstanceDisplayCheck(
    "WildInfoAbilitiesHideInstanceKnownAbilitiesCheck",
    L["Show the \"Known abilities\" line"],
    L["Show the heading above cataloged abilities in the instance window."],
    "dungeonHideKnownAbilitiesLine",
    hideInstanceNpcNameCheck,
    true
)

local showNpcsWithNoAbilitiesCheck = createInstanceDisplayCheck(
    "WildInfoAbilitiesShowNpcsWithNoAbilitiesCheck",
    L["Show NPCs with no abilities"],
    L["Include NPCs for which no cataloged, listed, or learned abilities are available."],
    "dungeonShowNpcsWithNoAbilities",
    hideInstanceKnownCheck
)

local showAbilitiesTooltipFrameCheck = CreateFrame("CheckButton", "WildInfoAbilitiesFramelessAbilitiesCheck", instancePanel, "InterfaceOptionsCheckButtonTemplate")
showAbilitiesTooltipFrameCheck:SetPoint("TOPLEFT", showNpcsWithNoAbilitiesCheck, "BOTTOMLEFT", 0, -4)
showAbilitiesTooltipFrameCheck.Text:SetText(L["Show abilities tooltip frame"])
showAbilitiesTooltipFrameCheck.Text:SetTextColor(1, 1, 1)
setOptionTooltip(showAbilitiesTooltipFrameCheck, L["Show abilities tooltip frame"],
    L["Show the ability tooltip border and background in instance window layouts."])
showAbilitiesTooltipFrameCheck:SetScript("OnShow", function(self)
    self:SetChecked(getDatabase().dungeonShowAbilitiesTooltipFrame)
end)
showAbilitiesTooltipFrameCheck:SetScript("OnClick", function(self)
    getDatabase().dungeonShowAbilitiesTooltipFrame = not not self:GetChecked()
    updateInstancePreview()
    if addon.UpdateDungeonWindowAppearance then
        addon.UpdateDungeonWindowAppearance()
    end
end)
local instancePreviewLabel = instancePanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
instancePreviewLabel:SetPoint("TOPLEFT", dungeonLayoutLabel, "TOPLEFT", 256, 0)
instancePreviewLabel:SetText(L["Instance window preview"])

local instancePreview = CreateFrame("Frame", "WildInfoAbilitiesInstancePreview", instancePanel, "SettingsFrameTemplate")
instancePreview:SetPoint("TOPLEFT", instancePreviewLabel, "BOTTOMLEFT", 0, -12)
instancePreview:SetSize(286, 240)
instancePreview:EnableMouse(false)
instancePreview.ClosePanelButton:EnableMouse(false)
instancePreview.NineSlice.Text:Hide()

local function previewText(parent, text, x, y, font)
    local label = parent:CreateFontString(nil, "ARTWORK", font)
    label:SetPoint("TOPLEFT", x, y)
    label:SetText(text)
    return label
end

local function previewChoice(dropdown, text)
    dropdown:EnableMouse(false)
    dropdown:SetupMenu(function(_, menu)
        menu:CreateRadio(text, function() return true end, function() end)
    end)
    dropdown:GenerateMenu()
end

local function previewScroll(parent, x, y, width, height)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", x, y)
    scroll:SetSize(width, height)
    scroll:EnableMouse(false)
    scroll.ScrollBar:EnableMouse(false)
    scroll.ScrollBar:ClearAllPoints()
    scroll.ScrollBar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, -16)
    scroll.ScrollBar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 36)
    return scroll
end

local function previewAbilityPanel(parent, x, y, width, name)
    local scroll = previewScroll(parent, x, y, width, 140)
    local tooltip = CreateFrame("GameTooltip", name, scroll, "GameTooltipTemplate")
    scroll:SetScrollChild(tooltip)
    tooltip:SetWidth(width)
    return scroll, tooltip
end

local previewRows = {}
local function previewMobs(parent, width, selected, expanded)
    local scroll = previewScroll(parent, 14, -62, width, 140)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(width, 160)
    scroll:SetScrollChild(content)
    previewText(content, L["Bosses"], 0, 0, "GameFontHighlight")
    local function previewMob(npc, isBoss, y)
        local row = addon.CreateInstanceNpcRow(content)
        row:SetPoint("TOPLEFT", 0, y)
        row:SetWidth(width)
        row:EnableMouse(false)
        previewRows[#previewRows + 1] = {row = row, npc = npc, isBoss = isBoss}
        return row
    end
    local row = previewMob({id = 11517, name = "Oggleflint"}, true, -22)
    if selected then row:LockHighlight() end
    local nextMob = previewMob({id = 11519, name = "Bazzalan"}, true, -44)
    local trashHeading = previewText(content, L["Trash mobs"], 0, -82, "GameFontHighlight")
    local trashMob = previewMob({id = 11318, name = "Ragefire Trogg"}, false, -104)
    if not expanded then
        local tooltip = CreateFrame("GameTooltip", "WildInfoAbilitiesInstancePreviewSelectTooltip", content, "GameTooltipTemplate")
        tooltip:EnableMouse(false)
        tooltip:SetClampedToScreen(false)
        tooltip:Hide()
        return scroll, tooltip, function() end
    end
    local tooltip = CreateFrame("GameTooltip", "WildInfoAbilitiesInstancePreviewSelectTooltip", content, "GameTooltipTemplate")
    tooltip:EnableMouse(false)
    tooltip:SetClampedToScreen(false)
    tooltip:SetWidth(width - 8)
    local function reposition()
        local offset = tooltip:GetHeight() + 4
        nextMob:ClearAllPoints()
        nextMob:SetPoint("TOPLEFT", 0, -44 - offset)
        trashHeading:ClearAllPoints()
        trashHeading:SetPoint("TOPLEFT", 0, -82 - offset)
        trashMob:ClearAllPoints()
        trashMob:SetPoint("TOPLEFT", 0, -104 - offset)
        content:SetHeight(math.max(160, 126 + offset))
    end
    return scroll, tooltip, reposition
end

local previewTitle = instancePreview:CreateFontString(nil, "OVERLAY", "GameFontNormal")
previewTitle:SetPoint("TOP", 0, -5)
previewTitle:SetText(L["Instance Abilities"])
local instanceChoice = CreateFrame("DropdownButton", nil, instancePreview, "WowStyle2DropdownTemplate")
instanceChoice:SetPoint("TOPLEFT", 14, -30)
instanceChoice:SetSize(240, 25)
previewChoice(instanceChoice, L["Ragefire Chasm"] .. " (13 - 18)")

instancePreview.classic = CreateFrame("Frame", nil, instancePreview)
instancePreview.classic:SetAllPoints()
local npcChoice = CreateFrame("Frame", nil, instancePreview.classic, "SettingsDropdownWithButtonsTemplate")
npcChoice:SetPoint("TOPLEFT", 14, -62)
npcChoice:SetSize(240, 25)
npcChoice.Dropdown:SetWidth(179)
function npcChoice:SetSteppersEnabled()
    self.DecrementButton:Enable()
    self.IncrementButton:Enable()
end
npcChoice.DecrementButton:EnableMouse(false)
npcChoice.IncrementButton:EnableMouse(false)
previewChoice(npcChoice.Dropdown, "Oggleflint")
local classicScroll, classicTooltip = previewAbilityPanel(
    instancePreview.classic, 14, -96, 250, "WildInfoAbilitiesInstancePreviewClassicTooltip")

instancePreview.listPanel = CreateFrame("Frame", nil, instancePreview)
instancePreview.listPanel:SetAllPoints()
local panelMobScroll = previewMobs(instancePreview.listPanel, 110, true)
local panelScroll, panelTooltip = previewAbilityPanel(
    instancePreview.listPanel, 150, -62, 120, "WildInfoAbilitiesInstancePreviewPanelTooltip")

instancePreview.listTooltip = CreateFrame("Frame", nil, instancePreview)
instancePreview.listTooltip:SetAllPoints()
local tooltipMobScroll = previewMobs(instancePreview.listTooltip, 250)

instancePreview.listSelect = CreateFrame("Frame", nil, instancePreview)
instancePreview.listSelect:SetAllPoints()
local selectMobScroll, selectTooltip, repositionSelectPreview = previewMobs(instancePreview.listSelect, 250, false, false)
local combinedHint = instancePreview.listSelect:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
combinedHint:SetPoint("BOTTOMLEFT", 14, 8)
combinedHint:SetPoint("BOTTOMRIGHT", -16, 8)
combinedHint:SetJustifyH("CENTER")
combinedHint:SetText(L["Right-click: show abilities"])
selectMobScroll:SetPoint("BOTTOMRIGHT", -16, 28)

local previewRenderQueued = false
local function queueInstancePreviewRender()
    if previewRenderQueued or not instancePanel:IsVisible() then
        return
    end
    previewRenderQueued = true
    C_Timer.After(0, function()
        previewRenderQueued = false
        if not instancePanel:IsVisible() then
            return
        end
        local layout = getDatabase().dungeonLayout
        if layout == "LIST_COMBINED" then
            return
        end
        local tooltip, scroll
        if layout == "LIST_PANEL" then
            scroll, tooltip = panelScroll, panelTooltip
        else
            scroll, tooltip = classicScroll, classicTooltip
        end
        tooltip:SetOwner(instancePreview, "ANCHOR_NONE")
        tooltip:SetFrameStrata(scroll:GetFrameStrata())
        tooltip:SetFrameLevel(scroll:GetFrameLevel() + 1)
        tooltip:ClearAllPoints()
        tooltip:SetPoint("TOPLEFT", scroll, "TOPLEFT")
        addon.RenderInstanceNpc(tooltip, {id = 11517, name = "Oggleflint"})
    end)
end
addon.RefreshInstancePreview = queueInstancePreviewRender

updateInstancePreview = function(renderContents)
    local database = getDatabase()
    for _, preview in ipairs(previewRows) do
        addon.UpdateInstanceNpcRow(preview.row, preview.npc, preview.isBoss, database)
    end
    if database.dungeonLayout == "CLASSIC" then instancePreview.classic:Show() else instancePreview.classic:Hide() end
    if database.dungeonLayout == "LIST_PANEL" then instancePreview.listPanel:Show() else instancePreview.listPanel:Hide() end
    instancePreview.listTooltip:Hide()
    if database.dungeonLayout == "LIST_COMBINED" then
        instancePreview.listSelect:Show()
        combinedHint:Show()
    else
        instancePreview.listSelect:Hide()
        combinedHint:Hide()
    end
    local opacity = database.dungeonBackgroundOpacity / 100
    instancePreview.Bg:SetAlpha(opacity)
    instancePreview.NineSlice:SetAlpha(opacity)
    instancePreview.ClosePanelButton:SetAlpha(opacity)
    for _, scroll in ipairs({classicScroll, panelScroll, panelMobScroll, tooltipMobScroll, selectMobScroll}) do
        scroll.ScrollBar:SetAlpha(opacity)
    end
    local abilityFrameAlpha = database.dungeonShowAbilitiesTooltipFrame ~= false and 1 or 0
    classicTooltip.NineSlice:SetAlpha(abilityFrameAlpha)
    panelTooltip.NineSlice:SetAlpha(abilityFrameAlpha)
    if selectTooltip and selectTooltip.NineSlice then
        selectTooltip.NineSlice:SetAlpha(abilityFrameAlpha)
    end
    if renderContents then
        queueInstancePreviewRender()
    end
end
instancePanel:SetScript("OnShow", function()
    instanceUnderline:SetWidth(math.max(1, instancePanel:GetWidth() - 44))
    updateInstancePreview(true)
end)
updateInstancePreview()

optionsPanel:SetScript("OnShow", function()
    setContentWidth(width)
    updateBorderStylePreviews()
    refreshTooltipPreview()
end)

local totalHeight = 1385 + 430
contentPanel:SetHeight(totalHeight)
if onSizeChanged then
    onSizeChanged(totalHeight)
end

addon.OptionsPanel = contentPanel
addon.InstanceOptionsPanel = instancePanel
function addon.OpenOptions()
    if type(addonNS.OpenModulePage) == "function" then
        addonNS.OpenModulePage("info")
        return true
    end
    return false
end
return contentPanel
end
