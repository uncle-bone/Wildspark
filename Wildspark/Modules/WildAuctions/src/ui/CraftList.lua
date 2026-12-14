local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name
local L = AM.L

-- Retail and Forever: a panel of our own at the bottom of the recipe list of the profession window, framed apart from
-- the game's list, with two tabs: the cheap ways to level the profession (Leveling.lua), with the cost of the reagents
-- at the right and an icon after it for what to do with the result, and the recipes of the shopping list of the current
-- character that belong to the open profession, with the amount to craft (the intermediate products first). The panel
-- has a fixed height and scrolls on its own; the game's list ends above it.
-- Its rows are frames of our own built from the game's row template, never nodes of the game's list: whatever the
-- game's list holds is read by secure code (the recipe it selects ends in the schematic form, which the bag buttons
-- read while the bank opens), so a node written by us taints the bank and blocks using bag items. For the same reason
-- a click never selects from our code: the game is asked to open the recipe (C_TradeSkillUI.OpenRecipe) and its own
-- event handler selects it.
-- Classic has another list and gets a pinned group of its own (CraftPanel.lua).
AM.CraftList = {}
local CraftList = AM.CraftList
local ShoppingList = AM.ShoppingList

-- the bottom anchor of the game's list inside the RecipeList (Blizzard_ProfessionsRecipeList.xml)
local LIST_RIGHT, LIST_BOTTOM = -20, 5
local MARGIN = 6 -- between the panel and the edges of the RecipeList
local GAP = 12 -- between the game's list and the panel
local INSET = 4 -- inside the panel's border
local HEADER_HEIGHT, TAB_HEIGHT = 25, 18
local RECIPE_HEIGHT, SPACING, ROWS = 20, 1, 5
local TAB_TOP = INSET + HEADER_HEIGHT + 2
local ROWS_GAP = 5 -- between the line under the tabs and the first row
local SCROLL_TOP = TAB_TOP + TAB_HEIGHT + 1 + ROWS_GAP
local PANEL_HEIGHT = SCROLL_TOP + ROWS * (RECIPE_HEIGHT + SPACING) + 2 + INSET
local COLLAPSED_HEIGHT = INSET + HEADER_HEIGHT + INSET
local SCROLLBAR_ROOM = 14
local FADE_HEIGHT = 18 -- the bottom of the game's list fades into its background
local LIST_BACKGROUND = "Professions-background-summarylist"
local TIP_SIZE = 14
local NAME_OFFSET = 40 -- where the name starts in a row, if the game has not laid it out yet
local LOGO = "|T" .. AM.assets .. "logo:14:14:0:0|t "
local ACCENT = { 0.97, 0.32, 0 } -- the line under the chosen tab (AuctionMaster's ember)

local TABS = { "leveling", "shopping" }

local panel -- our frame at the bottom of the RecipeList, created on install
local header, scrollBox, tabs, tabLine
local frame = {} -- the panel's background and border, left out while it is folded
local layout -- what the anchors are set to now: nil (no panel), "open" or "collapsed"
-- global object `craftPanel` (shared with CraftPanel.lua, the player's view state): { collapsed, levelingCollapsed }
-- for Classic, { panelCollapsed, tab } here
local state

-- Whether the profession window shows the panel. Its own setting, not the one for the suggestions on Classic: the
-- panel holds the shopping list as well.
AM.Settings.Define("craftPanel", false) -- on in some modes (ModePresets.lua)

function CraftList.IsEnabled()
  return AM.Settings.Get("craftPanel")
end

function CraftList.SetEnabled(enabled)
  AM.Settings.Set("craftPanel", enabled)
  CraftList.Update()
end

local function GetPage()
  return ProfessionsFrame and ProfessionsFrame.CraftingPage
end

-- The recipes to craft as the recipe ids in the order shown and the number to craft of each. A recipe that is
-- crafted on the way as well as listed is one entry.
local function ReadPlan()
  local order, amounts = {}, {}
  for _, recipe in ipairs(ShoppingList.GetCraftPlan()) do
    if not amounts[recipe.id] then
      order[#order + 1] = recipe.id
      amounts[recipe.id] = 0
    end
    amounts[recipe.id] = amounts[recipe.id] + recipe.qty
  end
  return order, amounts
end

-- The recipes of the game's list, by every recipe id of their levels (a recipe of the list may be a higher level than
-- the one the game lists). Only read.
local function FindRecipes(dataProvider)
  local byId = {}
  for _, node in dataProvider:EnumerateEntireRange() do
    local info = node:GetData().recipeInfo
    if info and info.learned and not info.favoritesInstance then
      for _ = 1, 10 do
        byId[info.recipeID] = byId[info.recipeID] or node:GetData().recipeInfo
        info = info.nextRecipeID and C_TradeSkillUI.GetRecipeInfo(info.nextRecipeID)
        if not info then
          break
        end
      end
    end
  end
  return byId
end

-- The recipe as the game lists it, by its id; one the game's list does not hold now (another expansion, filtered out
-- by the search) comes from the game directly. Nil if the character has not learned it. ids caches the recipe ids of
-- the profession.
local function FindInfo(id, byId, ids)
  local info = byId[id]
  if info then
    return info
  end
  if not ids.list then
    ids.list = {}
    for _, recipeId in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
      ids.list[recipeId] = true
    end
  end
  info = ids.list[id] and C_TradeSkillUI.GetRecipeInfo(id)
  if info and info.learned then
    return Professions.GetFirstRecipe and Professions.GetFirstRecipe(info) or info
  end
  return nil
end

-- The entries of each tab, { leveling = { { info, suggestion } }, shopping = { { info, amount } } }. Both empty for the
-- recipes of someone else.
local function Collect(page)
  local entries = { leveling = {}, shopping = {} }
  local dataProvider = page.RecipeList.ScrollBox:GetDataProvider()
  if not dataProvider or not ShoppingList.IsOwnCrafting() then
    return entries
  end
  local byId = FindRecipes(dataProvider)
  local ids = {}
  local order, amounts = ReadPlan()
  for _, id in ipairs(order) do
    local info = FindInfo(id, byId, ids)
    if info then
      table.insert(entries.shopping, { info = info, amount = amounts[id] })
    end
  end
  for _, suggestion in ipairs(AM.Leveling.GetSuggestions()) do
    local info = FindInfo(suggestion.recipe.id, byId, ids)
    if info then
      table.insert(entries.leveling, { info = info, suggestion = suggestion })
    end
  end
  return entries
end

-- The id of the recipe the game has selected, as its list has it (the first level).
local function GetSelectedId(page)
  local form = page.SchematicForm
  local info = form and form.GetRecipeInfo and form:GetRecipeInfo()
  if not info then
    return nil
  end
  local first = Professions.GetFirstRecipe and Professions.GetFirstRecipe(info) or info
  return first.recipeID
end

-- The game's row templates take a node of its list; ours only needs what they read.
local function MakeNode(data, collapsed)
  return {
    data = data,
    GetData = function()
      return data
    end,
    IsCollapsed = function()
      return collapsed
    end,
  }
end

-- Asks the game to open the recipe: its own event handler selects it (see the top of the file).
local function OpenRecipe(id)
  C_TradeSkillUI.OpenRecipe(id)
  -- The game selects at once only when the recipe's skill line is the one the window shows (or an expansion of it).
  -- On Forever the window starts on the base profession and the recipe answers with a skill line of its own, so the
  -- game parks the request until it fills its list again: the search filter set to the text it has makes it do that.
  -- From then on the window keeps that skill line.
  local skillLine, _, parentSkillLine = C_TradeSkillUI.GetTradeSkillLineForRecipe(id)
  local shown = Professions.GetProfessionInfo()
  if skillLine ~= shown.professionID and parentSkillLine ~= shown.parentProfessionID then
    local text = C_TradeSkillUI.GetRecipeItemNameFilter()
    C_TradeSkillUI.SetRecipeItemNameFilter((text and text ~= "") and text or nil)
  end
end

local function OnRowClick(self, button)
  if button ~= "LeftButton" or not self.entry then
    return
  end
  local id = self.entry.info.recipeID
  if IsModifiedClick() then
    HandleModifiedItemClick(C_TradeSkillUI.GetRecipeLink(id))
    return
  end
  if SOUNDKIT and SOUNDKIT.UI_90_BLACKSMITHING_TREEITEMCLICK then
    PlaySound(SOUNDKIT.UI_90_BLACKSMITHING_TREEITEMCLICK)
  end
  OpenRecipe(id)
end

-- The icon at the right of a suggestion, with the tooltip of what to do with the result.
local function GetTipFrame(row)
  if not row.AMTip then
    local tip = CreateFrame("Frame", nil, row)
    tip:SetSize(TIP_SIZE, TIP_SIZE)
    tip:EnableMouse(true)
    tip.icon = tip:CreateTexture(nil, "OVERLAY")
    tip.icon:SetAllPoints()
    tip:SetScript("OnEnter", function(self)
      AM.Leveling.ShowTooltip(self, self.suggestion)
    end)
    tip:SetScript("OnLeave", GameTooltip_Hide)
    row.AMTip = tip
  end
  return row.AMTip
end

-- The text at the right of a row: the amount to craft, or the cost of the reagents of a suggestion with the icon of
-- what to do with the result after it.
local function Decorate(row, entry)
  local suggestion = entry.suggestion
  local text = entry.amount and "×" .. entry.amount or suggestion and AM.FormatMoney(suggestion.cost, true)
  if row.AMTip then
    row.AMTip:Hide()
  end
  if not row.AMAmount then
    row.AMAmount = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  end
  row.AMAmount:ClearAllPoints()
  if suggestion then
    local tip = GetTipFrame(row)
    tip.suggestion = suggestion
    AM.Leveling.SetTipIcon(tip.icon, suggestion.tip)
    tip:ClearAllPoints()
    tip:SetPoint("RIGHT", -6, 0)
    tip:Show()
    row.AMAmount:SetPoint("RIGHT", tip, "LEFT", -4, 0)
  else
    row.AMAmount:SetPoint("RIGHT", -6, 0)
  end
  row.AMAmount:SetText(text or "")
  row.AMAmount:Show()
  -- keeps the name clear of it, and of the icon
  if row.Label then
    -- the name starts after the difficulty arrow, not at the left edge of the row
    local left = row.Label:GetLeft() and row:GetLeft() and row.Label:GetLeft() - row:GetLeft() or NAME_OFFSET
    -- the craftable count (" [2] ") sits behind the name and must stay clear of it too
    local count = row.Count and row.Count:IsShown() and row.Count:GetStringWidth() or 0
    -- a row not laid out yet has no width: it gets the width of our list
    local width = row:GetWidth() > 1 and row:GetWidth() or scrollBox:GetWidth()
    local room = width - left - count - row.AMAmount:GetStringWidth() - (suggestion and TIP_SIZE + 16 or 12)
    row.Label:SetWidth(math.max(0, math.min(row.Label:GetWidth(), room)))
  end
end

local function InitRow(row, element)
  if not row.AMReady then
    row:SetScript("OnClick", OnRowClick)
    row.AMReady = true
  end
  row.entry = element.entry
  row:Init(MakeNode(element.data))
  Decorate(row, element.entry)
end

-- Marks the row of the recipe the game has selected.
local function UpdateSelection()
  local page = GetPage()
  if not (scrollBox and page) then
    return
  end
  local selectedId = GetSelectedId(page)
  scrollBox:ForEachFrame(function(row)
    if row.entry then
      row:SetSelected(row.entry.info.recipeID == selectedId)
    end
  end)
end

-- Shows, folds or hides the panel and lets the game's list end above it. Only when that changes: the game lays out
-- its list anew on its next frame, in its own execution; nothing here measures the game's list.
local function SetLayout(list, wanted)
  if wanted == layout then
    return
  end
  layout = wanted
  local gameList = list.ScrollBox
  if not wanted then
    panel:Hide()
    gameList:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", LIST_RIGHT, LIST_BOTTOM)
    return
  end
  panel:SetHeight(wanted == "collapsed" and COLLAPSED_HEIGHT or PANEL_HEIGHT)
  -- folded, the header stands alone like one more category of the game's list
  for _, part in ipairs(frame) do
    part:SetShown(wanted == "open")
  end
  panel:Show()
  gameList:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", LIST_RIGHT + MARGIN, GAP)
end

local function StyleTab(tab, count, chosen)
  tab:SetText(tab.title .. " (" .. count .. ")")
  tab:SetWidth(tab:GetFontString():GetStringWidth() + 12)
  tab:SetEnabled(count > 0)
  local color = chosen and NORMAL_FONT_COLOR or count > 0 and GRAY_FONT_COLOR or DISABLED_FONT_COLOR
  tab:GetFontString():SetTextColor(color.r, color.g, color.b)
  tab.line:SetShown(chosen)
end

-- Draws the panel as the shopping list and the profession are now. Called whenever the game fills its list and
-- whenever the shopping list or the prices change.
function CraftList.Update()
  local page = GetPage()
  if not (panel and page and page.RecipeList) then
    return
  end
  if not CraftList.IsEnabled() then
    SetLayout(page.RecipeList, nil)
    return
  end
  local entries = Collect(page)
  if #entries.leveling == 0 and #entries.shopping == 0 then
    SetLayout(page.RecipeList, nil)
    return
  end
  local collapsed = state.panelCollapsed and true or false
  SetLayout(page.RecipeList, collapsed and "collapsed" or "open")
  header:Init(MakeNode({ categoryInfo = { name = LOGO .. addonName } }, collapsed))
  -- the chosen tab, or the other one while the chosen one is empty
  local shown = state.tab == "shopping" and "shopping" or "leveling"
  if #entries[shown] == 0 then
    shown = shown == "shopping" and "leveling" or "shopping"
  end
  for _, key in ipairs(TABS) do
    StyleTab(tabs[key], #entries[key], key == shown)
    tabs[key]:SetShown(not collapsed)
  end
  tabLine:SetShown(not collapsed)
  local elements = {}
  for _, entry in ipairs(entries[shown]) do
    elements[#elements + 1] = { entry = entry, data = { recipeInfo = entry.info } }
  end
  scrollBox:SetShown(not collapsed)
  scrollBox:SetDataProvider(CreateDataProvider(elements), ScrollBoxConstants.RetainScrollPosition)
  UpdateSelection()
end

local function CreateTab(key, title)
  local tab = CreateFrame("Button", nil, panel)
  tab:SetHeight(TAB_HEIGHT)
  tab:SetNormalFontObject("GameFontNormalSmall")
  tab:SetHighlightFontObject("GameFontHighlightSmall")
  tab:SetText(title)
  tab.title = title
  tab.line = tab:CreateTexture(nil, "ARTWORK")
  tab.line:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3])
  tab.line:SetHeight(2)
  tab.line:SetPoint("BOTTOMLEFT", 2, 0)
  tab.line:SetPoint("BOTTOMRIGHT", -2, 0)
  tab:SetScript("OnClick", function()
    state.tab = key
    CraftList.Update()
  end)
  return tab
end

-- Rows the game's list cuts at its bottom edge fade out instead of ending on a hard line: a strip over the edge shows
-- the list's own background, drawn at the same place as the game draws it (anchored to the whole RecipeList and
-- clipped to the strip), fully opaque at the edge and clear at the top. Our own frames, laid over the game's list.
local function CreateFade(list)
  local atlas = C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(LIST_BACKGROUND)
  if not (atlas and CreateColor) then
    return
  end
  local strip = CreateFrame("Frame", nil, panel)
  strip:SetClipsChildren(true)
  strip:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, GAP)
  strip:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", LIST_RIGHT + MARGIN, GAP)
  strip:SetHeight(FADE_HEIGHT)
  strip:SetFrameLevel(list.ScrollBox:GetFrameLevel() + 10)
  local texture = strip:CreateTexture(nil, "ARTWORK")
  texture:SetAtlas(LIST_BACKGROUND)
  texture:SetAllPoints(list)
  texture:SetGradient("VERTICAL", CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 0))
