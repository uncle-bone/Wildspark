local _, addonNS = ...
local addon = addonNS.WildInfoAbilities or {}
addonNS.WildInfoAbilities = addon

function addon.CreateInstanceNpcRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(22)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")

    row.portrait = row:CreateTexture(nil, "ARTWORK")
    row.portrait:SetSize(20, 20)
    row.portrait:SetPoint("LEFT", 2, 0)
    row.portrait:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")

    row.classification = row:CreateTexture(nil, "ARTWORK")
    row.classification:SetSize(16, 16)
    row.classification:SetPoint("RIGHT", -2, 0)

    row.level = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.level:SetJustifyH("RIGHT")
    row.label = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    row.label:SetJustifyH("LEFT")
    return row
end

local function getLevelColor(maximum)
    local color = GetQuestDifficultyColor and GetQuestDifficultyColor(maximum == 9999 and 999 or maximum)
    if color then
        return color.r, color.g, color.b
    end
    return 1, 1, 1
end
function addon.UpdateInstanceNpcRow(row, npc, isBoss, database)
    local metadata = addon.InstanceNpcMetadata and addon.InstanceNpcMetadata[npc.id]
    local displayID = metadata and metadata[1]
    local minimum, maximum = metadata and metadata[2], metadata and metadata[3]
    local classification = metadata and metadata[4]
    local showPortrait = database.dungeonShowNpcPortraits and displayID
    local showLevel = database.dungeonShowNpcLevels
    local showBoss = showLevel and (isBoss or classification == 3)
    local showElite = showLevel and not showBoss and (classification == 1 or classification == 2)

    if showPortrait then
        SetPortraitTextureFromCreatureDisplayID(row.portrait, displayID)
        row.portrait:Show()
    else
        row.portrait:Hide()
    end

    if showBoss then
        row.classification:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
        row.classification:SetTexCoord(0, 1, 0, 1)
        row.classification:Show()
    elseif showElite then
        row.classification:SetAtlas(classification == 2 and "nameplates-icon-elite-silver" or "nameplates-icon-elite-gold")
        row.classification:Show()
    else
        row.classification:Hide()
    end

    local level
    if showLevel and minimum and maximum then
        if minimum == 9999 or maximum == 9999 then
            level = "??"
        elseif minimum == maximum then
            level = tostring(minimum)
        else
            level = minimum .. "-" .. maximum
        end
    end
    row.level:ClearAllPoints()
    if showBoss or showElite then
        row.level:SetPoint("RIGHT", row.classification, "LEFT", -2, 0)
    else
        row.level:SetPoint("RIGHT", -4, 0)
    end
    if level then
        row.level:SetText(level)
        row.level:SetTextColor(getLevelColor(maximum))
        row.level:Show()
    else
        row.level:Hide()
    end

    row.label:ClearAllPoints()
    if showPortrait then
        row.label:SetPoint("LEFT", row.portrait, "RIGHT", 4, 0)
    else
        row.label:SetPoint("LEFT", 4, 0)
    end
    if level then
        row.label:SetPoint("RIGHT", row.level, "LEFT", -4, 0)
    elseif showBoss or showElite then
        row.label:SetPoint("RIGHT", row.classification, "LEFT", -4, 0)
    else
        row.label:SetPoint("RIGHT", -4, 0)
    end
    row.label:SetText(npc.name)
end
