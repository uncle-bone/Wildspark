local _, NS = ...
local AM = NS.AuctionMaster
local addonName = AM.name

local L = AM.L

-- The options window: a movable window of its own with the list of pages on the left and the page picked on the
-- right. Unlike the game's settings panel it leaves the auction house open, so a change (a tab shown or hidden) is
-- seen at once. It is a plain frame on UIParent, not a UI panel of the game: showing it closes nothing. Strata DIALOG
-- puts it above the game's settings panel (HIGH), from which it can be opened too. The pages are built by
-- AM.Options and handed in with AddPage; it always opens on the first. The global object "optionsWindow" holds its
-- position (a preference of the player, the same for every auction house).
AM.OptionsWindow = {}
local OptionsWindow = AM.OptionsWindow
local Widgets = AM.Widgets
local Native = AM.Native

local WIDTH, HEIGHT = 840, 490
local LIST_WIDTH = 190
local BUTTON_WIDTH, BUTTON_HEIGHT, BUTTON_GAP = 175, 20, 2 -- as the category list of the game's settings panel
local MARGIN = 12

-- the looks of the category list of the game's settings panel
local ATLAS_SELECTED = "Options_List_Active"
local ATLAS_HOVER = "Options_List_Hover"

local frame, list, host
local pages = {} -- { id, panel, button } in the order of the list
local current -- the entry shown

local function GetState()
  return AM.Database.GetGlobalObject("optionsWindow")
end

local function SavePosition()
  local left, top = frame:GetLeft(), frame:GetTop()
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
  GetState().position = { left, top }
end

-- look: "selected", "hover" or nil. Where the client lacks the atlas a faint color stands in for it.
local function SetLook(button, look)
  local background = button.background
  if not look then
    background:Hide()
    return
  end
  local atlas = look == "selected" and ATLAS_SELECTED or ATLAS_HOVER
  background:ClearAllPoints()
  if Native.HasAtlas(atlas) then
    background:SetPoint("CENTER")
    background:SetAtlas(atlas, true)
    -- never wider than the list it sits in
    if background:GetWidth() > LIST_WIDTH - 2 * Native.PANEL_INSET then
      background:SetWidth(LIST_WIDTH - 2 * Native.PANEL_INSET)
    end
  else
    background:SetAllPoints()
    background:SetColorTexture(1, 0.82, 0, look == "selected" and 0.2 or 0.1)
  end
  background:Show()
end

local function UpdateButtons()
  for _, entry in ipairs(pages) do
    local selected = entry == current
    entry.button.label:SetFontObject(selected and "GameFontHighlight" or "GameFontNormal")
    SetLook(entry.button, selected and "selected" or (entry.button:IsMouseOver() and "hover" or nil))
  end
end

local function Select(entry)
  if not entry then
    return
  end
  current = entry
  host.SetContent(entry.panel)
  UpdateButtons()
end

local function CreateListButton(entry)
  local button = CreateFrame("Button", nil, list)
  button:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)
  button.background = button:CreateTexture(nil, "BACKGROUND")
  button.background:Hide()
  local label = button:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  label:SetPoint("TOPLEFT", 16, 1)
  label:SetPoint("BOTTOMRIGHT", 0, 1)
  label:SetJustifyH("LEFT")
  label:SetText(entry.panel.name)
  button.label = label
  button:SetScript("OnClick", function()
    Select(entry)
  end)
  button:SetScript("OnEnter", function(self)
    if entry ~= current then
      SetLook(self, "hover")
    end
  end)
  button:SetScript("OnLeave", function(self)
    if entry ~= current then
      SetLook(self, nil)
    end
  end)
  return button
end

function OptionsWindow.Create()
  if frame then
    return
  end
  local inner
  frame, inner = Widgets.CreatePortraitFrame(L["OPTIONS_TITLE"], SavePosition, true)
  frame:SetSize(WIDTH, HEIGHT)
  Widgets.CenterTitle(frame)
  frame:SetFrameStrata("DIALOG")
  frame:SetToplevel(true)
  local position = GetState().position
  if position and #position == 2 then
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", position[1], position[2])
  else
    frame:SetPoint("CENTER")
  end

  -- both sides sunken and dark like the lists of the auction house, so the window is not all marble
  list = Native.CreateInset(inner, true)
  list:SetPoint("TOPLEFT", MARGIN, -MARGIN)
  list:SetPoint("BOTTOMLEFT", MARGIN, MARGIN)
  list:SetWidth(LIST_WIDTH)

  local content = Native.CreateInset(inner, true)
  content:SetPoint("TOPLEFT", list, "TOPRIGHT", MARGIN, 0)
  content:SetPoint("BOTTOMRIGHT", -MARGIN, MARGIN)

  -- the page scrolls where it is higher than the window
  host = Native.CreateScrollArea(content)
  host:SetPoint("TOPLEFT", Native.PANEL_INSET, -Native.PANEL_INSET)
  host:SetPoint("BOTTOMRIGHT", -(Native.PANEL_INSET + Native.ScrollGutter()), Native.PANEL_INSET)

  -- it always opens on the first page
  frame:SetScript("OnShow", function()
    Select(pages[1])
  end)

  Widgets.CloseOnEscape(frame, addonName .. "OptionsWindow")
  frame:Hide()
end

-- The frame the pages are created in (a scroll area; the page shown becomes its scroll child).
function OptionsWindow.GetHost()
  return host
end

-- The window's frame, nil before it was created.
function OptionsWindow.GetFrame()
  return frame
end

-- The sunken list of pages on the left, for what sits below the pages (links, version); nil before it was created.
function OptionsWindow.GetList()
  return list
end

-- Adds a page (a frame created in GetHost(), its list label in panel.name) below the others.
function OptionsWindow.AddPage(id, panel)
  local entry = { id = id, panel = panel }
  panel:Hide()
  entry.button = CreateListButton(entry)
  local previous = pages[#pages]
  if previous then
    entry.button:SetPoint("TOPLEFT", previous.button, "BOTTOMLEFT", 0, -BUTTON_GAP)
  else
    entry.button:SetPoint("TOPLEFT", Native.PANEL_INSET, -(Native.PANEL_INSET + 6))
  end
  pages[#pages + 1] = entry
end

function OptionsWindow.Show()
  frame:Show()
  frame:Raise()
end

function OptionsWindow.Toggle()
  if frame:IsShown() then
    frame:Hide()
  else
    OptionsWindow.Show()
  end
end
