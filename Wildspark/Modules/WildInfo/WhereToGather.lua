-- WildInfo: where-to-gather lines on crafting material tooltips.
-- Adapted from WhereToGather Forever 1.0 by Spiolex (Jack Thallon), 2026-11-22.
-- Item data lives in WhereToGatherData.lua; the option is WildInfoCharDB.gatherSources.

local _, addonNS = ...
local ns = addonNS.WildInfoCore or {}
addonNS.WildInfoCore = ns

local function gatherSourcesEnabled()
    local db = ns.db or _G.WildInfoCharDB
    return db == nil or db.gatherSources ~= false
end

local function itemIDFromLink(link)
    if type(link) ~= "string" or link == "" then return nil end
    return tonumber(string.match(link, "item:(%d+)"))
end

local function displayedLink(tooltip)
    local util = _G.TooltipUtil
    if util and type(util.GetDisplayedItem) == "function" then
        local ok, _, link = pcall(util.GetDisplayedItem, tooltip)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    if tooltip and type(tooltip.GetItem) == "function" then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
end

-- WhereToGather also reads the item link under the cursor in the crafting
-- window, where the reagent tooltip carries no item link of its own.
local function reagentLink()
    if type(TradeSkillFrame) ~= "table" or type(TradeSkillFrame.IsVisible) ~= "function"
        or not TradeSkillFrame:IsVisible() then
        return nil
    end
    local focus = GetMouseFocus and GetMouseFocus()
    local reagentIndex = focus and focus.reagentIndex
    if not reagentIndex then return nil end

    local recipeList = TradeSkillFrame.RecipeList
    local selectedRecipe = recipeList and recipeList.GetSelectedRecipeID
        and recipeList:GetSelectedRecipeID()
    local tradeSkillUI = _G.C_TradeSkillUI
    local getter = tradeSkillUI and tradeSkillUI.GetRecipeReagentItemLink
    if not selectedRecipe or type(getter) ~= "function" then return nil end

    local ok, link = pcall(getter, selectedRecipe, reagentIndex)
    if ok and type(link) == "string" and link ~= "" then
        return link
    end
end

local function gatheringText(tooltip)
    if not ns.IsActive() or not gatherSourcesEnabled() then return nil end
    local data = ns.GatherSources
    if type(data) ~= "table" then return nil end

    local itemID = itemIDFromLink(displayedLink(tooltip))
    if not itemID or itemID == 0 then
        itemID = itemIDFromLink(reagentLink())
    end
    if not itemID or itemID == 0 then return nil end

    local text = data[itemID]
    if type(text) ~= "string" or text == "" then return nil end
    return text
end

local function onItemTooltip(tooltip)
    if not tooltip or type(tooltip.AddLine) ~= "function" then return end
    local text = gatheringText(tooltip)
    if not text then return end
    tooltip:AddLine(" ")
    tooltip:AddLine(text, nil, nil, nil, true)
end

local installed = false
local function install()
    if installed then return end
    local processor = TooltipDataProcessor
    local itemType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
    if processor and type(processor.AddTooltipPostCall) == "function" and itemType ~= nil then
        local ok = pcall(processor.AddTooltipPostCall, itemType, onItemTooltip)
        installed = ok
        return
    end
    if GameTooltip and type(GameTooltip.HookScript) == "function" then
        for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
            if tooltip and type(tooltip.HookScript) == "function" then
                tooltip:HookScript("OnTooltipSetItem", function(t) onItemTooltip(t) end)
            end
        end
        installed = true
    end
end

ns.OnLogin(install)
