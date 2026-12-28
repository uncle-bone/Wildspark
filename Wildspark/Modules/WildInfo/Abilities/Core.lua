local _, addonNS = ...
local addon = addonNS.WildInfoAbilities or {}
addonNS.WildInfoAbilities = addon
local L = addon.L
local descriptionKeyBinding = "CLICK WildInfoAbilitiesDescriptionKeyButton:LeftButton"
local defaultSpellIconSize = 16
local minimumSpellIconSize = 8
local maximumSpellIconSize = 32
local defaultAbilityIconBorderStyle = "MATCH_DISPEL_FRAME"

local dispelBorderAtlases = {
    curse = {
        noIcon = "ui-debuff-border-curse-noicon",
        withIcon = "ui-debuff-border-curse-icon",
    },
    disease = {
        noIcon = "ui-debuff-border-disease-noicon",
        withIcon = "ui-debuff-border-disease-icon",
    },
    magic = {
        noIcon = "ui-debuff-border-magic-noicon",
        withIcon = "ui-debuff-border-magic-icon",
    },
    physical = {
        noIcon = "ui-debuff-border-bleed-noicon",
        withIcon = "ui-debuff-border-bleed-icon",
    },
    poison = {
        noIcon = "ui-debuff-border-poison-noicon",
        withIcon = "ui-debuff-border-poison-icon",
    },
}

local abilityIconBorderStyles = {
    NONE = {
        label = "None",
    },
    QUICKSLOT = {
        label = "Quickslot frame",
        texture = "Interface\\Buttons\\UI-Quickslot2",
        scale = 64 / 37,
    },
    AURA_ICON_FRAME = {
        label = "Aura frame",
        atlas = "ui-debuff-border-default-noicon",
        previewAtlas = "ui-debuff-border-default-noicon",
        dispelAtlases = {
            curse = dispelBorderAtlases.curse.noIcon,
            disease = dispelBorderAtlases.disease.noIcon,
            magic = dispelBorderAtlases.magic.noIcon,
            physical = dispelBorderAtlases.physical.noIcon,
            poison = dispelBorderAtlases.poison.noIcon,
        },
        scale = 4 / 3,
        tint = false,
    },
    MATCH_DISPEL_FRAME = {
        label = "Aura icon frame",
        atlas = "ui-debuff-border-default-noicon",
        previewAtlas = dispelBorderAtlases.curse.withIcon,
        dispelAtlases = {
            curse = dispelBorderAtlases.curse.withIcon,
            disease = dispelBorderAtlases.disease.withIcon,
            magic = dispelBorderAtlases.magic.withIcon,
            physical = dispelBorderAtlases.physical.withIcon,
            poison = dispelBorderAtlases.poison.withIcon,
        },
        scale = 4 / 3,
        tint = false,
    },
}

local abilityIconBorderStyleOrder = {
    "NONE",
    "QUICKSLOT",
    "AURA_ICON_FRAME",
    "MATCH_DISPEL_FRAME",
}

addon.AbilityIconBorderStyles = abilityIconBorderStyles
addon.AbilityIconBorderStyleOrder = abilityIconBorderStyleOrder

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

local detailKeys = {"range", "castTime", "spellSchool", "dispelType", "cooldown", "cost", "castInfo"}

function addon.DB()
    local core = addonNS.WildInfoCore
    local charDB = core and core.db
    if type(charDB) ~= "table" then
        return nil
    end
    local db = charDB.abilities
    if type(db) ~= "table" then
        db = {}
        charDB.abilities = db
    end
    if db.language ~= "enUS" and db.language ~= "deDE" then db.language = "AUTO" end
    if type(db.enabled) ~= "boolean" then db.enabled = true end
    if type(db.alwaysShowDescriptions) ~= "boolean" then db.alwaysShowDescriptions = false end
    if type(db.hideMinimapButton) ~= "boolean" then db.hideMinimapButton = true end
    if type(db.hideAbilityIcons) ~= "boolean" then db.hideAbilityIcons = false end
    if type(db.showEnemyUnits) ~= "boolean" then db.showEnemyUnits = true end
    if type(db.showFriendlyUnits) ~= "boolean" then db.showFriendlyUnits = true end
    if type(db.showNeutralUnits) ~= "boolean" then db.showNeutralUnits = true end
    if type(db.hideKnownAbilitiesLine) ~= "boolean" then db.hideKnownAbilitiesLine = false end
    if db.abilitySortOrder ~= "ALPHABETICAL" and db.abilitySortOrder ~= "ID" then
        db.abilitySortOrder = "DEFAULT"
    end
    if type(db.colorAbilityNames) ~= "boolean" then db.colorAbilityNames = true end
    if db.showAbilityIconBorders == false then db.abilityIconBorderStyle = "NONE" end
    db.showAbilityIconBorders = nil
    if not abilityIconBorderStyles[db.abilityIconBorderStyle] then
        db.abilityIconBorderStyle = defaultAbilityIconBorderStyle
    end
    if type(db.spellIconSize) ~= "number" then
        db.spellIconSize = defaultSpellIconSize
    else
        db.spellIconSize = math.max(
            minimumSpellIconSize,
            math.min(maximumSpellIconSize, math.floor(db.spellIconSize + 0.5))
        )
    end
    local opacity = db.dungeonBackgroundOpacity
    if type(opacity) ~= "number" or opacity ~= opacity then
        db.dungeonBackgroundOpacity = 100
    else
        db.dungeonBackgroundOpacity = math.max(0, math.min(100, math.floor(opacity + 0.5)))
    end
    if db.dungeonLayout ~= "CLASSIC"
        and db.dungeonLayout ~= "LIST_PANEL"
        and db.dungeonLayout ~= "LIST_COMBINED"
    then
        db.dungeonLayout = "LIST_COMBINED"
    end
    if type(db.dungeonShowAbilitiesTooltipFrame) ~= "boolean" then
        if type(db.dungeonFramelessAbilities) == "boolean" then
            db.dungeonShowAbilitiesTooltipFrame = not db.dungeonFramelessAbilities
        else
            db.dungeonShowAbilitiesTooltipFrame = true
        end
    end
    if type(db.dungeonHideNpcName) ~= "boolean" then db.dungeonHideNpcName = false end
    if type(db.dungeonHideKnownAbilitiesLine) ~= "boolean" then db.dungeonHideKnownAbilitiesLine = false end
    if type(db.dungeonShowNpcPortraits) ~= "boolean" then db.dungeonShowNpcPortraits = false end
    if type(db.dungeonShowNpcLevels) ~= "boolean" then db.dungeonShowNpcLevels = false end
    if type(db.dungeonShowNpcsWithNoAbilities) ~= "boolean" then db.dungeonShowNpcsWithNoAbilities = true end
    if db.hotkeyMode ~= "TOGGLE" then db.hotkeyMode = "HOLD" end
    if type(db.showArmor) ~= "boolean" then db.showArmor = true end
    if type(db.showImmunities) ~= "boolean" then db.showImmunities = true end
    if type(db.showPetFamily) ~= "boolean" then db.showPetFamily = true end
    if type(db.higherRankAlert) ~= "boolean" then db.higherRankAlert = true end
    if type(db.alsoInInstances) ~= "boolean" then db.alsoInInstances = true end
    if type(db.keyHint) ~= "boolean" then db.keyHint = true end
    if db.detailsShow ~= "BESIDE_IT" then db.detailsShow = "IN_TOOLTIP" end
    if type(db.learned) ~= "table" then db.learned = {} end
    if type(db.details) ~= "table" then db.details = {} end
    if type(db.colors) ~= "table" then db.colors = {} end
    migrateDefaultAbilityColors(db.colors)
    local previousNameColor = db.colors.name
    if type(previousNameColor) == "table"
        and previousNameColor.r == 1
        and previousNameColor.g == 1
        and previousNameColor.b == 1
    then
        previousNameColor.r = defaultAbilityColors.name.r
        previousNameColor.g = defaultAbilityColors.name.g
        previousNameColor.b = defaultAbilityColors.name.b
    end
    local previousDescriptionColor = db.colors.description
    if type(previousDescriptionColor) == "table"
        and previousDescriptionColor.r == 1
        and previousDescriptionColor.g == 0.82
        and previousDescriptionColor.b == 0
    then
        previousDescriptionColor.r = defaultAbilityColors.description.r
        previousDescriptionColor.g = defaultAbilityColors.description.g
        previousDescriptionColor.b = defaultAbilityColors.description.b
    end
    if db.detailDisplayMode ~= "KEY" and db.detailDisplayMode ~= "NEVER" then
        db.detailDisplayMode = "ALWAYS"
    end
    if db.detailLayout ~= "INLINE" and db.detailLayout ~= "UNDER" then
        db.detailLayout = "UNDER"
    end
    for _, key in ipairs(detailKeys) do
        if type(db.details[key]) ~= "boolean" then
            db.details[key] = key == "castInfo"
        end
    end
    for key, defaultColor in pairs(defaultAbilityColors) do
        local color = db.colors[key]
        if type(color) ~= "table" then
            db.colors[key] = {r = defaultColor.r, g = defaultColor.g, b = defaultColor.b}
        else
            if type(color.r) ~= "number" then color.r = defaultColor.r end
            if type(color.g) ~= "number" then color.g = defaultColor.g end
            if type(color.b) ~= "number" then color.b = defaultColor.b end
        end
    end
    return db
