local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name

local L = AM.L

-- The mode dialog: asks once how the player uses the auction house and applies the mode picked (AM.Mode). Shown
-- the first time the auction house opens after AuctionMaster is installed or updated to a version with modes,
-- for every player alike, and again from the options, the only place to change the mode later. Closing it changes
-- nothing: a player who never picked one stays in the default mode (AM.Mode.DEFAULT), one who changed settings keeps
-- them. The global object "modeDialog" remembers that it was shown: the same question for the whole account, like the
-- other preferences.
AM.ModeDialog = {}
local ModeDialog = AM.ModeDialog
local Widgets = AM.Widgets

local WIDTH, HEIGHT = 720, 412
local CARD_GAP = 12
local SIDE = 16
local CARD_HEIGHT = 248

local ICONS = {
  adventurer = "Interface\\Icons\\INV_Misc_Bag_08",
  crafter = "Interface\\Icons\\Trade_BlackSmithing",
  trader = "Interface\\Icons\\INV_Misc_Coin_02",
}
local frame
local buttons = {} -- the choose button of each card, by mode id
local cards = {} -- the card of each mode, by mode id
local hint -- below the cards: what closing keeps

-- What a mode adds, as its card and its tooltip in the options show it: a list of { text, marker }, the marker being
-- the golden "+" in front of a feature. Every mode after the first starts with a golden "All of <previous mode>"
-- without marker: each preset holds all of the one before (ModePresets.lua), and without that line the modes read as
-- a choice that always misses something.
local function FeatureLines(id)
  local lines = {}
  for index = 2, #AM.Mode.IDS do
    if AM.Mode.IDS[index] == id then
      lines[1] = { Widgets.Color(AM.Theme.ui.gold,
        L["MODE_INCLUDES"]:format(L["MODE_" .. strupper(AM.Mode.IDS[index - 1])])) }
    end
  end
  for feature in string.gmatch(L["MODE_" .. strupper(id) .. "_FEATURES"], "[^\n]+") do
    lines[#lines + 1] = { feature, Widgets.Color(AM.Theme.ui.gold, "+") }
  end
  return lines
end

-- The feature lines below the separator of a card, one text each, so a wrapped line stays indented behind its "+".
local function CreateFeatures(card, id, anchor, width)
  local previous, previousLeft
  for _, line in ipairs(FeatureLines(id)) do
    local text = Widgets.CreateText(card, "GameFontHighlightSmall", "LEFT")
    local left = 0
    if line[2] then
      local marker = Widgets.CreateText(card, "GameFontHighlightSmall", "LEFT")
      marker:SetText(line[2])
      left = marker:GetStringWidth() + 4
      marker:SetPoint("TOPLEFT", text, "TOPLEFT", -left, 0)
    end
    if previous then
      text:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", left - previousLeft, -3)
    else
      text:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", left, -8)
    end
    text:SetWidth(width - left)
    text:SetSpacing(3)
    text:SetText(line[1])
    previous, previousLeft = text, left
  end
end

local function CreateCard(parent, id, width)
  local card = AM.Native.CreateInset(parent, true)
  card:SetSize(width, CARD_HEIGHT)

  local icon = card:CreateTexture(nil, "ARTWORK")
  icon:SetSize(36, 36)
  icon:SetPoint("TOP", 0, -14)
  icon:SetTexture(ICONS[id])

  -- the current mode: a golden tint over the whole card, and a star when the player changed some of its settings
  card.tint = card:CreateTexture(nil, "ARTWORK", nil, -1)
  card.tint:SetAllPoints()
  card.tint:SetColorTexture(1, 0.82, 0, 0.12)
  card.tint:SetBlendMode("ADD")
  card.modified = CreateFrame("Frame", nil, card)
  card.modified:SetSize(32, 32)
  card.modified:SetPoint("TOPRIGHT", -6, -6)
  local star = Widgets.CreateText(card.modified, "GameFontNormalHuge", "CENTER")
  star:SetFont("Fonts/FRIZQT__.TTF", 44, "OUTLINE")
  -- the glyph sits high in its line, so it is pulled down into the middle of the frame
  star:SetPoint("CENTER", 0, -10)
  star:SetText("*")
  card.modified:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["MODE_MODIFIED_TITLE"], 1, 1, 1)
    GameTooltip:AddLine(L["MODE_MODIFIED_TOOLTIP"], nil, nil, nil, true)
    GameTooltip:Show()
  end)
  card.modified:SetScript("OnLeave", GameTooltip_Hide)

  local name = Widgets.CreateText(card, "GameFontNormalLarge", "CENTER")
  name:SetPoint("TOP", icon, "BOTTOM", 0, -8)
  name:SetText(L["MODE_" .. strupper(id)])

  local text = Widgets.CreateText(card, "GameFontHighlightSmall", "CENTER")
  text:SetPoint("TOP", name, "BOTTOM", 0, -6)
  text:SetWidth(width - 24)
  text:SetText(L["MODE_" .. strupper(id) .. "_TEXT"])

  local line = card:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(1, 1, 1, 0.2)
  line:SetHeight(1)
  line:SetPoint("TOPLEFT", 12, -120)
  line:SetPoint("TOPRIGHT", -12, -120)

  CreateFeatures(card, id, line, width - 24)

  local button = Widgets.CreateButton(card, L["MODE_PICK"], false, function()
    ModeDialog.Pick(id)
  end)
  button:SetPoint("BOTTOMLEFT", 12, 12)
  button:SetPoint("BOTTOMRIGHT", -12, 12)
  buttons[id] = button
  cards[id] = card
  return card
