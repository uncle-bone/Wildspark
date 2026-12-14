local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name

local L = AM.L

local COGWHEEL = "Interface/Buttons/UI-OptionsButton"

-- Switches the options panel and the cogwheel button off while there are no settings to show.
local HAS_OPTIONS = true

AM.Options = {}
local Options = AM.Options

-- The pages are shown in a window of our own (AM.OptionsWindow), not in the game's settings panel: opening that panel
-- closes the auction house. The game's AddOns settings only get a canvas page with a button that opens our window.
-- Its vertical layout is deliberately not used: it adds a native "Defaults" button that can reset settings outside of
-- AuctionMaster (see CLAUDE.md).
local HAS_LAYOUT = Settings and Settings.RegisterCanvasLayoutCategory and true or false

local ASSETS = AM.assets
local DISCORD_COLOR = CreateColor(88 / 255, 101 / 255, 242 / 255) -- Discord's blurple; the logo file is white
local LINK_ICON_SIZE = 16
local CHANGELOG_ICON = "Interface\\Icons\\INV_Misc_Book_09" -- a book of the game, in every client
local MODE_BUTTON_HEIGHT, MODE_BUTTON_GAP = 40, 8

local window -- AM.OptionsWindow, built with its pages the first time it opens

-- A section header with a thin line below it.
local function CreateHeader(panel, text, anchor, x, y)
  local header = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  header:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x, y)
  header:SetText(text)
  local line = panel:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(1, 1, 1, 0.2)
  line:SetHeight(1)
  line:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -4)
  line:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  return header, line
end

-- The game's settings panel has one "Defaults" button for all pages. Its "All settings" choice resets the
-- whole game, so it is hidden while our page there is shown and put back once it is hidden (see CLAUDE.md).
local function DefaultsButton()
  local list = SettingsPanel and SettingsPanel.GetSettingsList and SettingsPanel:GetSettingsList()
  return list and list.Header and list.Header.DefaultsButton
end

local function HideDefaultsWhileShown(panel)
  panel:HookScript("OnShow", function()
    local button = DefaultsButton()
    if button then
      button:Hide()
    end
  end)
  panel:HookScript("OnHide", function()
    local button = DefaultsButton()
    if button then
      button:Show()
    end
  end)
end

-- The title of a page, with a line in the ember colors of the addon below it that fades out to the right. Returns the
-- title and the line, to put what follows below.
local function CreatePageTitle(panel, text)
  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(text)
  local ui = AM.Theme.ui
  local line = panel:CreateTexture(nil, "ARTWORK")
  line:SetHeight(2)
  line:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
  line:SetPoint("RIGHT", panel, "CENTER", 0, 0)
  AM.Widgets.GradientH(line, ui.emberStart, ui.emberEnd)
  local fade = panel:CreateTexture(nil, "ARTWORK")
  fade:SetHeight(2)
  fade:SetPoint("TOPLEFT", line, "TOPRIGHT")
  fade:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  AM.Widgets.GradientH(fade, ui.emberEnd, ui.emberEnd, 1, 0)
  return title, line
end