end

local function CreatePanel(list)
  panel = CreateFrame("Frame", nil, list)
  panel:SetPoint("BOTTOMLEFT", list, "BOTTOMLEFT", MARGIN, MARGIN)
  panel:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -MARGIN, MARGIN)
  panel:Hide()
  local background = panel:CreateTexture(nil, "BACKGROUND")
  frame[#frame + 1] = background
  background:SetColorTexture(0, 0, 0, 0.35)
  background:SetPoint("TOPLEFT", 2, -2)
  background:SetPoint("BOTTOMRIGHT", -2, 2)
  -- the game's inset border (its recipe list and details have it on Retail)
  if NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
    local border = CreateFrame("Frame", nil, panel, "NineSlicePanelTemplate")
    border:SetAllPoints()
    frame[#frame + 1] = border
    NineSliceUtil.ApplyLayoutByName(border, "InsetFrameTemplate")
  end

  header = CreateFrame("Button", nil, panel, "ProfessionsRecipeListCategoryTemplate")
  header:SetPoint("TOPLEFT", INSET, -INSET)
  header:SetPoint("TOPRIGHT", -INSET, -INSET)
  header:SetHeight(HEADER_HEIGHT)
  header:SetScript("OnClick", function(self, button)
    if ListHeaderMixin and ListHeaderMixin.OnClick then
      ListHeaderMixin.OnClick(self, button)
    end
    state.panelCollapsed = not state.panelCollapsed
    CraftList.Update()
  end)

  tabs = {
    leveling = CreateTab("leveling", L["LEVELING_TAB"]),
    shopping = CreateTab("shopping", L["SHOPPING_TITLE"]),
  }
  tabs.leveling:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 4, -2)
  tabs.shopping:SetPoint("LEFT", tabs.leveling, "RIGHT", 6, 0)
  -- a thin line under the tabs, the chosen tab's line sits on it
  tabLine = panel:CreateTexture(nil, "BORDER")
  tabLine:SetColorTexture(0.5, 0.4, 0.25, 0.45)
  tabLine:SetHeight(1)
  tabLine:SetPoint("TOPLEFT", INSET + 2, -(TAB_TOP + TAB_HEIGHT))
  tabLine:SetPoint("TOPRIGHT", -(INSET + 2), -(TAB_TOP + TAB_HEIGHT))

  CreateFade(list)

  scrollBox = CreateFrame("Frame", nil, panel, "WowScrollBoxList")
  scrollBox:SetPoint("TOPLEFT", INSET, -SCROLL_TOP)
  scrollBox:SetPoint("BOTTOMRIGHT", -(INSET + SCROLLBAR_ROOM), INSET)
  local scrollBar = CreateFrame("EventFrame", nil, panel, "MinimalScrollBar")
  scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
  scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)
  local view = CreateScrollBoxListLinearView(1, 1, 6, 0, SPACING)
  view:SetElementExtent(RECIPE_HEIGHT)
  view:SetElementInitializer("ProfessionsRecipeListRecipeTemplate", InitRow)
  ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
  if ScrollUtil.AddManagedScrollBarVisibilityBehavior then
    ScrollUtil.AddManagedScrollBarVisibilityBehavior(scrollBox, scrollBar)
  end
end

-- The profession window is load on demand: set up once it exists. Of the game's list only its bottom anchor is moved
-- (SetLayout); its other anchors stay as the game has them.
local function Install()
  local page = GetPage()
  local list = page and page.RecipeList
  if panel or not (list and list.ScrollBox) then
    return
  end
  state = AM.Database.GetGlobalObject("craftPanel", { collapsed = false, levelingCollapsed = false })
  CreatePanel(list)
  hooksecurefunc(list.ScrollBox, "SetDataProvider", CraftList.Update)
  list:HookScript("OnShow", CraftList.Update)
  if page.SchematicForm and page.SchematicForm.Init then
    hooksecurefunc(page.SchematicForm, "Init", UpdateSelection)
  end
  CraftList.Update()
end

if ShoppingList.IsRetail() then
  local events = CreateFrame("Frame")
  events:RegisterEvent("ADDON_LOADED")
  events:RegisterEvent("PLAYER_LOGIN")
  events:SetScript("OnEvent", Install)
  -- the intermediate products depend on the prices
  AM.Events.Register("PRICES_CHANGED", CraftList.Update)
  -- a mode switches the panel on or off
  AM.Events.Register("MODE_CHANGED", CraftList.Update)
end
