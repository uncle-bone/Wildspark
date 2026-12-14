local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name

-- The tooltip of a recipe at a profession trainer. The game fills it with GameTooltip:SetTrainerService(index): on
-- Forever (and Retail) its data is the recipe's spell, with the tooltip of the item it makes nested in it, which reaches
-- the item lines by itself (AM.Tooltip passes source "trainer"). Where the item does not come with it, the hook below
-- feeds it: from the service's item link where the client has one, else from the recipe's schematic.
-- What crafting costs and brings (as in the profession window) is added below the item lines, from the recipe's
-- schematic, which the game also gives for recipes not learned yet. Not on clients without schematics (Classic).
-- The same lines go to a recipe item's tooltip while it shows the item it makes (Alt held, source "crafted").

-- The service of the tooltip being filled through our hook, for fills where the tooltip does not say (no processingInfo).
local hookedService

-- The index of the trainer service the tooltip shows, nil if it is not one.
local function GetServiceIndex(tooltip)
  local info = tooltip.processingInfo
  if info and info.getterName == "GetTrainerService" and info.getterArgs then
    return info.getterArgs[1]
  end
  return hookedService
end

-- The spell of the recipe the service teaches, nil if the client cannot tell or it is not a spell.
local function GetServiceSpellId(tooltip, index)
  local data = C_TooltipInfo and C_TooltipInfo.GetTrainerService and index and C_TooltipInfo.GetTrainerService(index)
  if not data and tooltip.GetTooltipData then
    data = tooltip:GetTooltipData()
  end
  if data and data.id and Enum.TooltipDataType and data.type == Enum.TooltipDataType.Spell then
    return data.id
  end
  return nil
end

-- The itemID the service makes, nil if it cannot be told (not a recipe, or the client has no way to tell).
local function ResolveServiceItem(tooltip, index)
  local link = GetTrainerServiceItemLink and GetTrainerServiceItemLink(index)
  local linkId = link and C_Item.GetItemInfoInstant(link)
  if linkId then
    return linkId
  end
  local spellId = GetServiceSpellId(tooltip, index)
  local recipe = spellId and AM.ShoppingList.ReadSchematic(spellId)
  return recipe and recipe.outputItemId
end

if GameTooltip.SetTrainerService then
  hooksecurefunc(GameTooltip, "SetTrainerService", function(tooltip, index)
    if not index then
      return
    end
    local itemId = ResolveServiceItem(tooltip, index)
    if AM.DebugLog.IsEnabled() then
      AM.DebugLog.Log("tooltip", "trainer service %s -> item %s", tostring(index), tostring(itemId))
    end
    if itemId then
      hookedService = index
      AM.Tooltip.Dispatch(tooltip, itemId, nil, nil, AM.ItemDbKey.ForCrafted(itemId), "trainer")
      hookedService = nil
    end
  end)
end

-- The line of a recipe item's tooltip that says which recipe it teaches ("Use: Teaches you how to ...").
local LEARN_LINE = Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemSpellTriggerLearn or 38

local recipeItemSpells = {} -- recipeItemId -> the spell of the recipe it teaches, once found

-- The spell of the recipe a recipe item teaches, nil if it cannot be told. The game has no direct way from a recipe
-- item to its recipe (the item's own spell is a generic "learn" spell), but the learn line of its tooltip data carries
-- the recipe's spell. Remembered per item, as the tooltip of a merchant's item is refreshed several times a second.
local function GetRecipeItemSpellId(recipeItemId)
  if recipeItemSpells[recipeItemId] then
    return recipeItemSpells[recipeItemId]
  end
  local data = C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(recipeItemId)
  for _, line in ipairs(data and data.lines or {}) do
    if line.type == LEARN_LINE then
      local spellId = line.spellID
      for _, arg in ipairs(line.args or {}) do
        if arg.field == "spellID" then
          spellId = spellId or arg.intVal
        end
      end
      if AM.DebugLog.IsEnabled() then
        AM.DebugLog.Log("tooltip", "recipe item %d teaches spell %s", recipeItemId, tostring(spellId))
      end
      recipeItemSpells[recipeItemId] = spellId
      return spellId
    end
  end
  return nil
end

-- Crafting cost, value (labeled with the best way to sell) and profit, the same as the profession window shows for the
-- recipe. Last in the tooltip, after the market data and the disenchanting: the
-- callbacks run in load order, so this file loads after DisenchantTooltip.lua in the .toc.
AM.Tooltip.AddItemCallback(function(tooltip, itemId, location, count, itemDbKey, source)
  local spellId
  if source == "trainer" then
    spellId = GetServiceSpellId(tooltip, GetServiceIndex(tooltip))
  elseif source == "crafted" then
    spellId = GetRecipeItemSpellId(AM.Tooltip.GetRecipeItem(tooltip))
  else
    return
  end
  local recipe = spellId and AM.ShoppingList.ReadSchematic(spellId)
  if not (recipe and recipe.outputItemId == itemId and #recipe.reagents > 0) then
    return
  end
  local result = AM.RecipeCost.Calculate(recipe)
  if AM.DebugLog.IsEnabled() then
    AM.DebugLog.Log("tooltip", "%s recipe %d: cost %s%s, value %s (%s), profit %s", source, spellId, tostring(result.cost),
      result.incomplete and " (incomplete)" or "", tostring(result.value), tostring(result.valueSource),
      tostring(result.profit))
  end
  for _, text in ipairs({ AM.RecipeSummary.BuildTexts(result) }) do
    AM.Tooltip.AddDoubleLine(tooltip, text[1], text[2], NORMAL_FONT_COLOR, HIGHLIGHT_FONT_COLOR)
  end
end)