end

local function getOverlaySpell(spellID)
    local overlay = WildInfoAbilitiesOverlay
    return overlay and overlay.spells and spellID and overlay.spells[tonumber(spellID)]
end

local function getOverlayNpcEntries(npcID)
    local overlay = WildInfoAbilitiesOverlay
    return overlay and overlay.npc and npcID and overlay.npc[tonumber(npcID)]
end

local function formatRangeFromYards(minYards, maxYards)
    minYards, maxYards = tonumber(minYards), tonumber(maxYards)
    if not maxYards or maxYards <= 0 then
        if minYards and minYards > 0 then
            maxYards = minYards
        else
            return nil
        end
    end
    if minYards and minYards > 0 and minYards ~= maxYards then
        return string.format("%g-%g yards ", minYards, maxYards)
    end
    return string.format("%g yards ", maxYards)
end

local function formatCastTimeFromMs(ms)
    ms = tonumber(ms)
    if not ms or ms <= 0 then
        return "Instant"
    end
    return string.format("%g seconds", ms / 1000)
end

local function isSecretValue(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end

local abilityNameColorByDispelType = {
    poison = "poison",
    curse = "curse",
    disease = "disease",
    magic = "magic",
}

local database
local state = addon.State
local abilityIconBorders = setmetatable({}, {__mode = "k"})

local function hideAbilityIconBorders(tooltip)
    for _, border in pairs(abilityIconBorders[tooltip] or {}) do
        border:Hide()
    end
end

local function addAbilityIconBorder(tooltip, lineIndex, iconSize, r, g, b, dispelColorKey)
    local tooltipName = tooltip:GetName()
    local line = tooltipName and _G[tooltipName .. "TextLeft" .. lineIndex]
    if not line then
        return
    end

    local borders = abilityIconBorders[tooltip]
    if not borders then
        borders = {}
        abilityIconBorders[tooltip] = borders
    end
    local border = borders[lineIndex]
    if not border then
        border = CreateFrame("Frame", nil, tooltip)
        border:SetFrameLevel(tooltip:GetFrameLevel() + 1)
        border:SetSize(iconSize, iconSize)

        border.texture = border:CreateTexture(nil, "OVERLAY")
        border.texture:SetPoint("CENTER")
        borders[lineIndex] = border
    end

    local style = abilityIconBorderStyles[database.abilityIconBorderStyle]
    if style.atlas then
        local atlas = style.dispelAtlases and style.dispelAtlases[dispelColorKey] or style.atlas
        border.texture:SetAtlas(atlas)
    else
        border.texture:SetTexture(style.texture)
    end
    border.texture:SetBlendMode(style.blendMode or "BLEND")
    border:SetSize(iconSize, iconSize)
    border.texture:SetSize(iconSize * style.scale, iconSize * style.scale)
    border.texture:SetVertexColor(r, g, b)
    if style.tint == false then
        border.texture:SetVertexColor(1, 1, 1)
    end
    border:ClearAllPoints()
    border:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
    border:Show()
end

local function normalizeTooltipLineFont(tooltip, lineIndex)
    local tooltipName = tooltip:GetName()
    local line = tooltipName and _G[tooltipName .. "TextLeft" .. lineIndex]
    if not line then
        return
    end
    if line.SetFontObject and _G.GameTooltipText then
        line:SetFontObject(_G.GameTooltipText)
    elseif line.SetFont and _G.GameTooltipText and _G.GameTooltipText.GetFont then
        local font, size, flags = _G.GameTooltipText:GetFont()
        if font then
            line:SetFont(font, size, flags)
        end
    end
end

if GameTooltip:HasScript("OnHide") then
    GameTooltip:HookScript("OnHide", hideAbilityIconBorders)
end
if GameTooltip:HasScript("OnTooltipCleared") then
    GameTooltip:HookScript("OnTooltipCleared", hideAbilityIconBorders)
end

local function getAbilityColor(colorKey)
    if type(database) ~= "table" then
        local defaultColor = defaultAbilityColors[colorKey] or defaultAbilityColors.name
        return defaultColor.r, defaultColor.g, defaultColor.b
    end

    if type(database.colors) ~= "table" then
        database.colors = {}
    end
    migrateDefaultAbilityColors(database.colors)
    local previousNameColor = database.colors.name
    if type(previousNameColor) == "table"
        and previousNameColor.r == 1
        and previousNameColor.g == 1
        and previousNameColor.b == 1
    then
        previousNameColor.r = defaultAbilityColors.name.r
        previousNameColor.g = defaultAbilityColors.name.g
        previousNameColor.b = defaultAbilityColors.name.b
    end
    local previousDescriptionColor = database.colors.description
    if type(previousDescriptionColor) == "table"
        and previousDescriptionColor.r == 1
        and previousDescriptionColor.g == 0.82
        and previousDescriptionColor.b == 0
    then
        previousDescriptionColor.r = defaultAbilityColors.description.r
        previousDescriptionColor.g = defaultAbilityColors.description.g
        previousDescriptionColor.b = defaultAbilityColors.description.b
    end

    for key, defaultColor in pairs(defaultAbilityColors) do
        if type(database.colors[key]) ~= "table" then
            database.colors[key] = {r = defaultColor.r, g = defaultColor.g, b = defaultColor.b}
        else
            if type(database.colors[key].r) ~= "number" then
                database.colors[key].r = defaultColor.r
            end
            if type(database.colors[key].g) ~= "number" then
                database.colors[key].g = defaultColor.g
            end
            if type(database.colors[key].b) ~= "number" then
                database.colors[key].b = defaultColor.b
            end
        end
    end

    local color = database.colors[colorKey] or defaultAbilityColors[colorKey]
    return color.r, color.g, color.b
end

local function getNpcIDFromGUID(guid)
    if type(guid) ~= "string" or isSecretValue(guid) then
        return nil
    end

    local npcID = guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
        or guid:match("^Vehicle%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if npcID then
        return tonumber(npcID)
    end

    local legacyID = guid:match("^0xF130(%x%x%x%x)")
    if legacyID then
        return tonumber(legacyID, 16)
    end
end

local function getNpcID(unit)
    return getNpcIDFromGUID(UnitGUID(unit))
end

local excludedSpellIDs = {
    [1604] = true,
    [26683] = true,
    [43958] = true,
    [1229451] = true,
    [1229741] = true,
    [1326064] = true,
    [1327082] = true,
}

local function isExcludedAbility(name, spellID)
    return excludedSpellIDs[tonumber(spellID)]
        or (type(name) == "string" and string.lower(name) == "dazed")
end

local function getSpellTexture(spellID)
    if not spellID then
        return nil
    end

    if C_Spell and type(C_Spell.GetSpellTexture) == "function" then
        local texture = C_Spell.GetSpellTexture(spellID)
        if texture then
            return texture
        end
    end

    if type(GetSpellTexture) == "function" then
        return GetSpellTexture(spellID)
    end
end

local function getSpellDescription(spellID)
    if not spellID then
        return nil
    end

    if C_Spell and type(C_Spell.GetSpellDescription) == "function" then
        local description = C_Spell.GetSpellDescription(spellID)
        if type(description) == "string" and description ~= "" then
            return description
        end
    end

    if type(GetSpellDescription) == "function" then
        local description = GetSpellDescription(spellID)
        if type(description) == "string" and description ~= "" then
            return description
        end
    end

    local descriptions = WildInfoAbilitiesWagoDescriptions
    if descriptions then
        local localized = descriptions[addon.spellLocale]
        local value = (localized and localized[spellID]) or (descriptions.en and descriptions.en[spellID])
        if type(value) == "string" and value ~= "" then
            return value
        end
    end
    local overlay = getOverlaySpell(spellID)
    if overlay and type(overlay.d) == "string" and overlay.d ~= "" then
        return overlay.d
    end
end

local function schoolNameFromMask(mask)
    if type(mask) ~= "number" or mask == 0 then
        return nil
    end

    local schools = {
        {mask = 1, name = L["Physical"]},
        {mask = 2, name = L["Holy"]},
        {mask = 4, name = L["Fire"]},
        {mask = 8, name = L["Nature"]},
        {mask = 16, name = L["Frost"]},
        {mask = 32, name = L["Shadow"]},
        {mask = 64, name = L["Arcane"]},
    }
    local names = {}
    for _, school in ipairs(schools) do
        if mask % (school.mask * 2) >= school.mask then
            names[#names + 1] = school.name
        end
    end
    return #names > 0 and table.concat(names, "/") or nil
end

local function getSpellSchool(spellID)
    if not spellID then
        return nil
    end

    local schoolMasks = WildInfoAbilitiesSpellSchools
    local mask = schoolMasks and schoolMasks[spellID]
    if not mask and database and database.spellSchools then
        mask = database.spellSchools[spellID]
    end
    if not mask then
        local overlay = getOverlaySpell(spellID)
        mask = overlay and overlay.school
    end
    return schoolNameFromMask(mask)
end

local function getSpellEffectData(spellID)
    local englishSpells = WildInfoAbilitiesSpellData and WildInfoAbilitiesSpellData.en
    local spell = englishSpells and englishSpells[spellID]
    if spell then
        return spell
    end
    local overlay = getOverlaySpell(spellID)
    if overlay then
        return {
            name = overlay.n,
            description = overlay.d,
            cast_time = overlay.cast and formatCastTimeFromMs(overlay.cast) or nil,
            range = overlay.rng and formatRangeFromYards(overlay.rng[1], overlay.rng[2]) or nil,
            school = overlay.school,
        }
    end
end

local function getExtraDetails(spellID)
    local data = WildInfoAbilitiesWagoExtraDetails
    local record = data and data[spellID]
    local overlay = getOverlaySpell(spellID)
    local cooldownMs = record and record.cooldown_ms or (overlay and (overlay.cd or overlay.ccd))
    if cooldownMs and cooldownMs <= 0 then
        cooldownMs = nil
    end
    local seconds = cooldownMs and cooldownMs / 1000
    local cooldown = seconds and string.format("%g %s", seconds, seconds == 1 and "second" or "seconds")
    local powerTypes = {[0] = L["Mana"], [1] = L["Rage"], [2] = L["Focus"], [3] = L["Energy"]}
    local powerType = record and record.power_type or (overlay and overlay.ptype)
    local costValue = record and record.cost or (overlay and overlay.cost)
    local resource = powerTypes[powerType]
    local cost = resource and costValue and (tostring(costValue) .. " " .. resource)
    return cooldown, cost
end

local function buildCastInfo(entry)
    if type(entry) ~= "table" then
        return nil
    end
    local when = entry[2]
    local minRepeat, maxRepeat = tonumber(entry[3]), tonumber(entry[4])
    if (type(when) ~= "string" or when == "")
        and (not minRepeat or minRepeat <= 0)
        and (not maxRepeat or maxRepeat <= 0)
    then
        return nil
    end
    local labels = {
        c = L["In combat"],
        a = L["On pull"],
        h = L["At low health"],
        i = L["When target casts"],
        f = L["On friendly target"],
        o = L["Out of combat"],
        d = L["On death"],
        x = L["Scripted"],
    }
    local parts = {}
    if type(when) == "string" then
        for letter in when:gmatch(".") do
            if labels[letter] then
                parts[#parts + 1] = labels[letter]
            end
        end
    end
    local text = #parts > 0 and table.concat(parts, ", ") or ""
    if minRepeat and maxRepeat and minRepeat > 0 and maxRepeat > 0 then
        if minRepeat == maxRepeat then
            text = text .. string.format(L[" every %ds"], minRepeat)
        else
            text = text .. string.format(L[" every %d-%ds"], minRepeat, maxRepeat)
        end
    elseif minRepeat and minRepeat > 0 then
        text = text .. string.format(L[" every %ds"], minRepeat)
    end
    return text ~= "" and text or nil
end

local function getLocalizedSpell(spellID)
    local localized = addon.spellLocale ~= "en" and WildInfoAbilitiesSpellData
        and WildInfoAbilitiesSpellData[addon.spellLocale]
    return localized and spellID and localized[tonumber(spellID)]
end

local function getAbilityNameColorKey(ability)
    local mechanic = type(ability.mechanic) == "string" and string.lower(ability.mechanic) or ""
    local description = type(ability.description) == "string" and string.lower(ability.description) or ""
    if mechanic == "bleeding"
        or description:find("bleed", 1, true)
        or description:find("blutung", 1, true)
        or description:find("blutet", 1, true)
    then
        return "physical"
    end

    local dispelType = type(ability.dispelType) == "string" and string.lower(ability.dispelType) or ""
    local colorKey = abilityNameColorByDispelType[dispelType]
    if colorKey then
        return colorKey
    end

    return "name"
end

local function formatBinding(binding)
    local parts = {}
    local labels = {
        CTRL = "CTRL",
        ALT = "ALT",
        SHIFT = "SHIFT",
    }
    for part in binding:gmatch("[^-]+") do
        parts[#parts + 1] = labels[part] or part
    end
    return table.concat(parts, "+")
end

local function getDescriptionKeyLabel()
    if database and database.descriptionModifier then
        return formatBinding(database.descriptionModifier)
    end

    local key1, key2 = GetBindingKey(descriptionKeyBinding)
    if key1 and key2 then
        return formatBinding(key1) .. L[" or "] .. formatBinding(key2)
    end
    local key = key1 or key2
    return key and formatBinding(key) or nil
end

local function getScoutData()
    return WildInfoAbilitiesScoutData
end

local function formatNumber(value)
    value = tonumber(value)
    if not value then
        return ""
    end
    value = math.floor(value + 0.5)
    if type(BreakUpLargeNumbers) == "function" then
        local ok, formatted = pcall(BreakUpLargeNumbers, value)
        if ok and type(formatted) == "string" and formatted ~= "" then
            return formatted
        end
    end
    return tostring(value)
end

local function formatDecimal(value)
    local text = string.format("%.1f", value)
    if addon.isGerman then
        text = text:gsub("%.", ",")
    end
    return text
end

local function getPlayerLevel()
    if type(UnitLevel) == "function" then
        local ok, level = pcall(UnitLevel, "player")
        if ok and type(level) == "number" and level > 0 then
            return level
        end
    end
    return 60
end

local function getNpcLevel(npcID, context)
    context = context or {}
    if type(context.level) == "number" and context.level > 0 then
        return context.level
    end
    local metadata = addon.InstanceNpcMetadata and addon.InstanceNpcMetadata[npcID]
    if type(metadata) == "table" then
        local maximum = tonumber(metadata[3]) or tonumber(metadata[2])
        if maximum and maximum > 0 then
            if maximum >= 9999 then
                return 63
            end
            return maximum
        end
    end
    local scout = getScoutData()
    local beast = scout and scout.beasts and scout.beasts[npcID]
    if type(beast) == "table" and tonumber(beast.maxLvl) then
        return tonumber(beast.maxLvl)
    end
    return nil
end

local function isPlayerHunter()
    if type(UnitClass) ~= "function" then
        return false
    end
    local ok, _, englishClass, classID = pcall(UnitClass, "player")
    return ok and (classID == 3 or englishClass == "HUNTER")
end

local mechanicEntries = {
    {bit = 1, key = "Charm"},
    {bit = 2, key = "Disoriented"},
    {bit = 4, key = "Disarm"},
    {bit = 8, key = "Distract"},
    {bit = 16, key = "Fear"},
    {bit = 32, key = "Fumble"},
    {bit = 64, key = "Rooted"},
    {bit = 128, key = "Pacified"},
    {bit = 256, key = "Silence"},
    {bit = 512, key = "Sleep"},
    {bit = 1024, key = "Snare"},
    {bit = 2048, key = "Stun"},
    {bit = 4096, key = "Freeze"},
    {bit = 8192, key = "Knockout"},
    {bit = 16384, key = "Bleed"},
    {bit = 32768, key = "Bandage"},
    {bit = 65536, key = "Polymorph"},
    {bit = 131072, key = "Banish"},
    {bit = 262144, key = "Shield"},
    {bit = 524288, key = "Shackle"},
    {bit = 1048576, key = "Mounted"},
    {bit = 2097152, key = "Infected"},
    {bit = 4194304, key = "Turned"},
    {bit = 8388608, key = "Horror"},
    {bit = 16777216, key = "Invulnerability"},
    {bit = 33554432, key = "Interrupt"},
    {bit = 67108864, key = "Daze"},
    {bit = 134217728, key = "Discovery"},
    {bit = 268435456, key = "Immune Shield"},
    {bit = 536870912, key = "Sapped"},
}

local function mechanicNamesFromMask(mask)
    mask = tonumber(mask)
    if not mask or mask == 0 then
        return nil
    end
    local names = {}
    for _, entry in ipairs(mechanicEntries) do
        if mask % (entry.bit * 2) >= entry.bit then
            names[#names + 1] = L[entry.key]
        end
    end
    return #names > 0 and table.concat(names, ", ") or nil
end

local resistanceKeys = {"Holy", "Fire", "Nature", "Frost", "Shadow", "Arcane"}

local function getResistanceTexts(stats)
    local resistances, weaknesses = {}, {}
    for index, key in ipairs(resistanceKeys) do
        local value = tonumber(stats[3 + index]) or 0
        if value > 0 then
            resistances[#resistances + 1] = L[key] .. " " .. formatNumber(value)
        elseif value < 0 then
            weaknesses[#weaknesses + 1] = L[key] .. " -" .. formatNumber(-value)
        end
    end
    return #resistances > 0 and table.concat(resistances, ", ") or nil,
        #weaknesses > 0 and table.concat(weaknesses, ", ") or nil
end

local function getArmorLine(scout, stats, npcLevel)
    local armor
    local estimated = false
    if type(stats) == "table" then
        armor = tonumber(stats[1])
    end
    if not armor or armor <= 0 then
        local armorByLevel = scout and scout.armorByLevel
        if type(armorByLevel) ~= "table" then
            return nil
        end
        local level = math.max(1, math.min(63, math.floor(tonumber(npcLevel) or 60)))
        armor = tonumber(armorByLevel[level])
        estimated = true
    end
    if not armor or armor <= 0 then
        return nil
    end
    local reduction = armor / (armor + 400 + 85 * getPlayerLevel())
    if reduction > 0.75 then
        reduction = 0.75
    end
    local armorText = (estimated and "~" or "") .. formatNumber(armor)
    local percent = formatDecimal(reduction * 100)
    if estimated then
        return string.format(L["Estimated armor: %s (%s%% damage reduction)"], armorText, percent)
    end
    return string.format(L["Armor: %s (%s%% damage reduction)"], armorText, percent)
end

local function getFamilyAbilityName(ability)
    local first = ability.ranks and ability.ranks[1]
    local spellID = first and first[1]
    local localized = spellID and getLocalizedSpell(spellID)
    if localized and localized.name and localized.name ~= "" then
        return localized.name
    end
    local effectData = spellID and getSpellEffectData(spellID)
    if effectData and effectData.name and effectData.name ~= "" then
        return effectData.name
    end
    return ability.n or ""
end

local function getKnownPetSpellData()
    local knownIDs, knownNames = {}, {}
    local function record(name, spellID)
        if type(name) == "string" and name ~= "" then
            knownNames[string.lower(name)] = true
        end
        if type(spellID) == "number" then
            knownIDs[spellID] = true
        end
    end

    local bookType = type(BOOKTYPE_PET) ~= "nil" and BOOKTYPE_PET or "pet"
    if type(GetSpellName) == "function" then
        for index = 1, 64 do
            local ok, name = pcall(GetSpellName, index, bookType)
            if ok and name then
                record(name)
            elseif index > 12 then
                break
            end
        end
    end
    local hasItemName = type(GetSpellBookItemName) == "function"
    local hasItemInfo = type(GetSpellBookItemInfo) == "function"
    if hasItemName or hasItemInfo then
        for index = 1, 64 do
            local found = false
            if hasItemName then
                local ok, name = pcall(GetSpellBookItemName, index, bookType)
                if ok and name then
                    record(name)
                    found = true
                end
            end
            if hasItemInfo then
                local ok, _, spellID = pcall(GetSpellBookItemInfo, index, bookType)
                if ok and type(spellID) == "number" then
                    record(nil, spellID)
                    found = true
                end
            end
            if not found and index > 12 then
                break
            end
        end
    end
    if C_SpellBook then
        local banks = {}
        if Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet then
            banks[#banks + 1] = Enum.SpellBookSpellBank.Pet
        end
        banks[#banks + 1] = "pet"
        for _, bank in ipairs(banks) do
            for index = 1, 256 do
                local name, info
                if type(C_SpellBook.GetSpellBookItemName) == "function" then
                    local ok, value = pcall(C_SpellBook.GetSpellBookItemName, index, bank)
                    if ok then
                        name = value
                    end
                end
                if type(C_SpellBook.GetSpellBookItemInfo) == "function" then
                    local ok, value = pcall(C_SpellBook.GetSpellBookItemInfo, index, bank)
                    if ok then
                        info = value
                    end
                end
                if not name and not info then
                    if index > 12 then
                        break
                    end
                else
                    local spellID = type(info) == "table"
                        and (info.spellID or info.id)
                        or (type(info) == "number" and info)
                    record(name or (type(info) == "table" and info.name), spellID)
                end
            end
        end
    end
    return knownIDs, knownNames
end

local function getHigherRankAlert(family, beast)
    if type(UnitExists) ~= "function" then
        return nil
    end
    local ok, hasPet = pcall(UnitExists, "pet")
    if not ok or not hasPet then
        return nil
    end
    local knownIDs, knownNames = getKnownPetSpellData()
    if not next(knownIDs) and not next(knownNames) then
        return nil
    end
    local beastLevel = tonumber(beast and beast.maxLvl) or 1
    local parts = {}
    for _, ability in ipairs(family.abilities or {}) do
        local taughtIndex
        for index, rank in ipairs(ability.ranks or {}) do
            local level = tonumber(rank[2]) or 1
            if level <= beastLevel then
                taughtIndex = index
            end
        end
        if taughtIndex then
            local knownIndex = 0
            for index, rank in ipairs(ability.ranks or {}) do
                if knownIDs[rank[1]] then
                    knownIndex = math.max(knownIndex, index)
                end
            end
            if knownIndex == 0 then
                local names = {ability.n and string.lower(ability.n) or ""}
                local displayName = getFamilyAbilityName(ability)
                if displayName ~= "" then
                    names[#names + 1] = string.lower(displayName)
                end
                for _, candidate in ipairs(names) do
                    if candidate ~= "" and knownNames[candidate] then
                        knownIndex = 1
                    end
                end
            end
            if taughtIndex > knownIndex then
                local part = getFamilyAbilityName(ability)
                    .. " " .. string.format(L["Rank %d"], taughtIndex)
                if knownIndex > 0 then
                    part = part .. string.format(L[" (you know rank %d)"], knownIndex)
                else
                    part = part .. L[" (not known)"]
                end
                parts[#parts + 1] = part
            end
        end
    end
    if #parts > 0 then
        return string.format(L["Higher rank available: %s"], table.concat(parts, ", "))
    end
    return nil
end

local function addScoutInformation(tooltip, npcID, context)
    local scout = getScoutData()
    if not scout then
        return false
    end
    context = context or {}
    local shown = false
    local function addLine(text, r, g, b)
        if type(text) == "string" and text ~= "" then
            tooltip:AddLine(text, r or 1, g or 1, b or 1, true)
            normalizeTooltipLineFont(tooltip, tooltip:NumLines())
            shown = true
        end
    end
    local isEnemy = context.isEnemy ~= false
    local stats = scout.npcs and scout.npcs[npcID]
    local npcLevel = getNpcLevel(npcID, context)
    if isEnemy and database.showArmor ~= false then
        addLine(getArmorLine(scout, stats, npcLevel), 1, 1, 1)
    end
    if isEnemy and database.showImmunities ~= false and type(stats) == "table" then
        local schoolText = schoolNameFromMask(tonumber(stats[2]))
        if schoolText then
            addLine(string.format(L["School immunity: %s"], schoolText), 1, 1, 1)
        end
        local mechanicText = mechanicNamesFromMask(tonumber(stats[3]))
        if mechanicText then
            addLine(string.format(L["Mechanic immunity: %s"], mechanicText), 1, 1, 1)
        end
        local resistanceText, weaknessText = getResistanceTexts(stats)
        if resistanceText then
            addLine(string.format(L["Resistances: %s"], resistanceText), 1, 1, 1)
        end
        if weaknessText then
            addLine(string.format(L["Weaknesses: %s"], weaknessText), 1, 1, 1)
        end
    end
    local isHunter = context.isHunter
    if isHunter == nil then
        isHunter = isPlayerHunter()
    end
    local beast = isHunter and scout.beasts and scout.beasts[npcID] or nil
    local familyID = isHunter and ((beast and tonumber(beast.fam))
        or (type(stats) == "table" and tonumber(stats[10]))) or nil
    local family = familyID and scout.families and scout.families[familyID]
    if database.showPetFamily ~= false and isHunter and family then
        local familyName = L[family.n] or family.n
        if beast and tonumber(beast.spd) then
            addLine(string.format(L["Pet family: %s (tameable, attack speed %s)"], familyName, formatDecimal(beast.spd)), 1, 1, 1)
        elseif beast then
            addLine(string.format(L["Pet family: %s (tameable)"], familyName), 1, 1, 1)
        else
            addLine(string.format(L["Pet family: %s"], familyName), 1, 1, 1)
        end
        local skills = {}
        for _, ability in ipairs(family.abilities or {}) do
            local abilityName = getFamilyAbilityName(ability)
            if abilityName ~= "" then
                skills[#skills + 1] = abilityName
            end
        end
        if #skills > 0 then
            addLine(string.format(L["Family skills: %s"], table.concat(skills, ", ")), 0.85, 0.85, 0.85)
        end
    end
    if isHunter and beast and family and database.higherRankAlert ~= false then
        local alert = getHigherRankAlert(family, beast)
        if alert then
            addLine(alert, 1, 0.55, 0.1)
        end
    end
    return shown
end

local sideTooltip

local function hideSideTooltip()
    if sideTooltip then
        sideTooltip:Hide()
    end
end

local function getSideTooltip()
    if not sideTooltip then
        sideTooltip = CreateFrame("GameTooltip", "WildInfoAbilitiesSideTooltip", UIParent, "GameTooltipTemplate")
        sideTooltip:SetFrameStrata("TOOLTIP")
        sideTooltip:SetClampedToScreen(true)
        sideTooltip:SetOwner(UIParent, "ANCHOR_NONE")
        sideTooltip:Hide()
    end
    return sideTooltip
end

if GameTooltip:HasScript("OnHide") then
    GameTooltip:HookScript("OnHide", hideSideTooltip)
end
if GameTooltip:HasScript("OnTooltipCleared") then
    GameTooltip:HookScript("OnTooltipCleared", hideSideTooltip)
end

local function addSideAbilityDetails(side, ability, r, g, b)
    local details = database.details
    if not details then
        return
    end
    local function detail(label, value, localize)
        if type(value) ~= "string" or value == "" then
            return
        end
        side:AddLine(label .. (localize and (addon.LocalizeDetail(value) or value) or value), r, g, b, true)
        normalizeTooltipLineFont(side, side:NumLines())
    end
    if details.range then detail(L["Range: "], ability.range, true) end
    if details.castTime then detail(L["Cast time: "], ability.castTime, true) end
    if details.spellSchool then detail(L["Spell school: "], ability.spellSchool, false) end
    if details.dispelType then detail(L["Dispel type: "], ability.dispelType, true) end
    if details.cooldown then detail(L["Cooldown: "], ability.cooldown, true) end
    if details.cost then detail(L["Cost: "], ability.cost, false) end
    if details.castInfo then detail(L["Cast: "], ability.castInfo, false) end
end

local function showSideDetails(tooltip, abilities)
    if type(abilities) ~= "table" or #abilities == 0 then
        hideSideTooltip()
        return
    end
    local side = getSideTooltip()
    side:SetOwner(UIParent, "ANCHOR_NONE")
    side:ClearAllPoints()
    side:SetPoint("TOPLEFT", tooltip, "TOPRIGHT", 8, 0)
    side:ClearLines()
    side:AddLine(L["Ability details"], 1, 0.82, 0, true)
    normalizeTooltipLineFont(side, side:NumLines())
    local detailR, detailG, detailB = getAbilityColor("details")
    local descriptionR, descriptionG, descriptionB = getAbilityColor("description")
    for _, ability in ipairs(abilities) do
        local nameColorKey = database.colorAbilityNames and getAbilityNameColorKey(ability) or "name"
        local nameR, nameG, nameB = getAbilityColor(nameColorKey)
        side:AddLine(ability.name, nameR, nameG, nameB, true)
        normalizeTooltipLineFont(side, side:NumLines())
        if ability.description and ability.description ~= "" then
            side:AddLine(ability.description, descriptionR, descriptionG, descriptionB, true)
            normalizeTooltipLineFont(side, side:NumLines())
        end
        addSideAbilityDetails(side, ability, detailR, detailG, detailB)
    end
    side:Show()
end

local function formatInlineDetail(value)
    local localized = addon.LocalizeDetail(value, true)
    if localized then
        return localized
    end
    return tostring(value):gsub("%a+", function(word)
        local unit = string.lower(word)
        if unit == "yard" or unit == "yards" then
            return "yd"
        elseif unit == "second" or unit == "seconds" then
            return "s"
        end
        return word
    end):gsub("%s+$", "")
end

local function localizeDetail(value)
    return addon.LocalizeDetail(value) or value
end

local function addAbilityLine(tooltip, ability, keyActive)
    if keyActive == nil then
        keyActive = state.descriptionKeyDown
    end
    local iconSize = database.spellIconSize or defaultSpellIconSize
    iconSize = math.max(minimumSpellIconSize, math.min(maximumSpellIconSize, iconSize))
    local icon = database.hideAbilityIcons ~= true and ability.texture
        and ("|T" .. tostring(ability.texture) .. ":" .. iconSize .. ":" .. iconSize .. ":0:0:64:64:4:60:4:60|t ")
        or ""
    local details = database.details
    local showDetails = database.detailDisplayMode == "ALWAYS"
        or (database.detailDisplayMode == "KEY" and keyActive)
    local suppressEmbeddedDetails = tooltip == GameTooltip and database.detailsShow == "BESIDE_IT"
    local detailR, detailG, detailB = getAbilityColor("details")
    local inlineDetails = {}
    local underneathDetails = {}
    if details and showDetails and not suppressEmbeddedDetails then
        if details.range and ability.range and ability.range ~= "" then
            if database.detailLayout == "INLINE" then
                inlineDetails[#inlineDetails + 1] = formatInlineDetail(ability.range)
            else
                underneathDetails[#underneathDetails + 1] = L["Range: "] .. localizeDetail(ability.range)
            end
        end
        if details.castTime and ability.castTime and ability.castTime ~= "" then
            if database.detailLayout == "INLINE" then
                inlineDetails[#inlineDetails + 1] = formatInlineDetail(ability.castTime)
            else
                underneathDetails[#underneathDetails + 1] = L["Cast time: "] .. localizeDetail(ability.castTime)
            end
        end
        if details.spellSchool and ability.spellSchool and ability.spellSchool ~= "" then
            if database.detailLayout == "INLINE" then
                inlineDetails[#inlineDetails + 1] = ability.spellSchool
            else
                underneathDetails[#underneathDetails + 1] = L["Spell school: "] .. ability.spellSchool
            end
        end
        if details.dispelType and ability.dispelType and ability.dispelType ~= "" then
            if database.detailLayout == "INLINE" then
                inlineDetails[#inlineDetails + 1] = localizeDetail(ability.dispelType)
            else
                underneathDetails[#underneathDetails + 1] = L["Dispel type: "] .. localizeDetail(ability.dispelType)
            end
        end
        if details.cooldown and ability.cooldown then
            if database.detailLayout == "INLINE" then
                inlineDetails[#inlineDetails + 1] = L["Cooldown: "] .. formatInlineDetail(ability.cooldown)
            else
                underneathDetails[#underneathDetails + 1] = L["Cooldown: "] .. localizeDetail(ability.cooldown)
            end
        end
        if details.cost and ability.cost then
            if database.detailLayout == "INLINE" then
                inlineDetails[#inlineDetails + 1] = L["Cost: "] .. ability.cost
            else
                underneathDetails[#underneathDetails + 1] = L["Cost: "] .. ability.cost
            end
        end
        if details.castInfo and ability.castInfo and ability.castInfo ~= "" then
            if database.detailLayout == "INLINE" then
                inlineDetails[#inlineDetails + 1] = ability.castInfo
            else
                underneathDetails[#underneathDetails + 1] = L["Cast: "] .. ability.castInfo
            end
        end
    end
    local nameColorKey = database.colorAbilityNames and getAbilityNameColorKey(ability) or "name"
    local nameR, nameG, nameB = getAbilityColor(nameColorKey)
    local nameText = icon .. ability.name
    if #inlineDetails > 0 then
        nameText = nameText
            .. string.format(
                " |cFF%02X%02X%02X(%s)|r",
                math.floor(detailR * 255 + 0.5),
                math.floor(detailG * 255 + 0.5),
                math.floor(detailB * 255 + 0.5),
                table.concat(inlineDetails, ", ")
            )
    end
    tooltip:AddLine(nameText, nameR, nameG, nameB, true)
    normalizeTooltipLineFont(tooltip, tooltip:NumLines())
    if icon ~= "" and database.abilityIconBorderStyle ~= "NONE" then
        addAbilityIconBorder(
            tooltip,
            tooltip:NumLines(),
            iconSize,
            nameR,
            nameG,
            nameB,
            getAbilityNameColorKey(ability)
        )
    end
    for _, detail in ipairs(underneathDetails) do
        tooltip:AddLine(detail, detailR, detailG, detailB, true)
        normalizeTooltipLineFont(tooltip, tooltip:NumLines())
    end
    local descriptionR, descriptionG, descriptionB = getAbilityColor("description")
    if (database.alwaysShowDescriptions or keyActive)
        and ability.description
        and ability.description ~= ""
    then
        tooltip:AddLine(ability.description, descriptionR, descriptionG, descriptionB, true)
        normalizeTooltipLineFont(tooltip, tooltip:NumLines())
    end
end

local function addDescriptionKeyHint(tooltip, keyActive)
    if database.keyHint == false then
        return
    end
    local detailsNeedKey = database.detailDisplayMode == "KEY"
        and (database.detailsShow == "BESIDE_IT"
            or database.details.range or database.details.castTime
            or database.details.spellSchool or database.details.dispelType
            or database.details.cooldown or database.details.cost
            or database.details.castInfo)
    local descriptionKey = (not database.alwaysShowDescriptions or detailsNeedKey)
        and not keyActive and getDescriptionKeyLabel()
    if descriptionKey then
        tooltip:AddLine(string.format(L["(%s for details)"], descriptionKey), 0.8, 0.8, 0.8, true)
        normalizeTooltipLineFont(tooltip, tooltip:NumLines())
    end
end

function addon.RenderTooltipPreview(tooltip, keyActive, previewSpell)
    database = database or addon.DB()
    if type(database) ~= "table" then
        hideAbilityIconBorders(tooltip)
        tooltip:Hide()
        return
    end
    hideAbilityIconBorders(tooltip)
    tooltip:ClearLines()
    tooltip:SetText(L["Example NPC"], 1, 1, 1)

    local spellID = previewSpell.spellID
    local spell = getSpellEffectData(spellID) or {}
    local localizedSpell = getLocalizedSpell(spellID)
    local cooldown, cost = getExtraDetails(spellID)
    local description = localizedSpell and localizedSpell.description
    if not description and addon.spellLocale ~= "en" then
        description = getSpellDescription(spellID)
    end
    description = description or spell.description or getSpellDescription(spellID)
    local previewName = (localizedSpell and localizedSpell.name) or spell.name
    if (type(previewName) ~= "string" or previewName == "") then
        previewName = previewSpell.label or (L["Spell "] .. tostring(spellID))
    end
    if not database.hideKnownAbilitiesLine then
        local r, g, b = getAbilityColor("details")
        tooltip:AddLine(L["Known abilities:"], r, g, b, true)
    end
    addAbilityLine(tooltip, {
        name = previewName,
        description = description,
        texture = getSpellTexture(spellID) or previewSpell.texture,
        range = spell.range,
        castTime = spell.cast_time,
        spellSchool = getSpellSchool(spellID),
        dispelType = spell.dispel_type,
        mechanic = spell.mechanic,
        cooldown = cooldown,
        cost = cost,
        castInfo = previewSpell.castInfo,
    }, keyActive)
    addDescriptionKeyHint(tooltip, keyActive)
    tooltip:Show()
end

local function refreshGameTooltip()
    if addon.RefreshDungeonWindow then
        addon.RefreshDungeonWindow()
    end
    if addon.RefreshInstancePreview then
        addon.RefreshInstancePreview()
    end
    if not GameTooltip:IsShown() then
        return
    end

    local _, unit = GameTooltip:GetUnit()
    if not isSecretValue(unit) and unit then
        local exists = UnitExists(unit)
        if not isSecretValue(exists) and exists then
            GameTooltip:SetUnit(unit)
        end
    end
end

local renderNpcAbilities

local function appendAbilities(tooltip, tooltipData)
    if tooltip ~= GameTooltip then
        return
    end

    hideAbilityIconBorders(tooltip)
    hideSideTooltip()

    local core = addonNS.WildInfoCore
    if (core and not core.IsActive()) or not database or not database.enabled then
        return
    end
    -- The WildInfo "Show WildInfo on creature tooltips" option gates this hook.
    if core and core.db and core.db.tooltip == false then
        return
    end
    if database.alsoInInstances == false and type(IsInInstance) == "function" then
        local inInstance = IsInInstance()
        if inInstance then
            return
        end
    end

    local _, unit = tooltip:GetUnit()
    if isSecretValue(unit) then
        unit = nil
    end
    local function restrictedVisibility()
        if state.debugEnabled then
            tooltip:AddLine("WildInfo abilities debug: unit visibility is restricted", 0.5, 0.8, 1, true)
            tooltip:Show()
        end
    end
    if unit then
        local exists = UnitExists(unit)
        if isSecretValue(exists) then
            restrictedVisibility()
            return
        end
        if not exists then
            unit = nil
        end
    end

    -- Resolve the NPC ID first: player units carry no NPC abilities, so skip
    -- them before the reaction and visibility checks.
    local tooltipGUID = tooltipData and tooltipData.guid
    local npcID = getNpcIDFromGUID(tooltipGUID)
    if not npcID and unit then
        local isPlayer = UnitIsPlayer and UnitIsPlayer(unit)
        if not isSecretValue(isPlayer) and isPlayer == true then
            return
        end
        npcID = getNpcID(unit)
    end
    if not npcID then
        if state.debugEnabled then
            local reason = isSecretValue(tooltipGUID)
                and "NPC identity is restricted"
                or "unable to resolve NPC ID"
            tooltip:AddLine("WildInfo abilities debug: " .. reason, 0.5, 0.8, 1, true)
            tooltip:Show()
        end
        return
    end

    local isEnemy = false
    local isNeutral = false
    local isFriendly = false
    if unit then
        isEnemy = UnitCanAttack("player", unit)
        if isSecretValue(isEnemy) then
            restrictedVisibility()
            return
        end
        if not isEnemy then
            local reaction = UnitReaction("player", unit)
            if isSecretValue(reaction) then
                restrictedVisibility()
                return
            end
            isNeutral = reaction == 4
        end
        if not isNeutral then
            isFriendly = UnitIsFriend("player", unit)
            if isSecretValue(isFriendly) then
                restrictedVisibility()
                return
            end
        end
        if (isEnemy and not database.showEnemyUnits)
            or (isFriendly and not database.showFriendlyUnits)
            or (isNeutral and not database.showNeutralUnits)
            or (not isEnemy and not isFriendly and not isNeutral)
        then
            return
        end
    elseif not database.showEnemyUnits
        or not database.showFriendlyUnits
        or not database.showNeutralUnits
    then
        if state.debugEnabled then
            tooltip:AddLine("WildInfo abilities debug: cannot apply unit visibility filters", 0.5, 0.8, 1, true)
            tooltip:Show()
        end
        return
    end

    local unitLevel
    if unit and type(UnitLevel) == "function" then
        local ok, level = pcall(UnitLevel, unit)
        if ok and type(level) == "number" and level > 0 then
            unitLevel = level
        end
    end
    local context = {
        isEnemy = unit and isEnemy or (not unit),
        level = unitLevel,
        isHunter = isPlayerHunter(),
    }
    renderNpcAbilities(tooltip, npcID, nil, context)
end

renderNpcAbilities = function(tooltip, npcID, hideKnownAbilitiesLine, context)
    database = type(database) == "table" and database
        or (type(addon.DB()) == "table" and addon.DB())
    if type(database) ~= "table" then
        database = {}
    end
    context = context or {}
    local knownAbilities = {}
    local knownNames = {}
    local npcData = WildInfoAbilitiesNpcData and WildInfoAbilitiesNpcData[npcID]
    local overlayNpc = getOverlayNpcEntries(npcID)
    local overlayEntries = {}
    if type(overlayNpc) == "table" then
        for _, entry in ipairs(overlayNpc) do
            local spellID = tonumber(entry[1])
            if spellID then
                overlayEntries[spellID] = entry
            end
        end
    end
    local function addKnownAbility(name, spellID, description, metadata)
        metadata = metadata or {}
        local numericSpellID = tonumber(spellID)
        local effectData = getSpellEffectData(numericSpellID)
        local localizedSpell = getLocalizedSpell(numericSpellID)
        local overlay = getOverlaySpell(numericSpellID)
        local overlayEntry = numericSpellID and overlayEntries[numericSpellID]
        if type(name) ~= "string" or name == "" then
            name = (localizedSpell and localizedSpell.name) or (effectData and effectData.name)
                or (overlay and overlay.n)
        end
        if type(name) ~= "string" or name == "" or isExcludedAbility(name, numericSpellID) then
            return
        end
        local normalizedName = string.lower(name)
        local existing = knownNames[normalizedName]
        if localizedSpell then
            -- English name/description stay the fallback; prefer the client's
            -- own localized text over bundled English when none is bundled.
            local englishName = name
            name = localizedSpell.name or name
            normalizedName = string.lower(name)
            existing = knownNames[normalizedName] or knownNames[string.lower(englishName)]
            description = localizedSpell.description or getSpellDescription(numericSpellID) or description
        elseif addon.spellLocale ~= "en" and numericSpellID then
            local clientDescription = getSpellDescription(numericSpellID)
            if clientDescription then
                description = clientDescription
            end
        end
        if type(description) ~= "string" or description == "" then
            description = effectData and effectData.description
            if type(description) ~= "string" or description == "" then
                description = getSpellDescription(numericSpellID)
            end
        end
        if type(description) ~= "string" or description == "" then
            description = metadata.fallbackDescription
        end
        if type(description) ~= "string" or description == "" then
            description = overlay and overlay.d
        end
        local texture = getSpellTexture(numericSpellID)
        if not texture and type(metadata.iconName) == "string" and metadata.iconName ~= "" then
            texture = "Interface\\Icons\\" .. metadata.iconName
        end
        local cooldown, cost = getExtraDetails(numericSpellID)
        local spellSchool = metadata.spellSchool or getSpellSchool(numericSpellID)
            or schoolNameFromMask(metadata.schoolMask)
        local range = metadata.range
        if (type(range) ~= "string" or range == "") and overlay and overlay.rng then
            range = formatRangeFromYards(overlay.rng[1], overlay.rng[2])
        end
        local castTime = metadata.castTime
        if (type(castTime) ~= "string" or castTime == "") and overlay and overlay.cast then
            castTime = formatCastTimeFromMs(overlay.cast)
        end
        local castInfo = metadata.castInfo or (overlayEntry and buildCastInfo(overlayEntry))
        if not existing then
            existing = {
                name = name,
                spellID = numericSpellID,
                description = description,
                texture = texture,
                range = range,
                castTime = castTime,
                spellSchool = spellSchool,
                dispelType = metadata.dispelType or (effectData and effectData.dispel_type),
                mechanic = metadata.mechanic or (effectData and effectData.mechanic),
                cooldown = cooldown,
                cost = cost,
                castInfo = castInfo,
            }
            knownNames[normalizedName] = existing
            knownAbilities[#knownAbilities + 1] = existing
        else
            existing.description = existing.description or description
            existing.spellID = existing.spellID or numericSpellID
            existing.texture = existing.texture or texture
            existing.range = existing.range or range
            existing.castTime = existing.castTime or castTime
            existing.spellSchool = existing.spellSchool or spellSchool
            existing.dispelType = existing.dispelType or metadata.dispelType or (effectData and effectData.dispel_type)
            existing.mechanic = existing.mechanic or metadata.mechanic or (effectData and effectData.mechanic)
            existing.cooldown = existing.cooldown or cooldown
            existing.cost = existing.cost or cost
            existing.castInfo = existing.castInfo or castInfo
        end
    end

    local manualAbilities = addon.Abilities and addon.Abilities[npcID]
    if type(manualAbilities) == "table" and not (npcData and npcData.only_listed_spells) then
        for _, ability in ipairs(manualAbilities) do
            if type(ability) == "table" then
                addKnownAbility(ability.name, ability.spellID, ability.description, ability)
            else
                addKnownAbility(ability)
            end
        end
    end

    local englishSpells = WildInfoAbilitiesSpellData and WildInfoAbilitiesSpellData.en
    if npcData and type(npcData.classic_spell_ids) == "table" and type(englishSpells) == "table" then
        for _, spellID in ipairs(npcData.classic_spell_ids) do
            local spell = englishSpells[spellID]
            local spellName = spell and spell.name
            if not spellName and C_Spell and type(C_Spell.GetSpellName) == "function" then
                spellName = C_Spell.GetSpellName(spellID)
            end
            if not spellName and type(GetSpellInfo) == "function" then
                spellName = GetSpellInfo(spellID)
            end
            addKnownAbility(
                spellName,
                spellID,
                (spell and spell.description) or getSpellDescription(spellID),
                {
                    range = spell and spell.range,
                    castTime = spell and spell.cast_time,
                    spellSchool = getSpellSchool(spellID),
                    dispelType = spell and spell.dispel_type,
                    mechanic = spell and spell.mechanic,
                }
            )
        end
    end

    if type(overlayNpc) == "table" then
        for _, entry in ipairs(overlayNpc) do
            local spellID = tonumber(entry[1])
            if spellID then
                addKnownAbility(nil, spellID, nil, nil)
            end
        end
    end

    local function alphabetical(left, right)
        if type(strcmputf8i) == "function" then
            local comparison = strcmputf8i(left.name, right.name)
            if comparison ~= 0 then
                return comparison < 0
            end
            return left.name < right.name
        end
        local leftName, rightName = string.lower(left.name), string.lower(right.name)
        if leftName ~= rightName then
            return leftName < rightName
        end
        return left.name < right.name
    end
    local function byID(left, right)
        local leftID, rightID = tonumber(left.spellID), tonumber(right.spellID)
        if leftID ~= rightID then
            if not leftID then return false end
            if not rightID then return true end
            return leftID < rightID
        end
        return alphabetical(left, right)
    end

    if database.abilitySortOrder == "ALPHABETICAL" then
        table.sort(knownAbilities, alphabetical)
    elseif database.abilitySortOrder == "ID" then
        table.sort(knownAbilities, byID)
    end

    local scoutContentShown = addScoutInformation(tooltip, npcID, context)
    local observedSpells = database.learned[npcID]
    local shownNames = {}
    local hasKnownAbilities = #knownAbilities > 0

    if hasKnownAbilities then
        if not database.hideKnownAbilitiesLine and not hideKnownAbilitiesLine then
            local detailsR, detailsG, detailsB = getAbilityColor("details")
            tooltip:AddLine(L["Known abilities:"], detailsR, detailsG, detailsB, true)
            normalizeTooltipLineFont(tooltip, tooltip:NumLines())
        end
        for _, ability in ipairs(knownAbilities) do
            addAbilityLine(tooltip, ability)
            shownNames[string.lower(ability.name)] = true
        end
    end

    local newObservedSpells = {}
    if type(observedSpells) == "table" and not (npcData and npcData.only_listed_spells) then
        for spellID, spellName in pairs(observedSpells) do
            local normalizedName = type(spellName) == "string" and string.lower(spellName)
            if normalizedName and spellName ~= ""
                and not isExcludedAbility(spellName, spellID)
                and not shownNames[normalizedName]
            then
                local numericSpellID = tonumber(spellID)
                local effectData = getSpellEffectData(numericSpellID)
                local cooldown, cost = getExtraDetails(numericSpellID)
                local overlayEntry = numericSpellID and overlayEntries[numericSpellID]
                newObservedSpells[#newObservedSpells + 1] = {
                    name = spellName,
                    spellID = numericSpellID,
                    description = getSpellDescription(numericSpellID),
                    texture = getSpellTexture(numericSpellID),
                    spellSchool = getSpellSchool(numericSpellID),
                    dispelType = effectData and effectData.dispel_type,
                    mechanic = effectData and effectData.mechanic,
                    cooldown = cooldown,
                    cost = cost,
                    castInfo = overlayEntry and buildCastInfo(overlayEntry) or nil,
                }
                shownNames[normalizedName] = true
            end
        end
    end

    if state.debugEnabled then
        local learnedCount = 0
        if type(observedSpells) == "table" then
            for _ in pairs(observedSpells) do
                learnedCount = learnedCount + 1
            end
        end
        tooltip:AddLine(
            string.format(
                "WildInfo abilities debug: NPC %d, %d cataloged, %d observed",
                npcID,
                #knownAbilities,
                learnedCount
            ),
            0.5,
            0.8,
            1,
            true
        )
        tooltip:Show()
    end

    if #newObservedSpells > 0 then
        if database.abilitySortOrder == "ID" then
            table.sort(newObservedSpells, byID)
        elseif database.abilitySortOrder == "ALPHABETICAL" then
            table.sort(newObservedSpells, alphabetical)
        else
            table.sort(newObservedSpells, function(left, right)
                return left.name < right.name
            end)
        end
        tooltip:AddLine(L["Observed in combat"], 1, 0.82, 0)
        normalizeTooltipLineFont(tooltip, tooltip:NumLines())
        for _, ability in ipairs(newObservedSpells) do
            addAbilityLine(tooltip, ability)
        end
    end

    local hasAbilities = hasKnownAbilities or #newObservedSpells > 0
    if hasAbilities then
        addDescriptionKeyHint(tooltip, state.descriptionKeyDown)
    end

    if tooltip == GameTooltip then
        if hasAbilities and database.detailsShow == "BESIDE_IT" then
            local showSide = database.detailDisplayMode == "ALWAYS"
                or (database.detailDisplayMode == "KEY" and state.descriptionKeyDown)
            if showSide then
                local sideAbilities = {}
                for _, ability in ipairs(knownAbilities) do
                    sideAbilities[#sideAbilities + 1] = ability
                end
                for _, ability in ipairs(newObservedSpells) do
                    sideAbilities[#sideAbilities + 1] = ability
                end
                showSideDetails(tooltip, sideAbilities)
            else
                hideSideTooltip()
            end
        else
            hideSideTooltip()
        end
    end

    local hasContent = hasAbilities or scoutContentShown
    if hasContent then
        tooltip:Show()
    end
    return hasContent
end

function addon.RenderNpcAbilities(tooltip, npcID, hideKnownAbilitiesLine, context)
    hideAbilityIconBorders(tooltip)
    return renderNpcAbilities(tooltip, npcID, hideKnownAbilitiesLine, context)
end

function addon.NpcHasAbilities(npcID)
    local npcData = WildInfoAbilitiesNpcData and WildInfoAbilitiesNpcData[npcID]
    if not (npcData and npcData.only_listed_spells)
        and type(addon.Abilities) == "table"
        and type(addon.Abilities[npcID]) == "table"
    then
        for _, ability in ipairs(addon.Abilities[npcID]) do
            local name = type(ability) == "table" and ability.name or ability
            local spellID = type(ability) == "table" and ability.spellID or nil
            if type(name) == "string" and name ~= "" and not isExcludedAbility(name, spellID) then
                return true
            end
        end
    end

    if type(npcData) == "table" then
        if type(npcData.classic_spell_ids) == "table" then
            for _, spellID in ipairs(npcData.classic_spell_ids) do
                if not isExcludedAbility(nil, spellID) then
                    return true
                end
            end
        end
        if type(npcData.sod_spell_ids) == "table" then
            for _, spellID in ipairs(npcData.sod_spell_ids) do
                if not isExcludedAbility(nil, spellID) then
                    return true
                end
            end
        end
    end

    local overlayNpc = getOverlayNpcEntries(npcID)
    if type(overlayNpc) == "table" then
        for _, entry in ipairs(overlayNpc) do
            local spellID = tonumber(entry[1])
            local overlay = getOverlaySpell(spellID)
            local name = overlay and overlay.n
            if (name or spellID) and not isExcludedAbility(name, spellID) then
                return true
            end
        end
    end

    local learned = type(addon.DB()) == "table"
        and type(addon.DB().learned) == "table"
        and addon.DB().learned[npcID]
    if not (npcData and npcData.only_listed_spells) and type(learned) == "table" then
        for spellID, spellName in pairs(learned) do
            if type(spellName) == "string" and spellName ~= ""
                and not isExcludedAbility(spellName, spellID)
            then
                return true
            end
        end
    end
    return false
end

if type(GameTooltip.GetPrimaryTooltipData) == "function"
    and TooltipDataProcessor
    and type(TooltipDataProcessor.AddTooltipPostCall) == "function"
    and Enum
    and Enum.TooltipDataType
    and Enum.TooltipDataType.Unit
then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, appendAbilities)
    state.tooltipHookRegistered = true
    state.tooltipHookMethod = "registered (tooltip data)"
elseif GameTooltip:HasScript("OnTooltipSetUnit") then
    GameTooltip:HookScript("OnTooltipSetUnit", appendAbilities)
    state.tooltipHookRegistered = true
    state.tooltipHookMethod = "registered (legacy script)"
else
    state.tooltipHookMethod = "unsupported by this client"
end

local descriptionKeyFrame = CreateFrame("Frame")
local descriptionInputLatched = false
local modifierKeys = {
    CTRL = {LCTRL = true, RCTRL = true},
    ALT = {LALT = true, RALT = true},
    SHIFT = {LSHIFT = true, RSHIFT = true},
}

local function isDescriptionKeyDown()
    if database and database.descriptionModifier == "CTRL" then
        return IsControlKeyDown()
    elseif database and database.descriptionModifier == "ALT" then
        return IsAltKeyDown()
    elseif database and database.descriptionModifier == "SHIFT" then
        return IsShiftKeyDown()
    end

    local key1, key2 = GetBindingKey(descriptionKeyBinding)
    for _, binding in ipairs({key1, key2}) do
        if binding then
            local key = binding
            local needsControl = key:match("^CTRL%-") ~= nil
            local needsAlt = key:match("^ALT%-") ~= nil
            local needsShift = key:match("^SHIFT%-") ~= nil
            key = key:gsub("^CTRL%-", ""):gsub("^ALT%-", ""):gsub("^SHIFT%-", "")

            if IsKeyDown(key)
                and (not needsControl or IsControlKeyDown())
                and (not needsAlt or IsAltKeyDown())
                and (not needsShift or IsShiftKeyDown())
            then
                return true
            end
        end
    end
    return false
end

local function updateDescriptionKeyState()
    local isDown = isDescriptionKeyDown()
    if isDown then
        return
    end

    descriptionKeyFrame:SetScript("OnUpdate", nil)
    descriptionInputLatched = false
    if database.hotkeyMode ~= "TOGGLE" and state.descriptionKeyDown then
        state.descriptionKeyDown = false
        refreshGameTooltip()
    end
end

local function activateDescriptionKey()
    if not descriptionInputLatched then
        descriptionInputLatched = true
        if database.hotkeyMode == "TOGGLE" then
            state.descriptionKeyDown = not state.descriptionKeyDown
        else
            state.descriptionKeyDown = true
        end
        refreshGameTooltip()
    end
    descriptionKeyFrame:SetScript("OnUpdate", updateDescriptionKeyState)
end

local descriptionKeyButton = CreateFrame("Button", "WildInfoAbilitiesDescriptionKeyButton", UIParent)
descriptionKeyButton:SetSize(1, 1)
descriptionKeyButton:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
descriptionKeyButton:SetAlpha(0)
descriptionKeyButton:RegisterForClicks("AnyDown")
descriptionKeyButton:SetScript("OnClick", activateDescriptionKey)
descriptionKeyButton:Show()

descriptionKeyFrame:RegisterEvent("MODIFIER_STATE_CHANGED")
descriptionKeyFrame:SetScript("OnEvent", function(_, _, key, keyState)
    if not database or not database.descriptionModifier then
        return
    end

    local configuredModifierKeys = modifierKeys[database.descriptionModifier]
    if not configuredModifierKeys or not configuredModifierKeys[key] then
        return
    end

    if keyState == 1 and isDescriptionKeyDown() then
        activateDescriptionKey()
    elseif keyState == 0 then
        updateDescriptionKeyState()
    end
end)

function addon.SetHotkeyMode(mode)
    if not database then
        return
    end
    database.hotkeyMode = mode == "TOGGLE" and "TOGGLE" or "HOLD"
    descriptionInputLatched = false
    state.descriptionKeyDown = false
    descriptionKeyFrame:SetScript("OnUpdate", nil)
    refreshGameTooltip()
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    local core = addonNS.WildInfoCore
    if core and not core.IsActive() then
        return
    end
    addon.InitializeLocale()
    for _, style in pairs(abilityIconBorderStyles) do
        style.label = L[style.label]
    end
    database = addon.DB()
    if type(database) ~= "table" then
        return
    end
    if type(database.spellSchools) ~= "table" then
        database.spellSchools = {}
    end
    local legacyKey1, legacyKey2 = GetBindingKey("FNA_SHOW_DESCRIPTIONS")
    local migratedBinding = false
    if legacyKey1 and SetBinding(legacyKey1, descriptionKeyBinding) then
        migratedBinding = true
    end
    if legacyKey2 and legacyKey2 ~= legacyKey1 and SetBinding(legacyKey2, descriptionKeyBinding) then
        migratedBinding = true
    end
    if migratedBinding then
        SaveBindings(GetCurrentBindingSet())
    end
end)

local npcDataCount = 0
for _ in pairs(WildInfoAbilitiesNpcData or {}) do
    npcDataCount = npcDataCount + 1
end
state.npcDataCount = npcDataCount
state.coreLoaded = true