end

local function CreateWindow()
  local inner
  -- only shown once, so it does not remember where it was moved to
  frame, inner = Widgets.CreatePortraitFrame(addonName, function() end)
  frame:SetSize(WIDTH, HEIGHT)
  -- Above the game's settings window (HIGH). In the strata of the options window (DIALOG), from where it is opened as
  -- well, and raised above it; the confirmation of a pick, a popup of the game in DIALOG too, is raised above it in turn.
  frame:SetFrameStrata("DIALOG")
  frame:SetToplevel(true)

  -- right of the portrait, which reaches into the content
  local title = Widgets.CreateText(inner, "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", AM.MainWindow.PortraitInset() + 20, -14)
  title:SetText(L["MODE_TITLE"])

  local intro = Widgets.CreateText(inner, "GameFontHighlight")
  intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
  intro:SetPoint("RIGHT", inner, "RIGHT", -SIDE, 0)
  intro:SetText(L["MODE_INTRO"])

  local width = (WIDTH - 14 - 2 * SIDE - 2 * CARD_GAP) / 3
  local previous
  for _, id in ipairs(AM.Mode.IDS) do
    local card = CreateCard(inner, id, width)
    if previous then
      card:SetPoint("TOPLEFT", previous, "TOPRIGHT", CARD_GAP, 0)
    else
      card:SetPoint("BOTTOMLEFT", SIDE, 36)
    end
    previous = card
  end

  hint = Widgets.CreateText(inner, "GameFontDisableSmall", "CENTER")
  hint:SetPoint("BOTTOMLEFT", SIDE, 14)
  hint:SetPoint("BOTTOMRIGHT", -SIDE, 14)

  Widgets.CloseOnEscape(frame, addonName .. "ModeDialog")
  frame:Hide()
end