-- A link below the list of pages: the label (with an icon in front of it: our own, tinted with color, or one of the
-- game's icons), brighter under the mouse, in the gold-edged box of the game's dropdowns (no button art of its own).
local function CreateLink(panel, text, onClick, iconFile, color)
  local link = CreateFrame("Button", nil, panel)
  link:SetNormalFontObject("GameFontNormal")
  link:SetHighlightFontObject("GameFontHighlight")
  link:SetText(text)
  local label = link:GetFontString()
  label:ClearAllPoints()
  local width = label:GetStringWidth() + 24
  if iconFile then
    local icon = link:CreateTexture(nil, "ARTWORK")
    icon:SetSize(LINK_ICON_SIZE, LINK_ICON_SIZE)
    icon:SetPoint("LEFT", 10, 0)
    icon:SetTexture(iconFile)
    if color then
      icon:SetVertexColor(color:GetRGB())
    else
      -- an icon of the game: without its baked-in border
      icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    label:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    width = width - 2 + LINK_ICON_SIZE + 6
    link:HookScript("OnMouseDown", function()
      icon:SetPoint("LEFT", 11, -1)
    end)
    link:HookScript("OnMouseUp", function()
      icon:SetPoint("LEFT", 10, 0)
    end)
  else
    label:SetPoint("CENTER")
  end
  link:SetSize(width, 25)
  local classic = AM.Native.IsClassicSkin()
  local boxAtlas = classic and "common-dropdown-classic-textholder" or "common-dropdown-textholder"
  if AM.Native.HasAtlas(boxAtlas) then
    local box = link:CreateTexture(nil, "BACKGROUND")
    box:SetAtlas(boxAtlas)
    -- the offsets of the dropdown template of the client
    box:SetPoint("TOPLEFT", classic and -9 or -8, classic and 8 or 7)
    box:SetPoint("BOTTOMRIGHT", 8, -9)
  end
  link:SetScript("OnClick", onClick)
  return link
end

-- A button of a mode on the "General" page, in the looks of a card of the mode dialog: icon and name, the current mode
-- golden with a check mark. Its tooltip shows the card; a click on another mode switches to it (after asking, when
-- that resets settings the player changed). button:SetCurrent(current) marks it.
local function CreateModeButton(parent, id)
  local name = L["MODE_" .. strupper(id)]
  local button = CreateFrame("Button", nil, parent)
  button:SetHeight(MODE_BUTTON_HEIGHT)
  local card = AM.Native.CreateInset(button, true)
  card:SetAllPoints()

  local tint = card:CreateTexture(nil, "ARTWORK", nil, -1)
  tint:SetAllPoints()
  tint:SetColorTexture(1, 0.82, 0, 0.12)
  tint:SetBlendMode("ADD")
  local hover = card:CreateTexture(nil, "ARTWORK", nil, -2)
  hover:SetAllPoints()
  hover:SetColorTexture(1, 1, 1, 0.06)
  hover:SetBlendMode("ADD")
  hover:Hide()

  local icon = card:CreateTexture(nil, "ARTWORK")
  icon:SetSize(24, 24)
  icon:SetPoint("LEFT", 10, 0)
  icon:SetTexture(AM.ModeDialog.GetIcon(id))
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- without the icon's baked-in border
  local check = card:CreateTexture(nil, "OVERLAY")
  check:SetSize(20, 20)
  check:SetPoint("RIGHT", -6, 0)
  check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  local label = card:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  label:SetPoint("LEFT", icon, "RIGHT", 8, 0)
  label:SetPoint("RIGHT", check, "LEFT", -4, 0)
  label:SetJustifyH("LEFT")
  label:SetText(name)

  local current = false
  function button:SetCurrent(isCurrent)
    current = isCurrent
    tint:SetShown(isCurrent)
    check:SetShown(isCurrent)
    label:SetFontObject(isCurrent and "GameFontHighlight" or "GameFontNormal")
  end

  button:SetScript("OnClick", function()
    if not current then
      AM.ModeDialog.Pick(id)
    end
  end)
  button:SetScript("OnEnter", function(self)
    if not current then
      hover:Show()
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    AM.ModeDialog.AddTooltip(GameTooltip, id)
    if not current then
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(L["OPTIONS_MODE_CLICK"]:format(name), GREEN_FONT_COLOR:GetRGB())
    end
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function()
    hover:Hide()
    GameTooltip:Hide()
  end)
  return button
end

-- The "General" page: the mode, the full scan, and what AuctionMaster shows in the game's own windows, tooltips and the
-- chat.
local function CreateGeneralPanel(host)
  local panel = CreateFrame("Frame", nil, host)
  panel.name = L["OPTIONS_GENERAL"]
  local _, titleLine = CreatePageTitle(panel, L["OPTIONS_GENERAL"])

  -- The mode (AM.Mode): a button for each, the current one marked; the mode dialog compares them side by side. Below
  -- them how many settings the player changed, with the button that sets them back to the mode's values.
  local _, modeLine = CreateHeader(panel, L["OPTIONS_MODE"], titleLine, 0, -16)
  local compare = CreateFrame("Button", nil, panel)
  compare:SetNormalFontObject("GameFontNormal")
  compare:SetHighlightFontObject("GameFontHighlight")
  compare:SetText(L["OPTIONS_MODE_COMPARE"])
  compare:SetSize(compare:GetFontString():GetStringWidth(), 20)
  compare:SetPoint("BOTTOMRIGHT", modeLine, "TOPRIGHT", 0, 0)
  compare:SetScript("OnClick", function()
    AM.ModeDialog.Show()
  end)

  local modeButtons = {}
  for index, id in ipairs(AM.Mode.IDS) do
    local button = CreateModeButton(panel, id)
    if index == 1 then
      button:SetPoint("TOPLEFT", modeLine, "BOTTOMLEFT", 0, -10)
    else
      button:SetPoint("LEFT", modeButtons[index - 1], "RIGHT", MODE_BUTTON_GAP, 0)
    end
    modeButtons[index] = button
    modeButtons[id] = button
  end
  -- the three share the width of the page
  local function SizeModeButtons(width)
    local each = (width - 32 - (#AM.Mode.IDS - 1) * MODE_BUTTON_GAP) / #AM.Mode.IDS
    for index = 1, #AM.Mode.IDS do
      modeButtons[index]:SetWidth(math.max(each, 1))
    end
  end
  panel:HookScript("OnSizeChanged", function(_, width)
    SizeModeButtons(width)
  end)

  local modeReset = AM.Widgets.CreateButton(panel, L["MODE_RESET"], false, function()
    AM.ModeDialog.Pick(AM.Mode.GetCurrent())
  end)
  modeReset:SetPoint("TOPRIGHT", modeButtons[#AM.Mode.IDS], "BOTTOMRIGHT", 0, -8)
  local modeState = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  modeState:SetPoint("TOPLEFT", modeButtons[1], "BOTTOMLEFT", 2, -8)
  modeState:SetPoint("TOPRIGHT", modeReset, "TOPLEFT", -12, 0)
  modeState:SetHeight(22)
  modeState:SetJustifyH("LEFT")

  local function RefreshMode()
    local current = AM.Mode.GetCurrent()
    for _, id in ipairs(AM.Mode.IDS) do
      modeButtons[id]:SetCurrent(id == current)
    end
    local count = AM.Mode.CountModified()
    if count > 0 then
      modeState:SetFontObject("GameFontHighlight")
      modeState:SetText(L["OPTIONS_MODE_MODIFIED"]:format(count))
      modeReset:Show()
    else
      modeState:SetFontObject("GameFontDisable")
      modeState:SetText(L["OPTIONS_MODE_CLEAN"])
      modeReset:Hide()
    end
  end

  -- Whether the full scan starts by itself when the auction house opens (off by default).
  local scanHeader = CreateHeader(panel, L["OPTIONS_SCAN"], modeState, -2, -16)
  local autoScanCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
  autoScanCheck:SetPoint("TOPLEFT", scanHeader, "BOTTOMLEFT", -4, -16)
  local autoScanLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  autoScanLabel:SetPoint("LEFT", autoScanCheck, "RIGHT", 4, 0)
  autoScanLabel:SetText(L["OPTIONS_AUTO_SCAN"])
  autoScanCheck:SetScript("OnClick", function(self)
    AM.Scan.SetAutoEnabled(self:GetChecked())
  end)
  autoScanCheck:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["OPTIONS_AUTO_SCAN"], 1, 1, 1)
    GameTooltip:AddLine(L["OPTIONS_AUTO_SCAN_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  autoScanCheck:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  -- Whether a sound plays when the full scan is done (on by default).
  local soundCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
  soundCheck:SetPoint("TOPLEFT", autoScanCheck, "BOTTOMLEFT", 0, -4)
  local soundLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  soundLabel:SetPoint("LEFT", soundCheck, "RIGHT", 4, 0)
  soundLabel:SetText(L["OPTIONS_SCAN_SOUND"])
  soundCheck:SetScript("OnClick", function(self)
    AM.Scan.SetSoundEnabled(self:GetChecked())
  end)
  soundCheck:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["OPTIONS_SCAN_SOUND"], 1, 1, 1)
    GameTooltip:AddLine(L["OPTIONS_SCAN_SOUND_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  soundCheck:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  local tooltipHeader = CreateHeader(panel, L["OPTIONS_TOOLTIP"], soundCheck, 4, -16)

  -- How much market data item tooltips show.
  local tooltipLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  tooltipLabel:SetPoint("TOPLEFT", tooltipHeader, "BOTTOMLEFT", 0, -24)
  tooltipLabel:SetText(L["OPTIONS_MARKET_TOOLTIP"])
  local tooltipDropdown = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
  tooltipDropdown:SetWidth(120)
  tooltipDropdown:SetPoint("LEFT", tooltipLabel, "RIGHT", 12, 0)
  tooltipDropdown:SetupMenu(function(_, root)
    for _, mode in ipairs(AM.Tooltip.MARKET_MODES) do
      root:CreateRadio(L["OPTIONS_MARKET_TOOLTIP_" .. strupper(mode)], function()
        return AM.Tooltip.GetMarketMode() == mode
      end, function()
        AM.Tooltip.SetMarketMode(mode)
      end)
    end
  end)
  tooltipDropdown:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["OPTIONS_MARKET_TOOLTIP"], 1, 1, 1)
    GameTooltip:AddLine(L["OPTIONS_MARKET_TOOLTIP_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  tooltipDropdown:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  -- Whether the tooltip shows stack or single item prices (Alt shows the other kind).
  local priceLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  priceLabel:SetPoint("TOPLEFT", tooltipLabel, "BOTTOMLEFT", 0, -28)
  priceLabel:SetText(L["OPTIONS_PRICE_TOOLTIP"])
  -- The dropdowns of the group start at the same distance, behind the widest label.
  local dropdownOffset = math.max(tooltipLabel:GetStringWidth(), priceLabel:GetStringWidth()) + 12
  tooltipDropdown:ClearAllPoints()
  tooltipDropdown:SetPoint("LEFT", tooltipLabel, "LEFT", dropdownOffset, 0)
  local priceDropdown = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
  priceDropdown:SetWidth(120)
  priceDropdown:SetPoint("LEFT", priceLabel, "LEFT", dropdownOffset, 0)
  priceDropdown:SetupMenu(function(_, root)
    for _, mode in ipairs(AM.Tooltip.PRICE_MODES) do
      root:CreateRadio(L["OPTIONS_PRICE_TOOLTIP_" .. strupper(mode)], function()
        return AM.Tooltip.GetPriceMode() == mode
      end, function()
        AM.Tooltip.SetPriceMode(mode)
      end)
    end
  end)
  priceDropdown:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["OPTIONS_PRICE_TOOLTIP"], 1, 1, 1)
    GameTooltip:AddLine(L["OPTIONS_PRICE_TOOLTIP_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  priceDropdown:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  -- Whether the tooltip lists what disenchanting the item yields.
  local disenchantCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
  disenchantCheck:SetPoint("TOPLEFT", priceLabel, "BOTTOMLEFT", -4, -16)
  local disenchantLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  disenchantLabel:SetPoint("LEFT", disenchantCheck, "RIGHT", 4, 0)
  disenchantLabel:SetText(L["OPTIONS_DISENCHANT_TOOLTIP"])
  disenchantCheck:SetScript("OnClick", function(self)
    AM.Disenchant.SetTooltipEnabled(self:GetChecked())
  end)
  disenchantCheck:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["OPTIONS_DISENCHANT_TOOLTIP"], 1, 1, 1)
    GameTooltip:AddLine(L["OPTIONS_DISENCHANT_TOOLTIP_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  disenchantCheck:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  -- a setting of the mode changed by hand marks it as modified
  for _, check in ipairs({ autoScanCheck, disenchantCheck }) do
    check:HookScript("OnClick", RefreshMode)
  end

  -- How much AuctionMaster writes to the chat.
  local chatHeader = CreateHeader(panel, L["OPTIONS_CHAT"], disenchantCheck, 4, -16)
  local chatLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  chatLabel:SetPoint("TOPLEFT", chatHeader, "BOTTOMLEFT", 0, -24)
  chatLabel:SetText(L["OPTIONS_CHAT_LEVEL"])
  local chatDropdown = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
  chatDropdown:SetWidth(120)
  chatDropdown:SetPoint("LEFT", chatLabel, "RIGHT", 12, 0)
  chatDropdown:SetupMenu(function(_, root)
    for _, level in ipairs(AM.Chat.LEVELS) do
      -- each choice explains itself in a tooltip of its own
      local radio = root:CreateRadio(L["OPTIONS_CHAT_LEVEL_" .. strupper(level)], function()
        return AM.Chat.GetLevel() == level
      end, function()
        AM.Chat.SetLevel(level)
      end)
      radio:SetTooltip(function(tooltip)
        GameTooltip_AddNormalLine(tooltip, L["OPTIONS_CHAT_LEVEL_" .. strupper(level) .. "_TOOLTIP"])
      end)
    end
  end)

  local function Refresh()
    SizeModeButtons(panel:GetWidth())
    autoScanCheck:SetChecked(AM.Scan.IsAutoEnabled())
    soundCheck:SetChecked(AM.Scan.IsSoundEnabled())
    disenchantCheck:SetChecked(AM.Disenchant.IsTooltipEnabled())
    RefreshMode()
    tooltipDropdown:GenerateMenu()
    priceDropdown:GenerateMenu()
    chatDropdown:GenerateMenu()
  end
  panel:SetScript("OnShow", Refresh)
  -- a mode picked in the dialog while the page is open shows its values at once
  AM.Events.Register("MODE_CHANGED", function()
    if panel:IsVisible() then
      Refresh()
    end
  end)

  panel:Hide()
  return panel
end

-- The "Professions" page: what AuctionMaster adds to the game's profession window, and where the shopping list is
-- shown.
local function CreateProfessionsPanel(host)
  local panel = CreateFrame("Frame", nil, host)
  panel.name = L["OPTIONS_PROFESSIONS"]
  local _, titleLine = CreatePageTitle(panel, L["OPTIONS_PROFESSIONS"])

  -- Whether the Recipes tab is shown in the auction house, at the top like the tab of the "Ledger" page.
  local recipesCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
  recipesCheck:SetPoint("TOPLEFT", titleLine, "BOTTOMLEFT", -4, -12)
  local recipesLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  recipesLabel:SetPoint("LEFT", recipesCheck, "RIGHT", 4, 0)
  recipesLabel:SetText(L["OPTIONS_RECIPES_TAB"])
  recipesCheck:SetScript("OnClick", function(self)
    AM.MainWindow.SetTabShown("recipes", self:GetChecked())
  end)
  recipesCheck:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["OPTIONS_RECIPES_TAB"], 1, 1, 1)
    GameTooltip:AddLine(L["OPTIONS_RECIPES_TAB_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  recipesCheck:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  -- What AuctionMaster adds to the game's profession window.
  local professionHeader = CreateHeader(panel, L["OPTIONS_PROFESSION"], recipesCheck, 4, -16)
  local levelingCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
  levelingCheck:SetPoint("TOPLEFT", professionHeader, "BOTTOMLEFT", -4, -16)
  local levelingLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  levelingLabel:SetPoint("LEFT", levelingCheck, "RIGHT", 4, 0)
  -- Retail and Forever show our panel in the window (CraftList.lua), Classic the suggestions in its list (CraftPanel.lua)
  local craftPanel = AM.ShoppingList.IsRetail()
  local levelingKey = craftPanel and "OPTIONS_CRAFT_PANEL" or "OPTIONS_LEVELING"
  local levelingModule = craftPanel and AM.CraftList or AM.Leveling
  levelingLabel:SetText(L[levelingKey])
  levelingCheck:SetScript("OnClick", function(self)
    levelingModule.SetEnabled(self:GetChecked())
  end)
  levelingCheck:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L[levelingKey], 1, 1, 1)
    GameTooltip:AddLine(L[levelingKey .. "_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  levelingCheck:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  -- Where the shopping list is shown outside the auction house: below the quest tracker, standing alone or not at all.
  local shoppingHeader = CreateHeader(panel, L["SHOPPING_TITLE"], levelingCheck, 4, -16)
  local trackerLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  trackerLabel:SetPoint("TOPLEFT", shoppingHeader, "BOTTOMLEFT", 0, -24)
  trackerLabel:SetText(L["OPTIONS_TRACKER_MODE"])
  local trackerDropdown = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
  trackerDropdown:SetWidth(180)
  trackerDropdown:SetPoint("LEFT", trackerLabel, "RIGHT", 12, 0)
  trackerDropdown:SetupMenu(function(_, root)
    for _, mode in ipairs(AM.ShoppingTracker.MODES) do
      root:CreateRadio(L["OPTIONS_TRACKER_MODE_" .. strupper(mode)], function()
        return AM.ShoppingTracker.GetMode() == mode
      end, function()
        AM.ShoppingTracker.SetMode(mode)
      end)
    end
  end)
  trackerDropdown:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["OPTIONS_TRACKER_MODE"], 1, 1, 1)
    GameTooltip:AddLine(L["OPTIONS_TRACKER_MODE_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  trackerDropdown:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  local function Refresh()
    levelingCheck:SetChecked(levelingModule.IsEnabled())
    recipesCheck:SetChecked(AM.MainWindow.IsTabShown("recipes"))
    trackerDropdown:GenerateMenu()
  end
  panel:SetScript("OnShow", Refresh)
  -- a mode picked in the dialog while the page is open shows its values at once
  AM.Events.Register("MODE_CHANGED", function()
    if panel:IsVisible() then
      Refresh()
    end
  end)

  panel:Hide()
  return panel
end

-- The popup texts are set in OnReady below, as the language is only known once the saved variables are loaded.

-- Resets only the market price percentages of AuctionMaster, after asking.
StaticPopupDialogs["AUCTIONMASTER_RESET_MARKET"] = {
  text = "",
  button1 = YES,
  button2 = NO,
  OnAccept = function()
    AM.ItemStore.ResetPercents()
    if AM.Options.RefreshMarket then
      AM.Options.RefreshMarket()
    end
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
}

-- Deletes only the gathered market prices of the current faction, after asking.
StaticPopupDialogs["AUCTIONMASTER_RESET_MARKET_PRICES"] = {
  text = "",
  button1 = YES,
  button2 = NO,
  OnAccept = function()
    AM.ItemStore.ResetMarketPrices()
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
}

-- Deletes only the ledger of the current faction, after asking.
StaticPopupDialogs["AUCTIONMASTER_RESET_LEDGER"] = {
  text = "",
  button1 = YES,
  button2 = NO,
  OnAccept = function()
    AM.Ledger.Reset()
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  showAlert = true,
}

-- The game opens its popups near the top of the screen, far from the options. Ours is moved to the middle of the
-- options window and above it. Only this one popup frame is changed, while it is showing our dialog; the game
-- positions it again the next time it shows anything.
local function ShowConfirm(dialog)
  local popup = StaticPopup_Show(dialog)
  local frame = AM.OptionsWindow.GetFrame()
  if popup and frame then
    popup:ClearAllPoints()
    popup:SetPoint("CENTER", frame, "CENTER")
    popup:Raise()
  end
end

-- Number inputs on a page of ours. Returns CreateNumberRow(anchor, x, y, labelKey, maxLetters, suffixText, get, set),
-- AlignInputs() (call once all rows exist) and RefreshAll().
local function CreateNumberRows(panel)
  local refreshers, labels, inputs = {}, {}, {}
  -- A label with a numeric input right of it below anchor; get() returns the shown value and set(value)
  -- stores a typed one. The inputs are lined up in a column below.
  local function CreateNumberRow(anchor, x, y, labelKey, maxLetters, suffixText, get, set)
    local label = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x, y)
    label:SetText(L[labelKey])

    local input = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    input:SetSize(maxLetters > 2 and 48 or 40, 20)
    input:SetAutoFocus(false)
    input:SetNumeric(true)
    input:SetMaxLetters(maxLetters)
    input:SetJustifyH("CENTER")
    local suffix = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    suffix:SetPoint("LEFT", input, "RIGHT", 4, 0)
    suffix:SetText(suffixText)

    local function Refresh()
      input:SetText(tostring(get()))
      input:SetCursorPosition(0)
    end
    local function Commit()
      local value = tonumber(input:GetText())
      if value then
        set(value)
      end
      Refresh()
    end
    input:SetScript("OnEnterPressed", function(self)
      Commit()
      self:ClearFocus()
    end)
    input:SetScript("OnEditFocusLost", Commit)
    input:SetScript("OnEscapePressed", function(self)
      Refresh()
      self:ClearFocus()
    end)
    input:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(L[labelKey], 1, 1, 1)
      GameTooltip:AddLine(L[labelKey .. "_TOOLTIP"], nil, nil, nil, true)
      GameTooltip:Show()
    end)
    input:SetScript("OnLeave", function()
      GameTooltip:Hide()
    end)

    refreshers[#refreshers + 1] = Refresh
    labels[#labels + 1] = label
    inputs[#inputs + 1] = input
    return label
  end

  -- The inputs form a column right of the longest label.
  local function AlignInputs()
    local labelWidth = 0
    for _, label in ipairs(labels) do
      labelWidth = math.max(labelWidth, label:GetStringWidth())
    end
    for i, input in ipairs(inputs) do
      input:SetPoint("LEFT", labels[i], "LEFT", labelWidth + 16, 0)
    end
  end

  local function RefreshAll()
    for _, Refresh in ipairs(refreshers) do
      Refresh()
    end
  end
  return CreateNumberRow, AlignInputs, RefreshAll
end

-- The "Market price" page: one percentage input per entry of ItemStore.GROUPS, then the numbers of ItemStore.NUMBERS.
local function CreateMarketPanel(host)
  local panel = CreateFrame("Frame", nil, host)
  panel.name = L["OPTIONS_MARKET_PRICE"]

  local _, titleLine = CreatePageTitle(panel, L["OPTIONS_MARKET_PRICE"])

  local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  hint:SetPoint("TOPLEFT", titleLine, "BOTTOMLEFT", 0, -12)
  hint:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  hint:SetJustifyH("LEFT")
  hint:SetText(L["OPTIONS_MARKET_HINT"])

  local CreateNumberRow, AlignInputs, RefreshAll = CreateNumberRows(panel)

  local anchor = hint
  for _, group in ipairs(AM.ItemStore.GROUPS) do
    anchor = CreateNumberRow(anchor, 0, -16, "OPTIONS_GROUP_" .. strupper(group.id), 2, "%",
      function() return AM.ItemStore.GetPercent(group) end,
      function(value) AM.ItemStore.SetPercent(group, value) end)
  end

  -- The settings that are not about the market price itself.
  local _, line = CreateHeader(panel, L["OPTIONS_PRICES_FILTERS"], anchor, 0, -24)
  anchor = CreateNumberRow(line, 0, -12, "OPTIONS_FRESH_MINUTES", 3, L["OPTIONS_MINUTES"],
    function() return AM.ItemStore.GetNumber("freshMinutes") end,
    function(value) AM.ItemStore.SetNumber("freshMinutes", value) end)
  anchor = CreateNumberRow(anchor, 0, -16, "OPTIONS_RARE_COUNT", 2, L["OPTIONS_PER_SCAN"],
    function() return AM.ItemStore.GetNumber("rareCount") end,
    function(value) AM.ItemStore.SetNumber("rareCount", value) end)

  AlignInputs()

  -- Only the settings above are reset, nothing else, and only after confirming.
  local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  resetButton:SetSize(190, 22)
  resetButton:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -24)
  resetButton:SetText(L["OPTIONS_RESET"])
  resetButton:SetScript("OnClick", function()
    ShowConfirm("AUCTIONMASTER_RESET_MARKET")
  end)

  local resetPricesButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  resetPricesButton:SetSize(160, 22)
  resetPricesButton:SetPoint("LEFT", resetButton, "RIGHT", 8, 0)
  resetPricesButton:SetText(L["OPTIONS_RESET_PRICES"])
  resetPricesButton:SetScript("OnClick", function()
    ShowConfirm("AUCTIONMASTER_RESET_MARKET_PRICES")
  end)

  Options.RefreshMarket = RefreshAll
  panel:SetScript("OnShow", RefreshAll)
  panel:Hide()
  return panel
end

-- The "Sell" page.
local function CreateSellPanel(host)
  local panel = CreateFrame("Frame", nil, host)
  panel.name = L["OPTIONS_SELL"]

  local _, titleLine = CreatePageTitle(panel, L["OPTIONS_SELL"])

  local CreateNumberRow, AlignInputs, RefreshAll = CreateNumberRows(panel)
  local anchor = CreateNumberRow(titleLine, 0, -16, "OPTIONS_MARGIN", 3, "%",
    function() return AM.SellSettings.GetNumber("noCompetitionMargin") end,
    function(value) AM.SellSettings.SetNumber("noCompetitionMargin", value) end)

  anchor = CreateNumberRow(anchor, 0, -16, "OPTIONS_DEFAULT_UNDERCUT", 2, "%",
    function() return AM.SellSettings.GetNumber("defaultUndercut") end,
    function(value) AM.SellSettings.SetNumber("defaultUndercut", value) end)

  -- How bad an undercut in the Auctions view is: fine (not marked), warning (orange), above that too much (red).
  local _, line = CreateHeader(panel, L["OPTIONS_UNDERCUT"], anchor, 0, -24)
  local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  hint:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -8)
  hint:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  hint:SetJustifyH("LEFT")
  hint:SetText(L["OPTIONS_UNDERCUT_HINT"])
  anchor = hint
  for _, row in ipairs({
    { "OPTIONS_UNDERCUT_AUCTIONS_OK", "undercutAuctionsOk", "OPTIONS_UNDERCUT_AUCTIONS" },
    { "OPTIONS_UNDERCUT_AUCTIONS_WARN", "undercutAuctionsWarn", "OPTIONS_UNDERCUT_AUCTIONS" },
    { "OPTIONS_UNDERCUT_PERCENT_OK", "undercutPercentOk", "OPTIONS_UNDERCUT_PERCENT" },
    { "OPTIONS_UNDERCUT_PERCENT_WARN", "undercutPercentWarn", "OPTIONS_UNDERCUT_PERCENT" },
  }) do
    anchor = CreateNumberRow(anchor, 0, -12, row[1], 3, L[row[3]],
      function() return AM.SellSettings.GetNumber(row[2]) end,
      function(value) AM.SellSettings.SetNumber(row[2], value) end)
  end
  AlignInputs()

  panel:SetScript("OnShow", RefreshAll)
  panel:Hide()
  return panel
end

-- The "Ledger" page.
local function CreateLedgerPanel(host)
  local panel = CreateFrame("Frame", nil, host)
  panel.name = L["OPTIONS_LEDGER"]

  local _, titleLine = CreatePageTitle(panel, L["OPTIONS_LEDGER"])

  -- Whether the ledger has its tab in the auction house; the bookings go on either way.
  local tabCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
  tabCheck:SetPoint("TOPLEFT", titleLine, "BOTTOMLEFT", -4, -12)
  local tabLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  tabLabel:SetPoint("LEFT", tabCheck, "RIGHT", 4, 0)
  tabLabel:SetText(L["OPTIONS_SHOW_TAB"])
  tabCheck:SetScript("OnClick", function(self)
    AM.MainWindow.SetTabShown("ledger", self:GetChecked())
  end)
  tabCheck:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["OPTIONS_SHOW_TAB"], 1, 1, 1)
    GameTooltip:AddLine(L["OPTIONS_LEDGER_TAB_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  tabCheck:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  -- How many days every entry is kept before it is combined into its day.
  local keepLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  keepLabel:SetPoint("TOPLEFT", tabCheck, "BOTTOMLEFT", 4, -16)
  keepLabel:SetText(L["OPTIONS_LEDGER_KEEP"])
  local keepDropdown = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
  keepDropdown:SetWidth(120)
  keepDropdown:SetPoint("LEFT", keepLabel, "RIGHT", 12, 0)
  keepDropdown:SetupMenu(function(_, root)
    for _, days in ipairs(AM.Ledger.KEEP_DAYS) do
      root:CreateRadio(L["OPTIONS_LEDGER_DAYS"]:format(days), function()
        return AM.Ledger.GetKeepDays() == days
      end, function()
        AM.Ledger.SetKeepDays(days)
      end)
    end
  end)
  keepDropdown:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["OPTIONS_LEDGER_KEEP"], 1, 1, 1)
    GameTooltip:AddLine(L["OPTIONS_LEDGER_KEEP_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  keepDropdown:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  -- Only the ledger of the current faction is cleared, and only after confirming.
  local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  resetButton:SetSize(190, 22)
  resetButton:SetPoint("TOPLEFT", keepLabel, "BOTTOMLEFT", 0, -24)
  resetButton:SetText(L["OPTIONS_RESET_LEDGER"])
  resetButton:SetScript("OnClick", function()
    ShowConfirm("AUCTIONMASTER_RESET_LEDGER")
  end)

  local function Refresh()
    tabCheck:SetChecked(AM.MainWindow.IsTabShown("ledger"))
    keepDropdown:GenerateMenu()
  end
  panel:SetScript("OnShow", Refresh)
  panel:Hide()
  return panel
end

-- Our page in the game's AddOns settings: logo, name and a button that opens our window above the settings panel,
-- which stays open behind it.
local function CreateSettingsPage()
  local panel = CreateFrame("Frame", nil, SettingsPanel)
  panel.name = addonName

  local logo = panel:CreateTexture(nil, "ARTWORK")
  logo:SetSize(36, 36)
  logo:SetPoint("TOPLEFT", 16, -16)
  logo:SetTexture(ASSETS .. "logo")

  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
  title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
  title:SetText(addonName)

  local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  hint:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -12)
  hint:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  hint:SetJustifyH("LEFT")
  hint:SetText(L["OPTIONS_WINDOW_HINT"])

  local openButton = AM.Widgets.CreateButton(panel, L["OPTIONS_OPEN"], false, function()
    Options.Open()
  end)
  openButton:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 4, -24)

  panel:Hide()
  HideDefaultsWhileShown(panel)
  return panel
end

-- The window with all pages, built the first time it is needed: "General" first, the others alphabetically in the
-- language of the client.
local function GetWindow()
  if not window then
    window = AM.OptionsWindow
    window.Create()
    local host = window.GetHost()
    window.AddPage("general", CreateGeneralPanel(host))
    local subpages = {
      { "market", CreateMarketPanel(host) },
      { "sell", CreateSellPanel(host) },
      { "ledger", CreateLedgerPanel(host) },
      { "professions", CreateProfessionsPanel(host) },
    }
    table.sort(subpages, function(a, b)
      return strcmputf8i(a[2].name, b[2].name) < 0
    end)
    for _, subpage in ipairs(subpages) do
      window.AddPage(subpage[1], subpage[2])
    end
  end
  return window
end

function Options.Open()
  if HAS_OPTIONS then
    GetWindow().Show()
  end
end

function Options.Toggle()
  if HAS_OPTIONS then
    GetWindow().Toggle()
  end
end

-- Adds the cogwheel next to the close button of the frame (the auction house), once.
function Options.CreateButton(parent)
  if not HAS_OPTIONS or not parent or parent.AuctionMasterOptionsButton then
    return
  end
  local cogwheel = AM.Native.CreateTitleButton(parent)
  parent.AuctionMasterOptionsButton = cogwheel -- also where the handles of the side panels line up
  local close = parent.CloseButton
  if close then
    cogwheel:SetPoint("RIGHT", close, "LEFT", AM.Native.TitleButtonNudge(), 0)
  else
    cogwheel:SetPoint("TOPRIGHT", -26, -4)
  end
  cogwheel.icon:SetTexture(COGWHEEL)
  cogwheel:SetScript("OnClick", Options.Toggle)
  cogwheel:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["TOOLTIP_OPEN_OPTIONS"])
    GameTooltip:Show()
  end)
  cogwheel:HookScript("OnLeave", function()
    GameTooltip:Hide()
  end)
end

-- Everything with texts is built once the language is known (see AM.Locale).
AM.Locale.OnReady(function()
  StaticPopupDialogs["AUCTIONMASTER_RESET_MARKET"].text = L["OPTIONS_RESET_CONFIRM"]
  StaticPopupDialogs["AUCTIONMASTER_RESET_MARKET_PRICES"].text = L["OPTIONS_RESET_PRICES_CONFIRM"]
  StaticPopupDialogs["AUCTIONMASTER_RESET_LEDGER"].text = L["OPTIONS_RESET_LEDGER_CONFIRM"]
  if HAS_OPTIONS and HAS_LAYOUT and SettingsPanel and Settings.RegisterAddOnCategory and not AM.embedded then
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(CreateSettingsPage(), addonName))
  end
end)