-- The button of the current mode is greyed out, unless the player changed some of its settings: then it resets them
-- (after confirming), which the hint points out.
local function MarkCurrent()
  local current = AM.Mode.GetCurrent()
  local modified = AM.Mode.IsModified()
  for id, button in pairs(buttons) do
    if id == current and modified then
      button:SetText(L["MODE_RESET"])
    elseif id == current then
      -- disabled: it says why instead of a "Choose" that cannot be clicked
      button:SetText(L["MODE_ACTIVE"])
    else
      button:SetText(L["MODE_PICK"])
    end
    button:SetEnabled(id ~= current or modified)
    cards[id].tint:SetShown(id == current)
    cards[id].modified:SetShown(id == current and modified)
  end
  local name = L["MODE_" .. strupper(current)]
  if modified then
    hint:SetFontObject("GameFontNormalSmall")
    hint:SetText(L["MODE_CLOSE_HINT_MODIFIED"]:format(name))
  else
    hint:SetFontObject("GameFontDisableSmall")
    hint:SetText(L["MODE_CLOSE_HINT"]:format(name))
  end
end

-- The icon of a mode (a file of the game), also shown on the mode buttons in the options.
function ModeDialog.GetIcon(id)
  return ICONS[id]
end

-- Fills a tooltip with what the card of a mode shows: its name, what it is for and what it adds.
function ModeDialog.AddTooltip(tooltip, id)
  tooltip:SetText(L["MODE_" .. strupper(id)], 1, 1, 1)
  tooltip:AddLine(L["MODE_" .. strupper(id) .. "_TEXT"], nil, nil, nil, true)
  tooltip:AddLine(" ")
  for _, line in ipairs(FeatureLines(id)) do
    if line[2] then
      tooltip:AddLine(line[2] .. " " .. line[1], 1, 1, 1, true)
    else
      tooltip:AddLine(line[1], 1, 1, 1, true)
    end
  end
end

-- Asks before a mode is applied over settings the player changed: picking another mode, or the current one again (a
-- reset), sets them back to the values of the mode. Text and button are set when shown, with the mode and the count.
StaticPopupDialogs["AUCTIONMASTER_MODE_APPLY"] = {
  text = "%s",
  button1 = "",
  button2 = CANCEL,
  OnAccept = function(_, id)
    AM.Mode.Apply(id)
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
}

-- Applies a mode, from the dialog or the options. Settings the player changed are only reset after confirming; with
-- none the mode applies at once. The game opens its popup near the top of the screen: it is moved to the middle of
-- the window it was asked from and above it, only while it shows this question (the game places it anew next time).
function ModeDialog.Pick(id)
  local count = AM.Mode.CountModified()
  if count == 0 then
    AM.Mode.Apply(id)
    return
  end
  local dialog = StaticPopupDialogs["AUCTIONMASTER_MODE_APPLY"]
  local name = L["MODE_" .. strupper(id)]
  local text
  if id == AM.Mode.GetCurrent() then
    text = L["MODE_RESET_CONFIRM"]:format(count, name)
    dialog.button1 = L["MODE_RESET"]
  else
    text = L["MODE_SWITCH_CONFIRM"]:format(name, count, name)
    dialog.button1 = L["MODE_SWITCH"]
  end
  local popup = StaticPopup_Show("AUCTIONMASTER_MODE_APPLY", text, nil, id)
  local options = AM.OptionsWindow.GetFrame()
  local owner
  if frame and frame:IsShown() then
    owner = frame
  elseif options and options:IsShown() then
    owner = options
  end
  if popup and owner then
    popup:ClearAllPoints()
    popup:SetPoint("CENTER", owner, "CENTER")
    popup:Raise()
  end
end

function ModeDialog.Show()
  if not frame then
    CreateWindow()
  end
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER")
  MarkCurrent()
  frame:Show()
  frame:Raise()
end

-- A mode applied closes the dialog, wherever it was picked.
AM.Events.Register("MODE_CHANGED", function()
  if frame and frame:IsShown() then
    frame:Hide()
  end
end)

-- Once per account, the first time the auction house opens.
local events = CreateFrame("Frame")
events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:SetScript("OnEvent", function()
  local state = AM.Database.GetGlobalObject("modeDialog")
  if state.shown then
    return
  end
  state.shown = true
  ModeDialog.Show()
end)
