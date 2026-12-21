-- Options.lua - GearScore (Forever) integrated into WildInfo settings.
-- Builds GSF's option controls inside a caller-provided parent frame. There is
-- no standalone options window, no minimap button, no addon compartment entry
-- and no Blizzard Settings category: WildInfo's tab owns the controls.

local _, addonNS = ...
local NS = addonNS.WildInfoGearScore
local L = NS.L
local S, C = NS.Skin, NS.Skin.C

local PADDING = 14
local GAP = 8
local ROW_H = 36

local SECTIONS = {
  { label = "Enchant check", enchantCheck = true, options = {} },
  { label = "Group GearScore and enchants", raidEnchants = true, folded = true, options = {} },
  { label = "GearScore history", history = true, folded = true, options = {} },
  { label = "Tooltips", options = {
    { "item",    "Score of the item under the mouse" },
    { "diff",    "+12 GS compared with the item you wear" },
    { "itemilvl", "Item level of the item under the mouse" },
    { "player",  "Score of players you mouse over" },
    { "ilvl",    "Average item level next to the score" },
    { "spec",    "Main talent tree and points per tree (Fire 0/48/3)" },
    { "tot",     "Target of players you mouse over (Target: You)" },
    { "auto",    "Inspect players automatically on mouseover" },
  } },
  { label = "Players and groups", options = {
    { "nearby",  "One by one, out of combat" },
    { "lfg",     "Known scores of listed players" },
    { "share",   "Sent to your guild, your group and addon users" },
  } },
  { label = "Character & inspect", options = {
    { "sheet",    "GS with iLvl below it on your character sheet" },
    { "inspect",  "GS with iLvl below it in the inspect window" },
    { "enchants", "Enchant name next to each equipment slot" },
    { "talentbutton", "Opens the full talent trees of the inspected player" },
  } },
  { label = "Interface", options = {}, language = true, theme = true },
}

local panel
local switches = {}
local sections = {}
local languageSelector
local themeSelector
local pendingApply
local resizeCallback

-- =========================================================
-- EMBEDDED OPTIONS PANEL
-- =========================================================

local function CreateRow(parent, name, desc, y)
  local opt = NS.OPTIONS[name]
  local row = CreateFrame("Button", nil, parent)
  row:SetPoint("TOPLEFT", 4, -y)
  row:SetPoint("TOPRIGHT", -4, -y)
  row:SetHeight(ROW_H)

  local wash = row:CreateTexture(nil, "BACKGROUND")
  wash:SetAllPoints()
  wash:SetColorTexture(1, 1, 1, 0.035)
  S.HoverFade(row, wash)

  local title = S.Text(row, 13)
  local switch = S.Switch(row, function(p)
    title:SetTextColor(S.LerpColor(C.muted, C.text, p))
  end)
  switch:SetPoint("RIGHT", -10, 0)

  title:SetPoint("TOPLEFT", 10, -4)
  title:SetPoint("RIGHT", switch, "LEFT", -10, 0)
  title:SetWordWrap(false)
  title:SetText(L[opt.label])

  local sub = S.Text(row, 11, "muted")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
  sub:SetPoint("RIGHT", switch, "LEFT", -10, 0)
  sub:SetWordWrap(false)
  sub:SetText(L[desc] .. "  |cff5c6a7c/gs " .. name .. "|r")

  row:SetScript("OnClick", function()
    local db = NS.DB()
    NS.SetOption(opt.key, not db[opt.key])
  end)
  switches[opt.key] = switch
end

local function AskReload(text, applyFn)
  pendingApply = applyFn
  if StaticPopupDialogs and StaticPopup_Show then
    local key = "WILDINFO_GEARSCORE_RELOAD"
    if not StaticPopupDialogs[key] then
      StaticPopupDialogs[key] = {
        text = text,
        button1 = L["Reload"],
        button2 = L["Cancel"],
        OnAccept = function()
          if pendingApply then
            pendingApply()
            pendingApply = nil
          end
          if ReloadUI then ReloadUI() end
        end,
        OnCancel = function()
          pendingApply = nil
          if languageSelector and languageSelector.Refresh then languageSelector:Refresh() end
          if themeSelector and themeSelector.Refresh then themeSelector:Refresh() end
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
      }
    end
    local dialog = StaticPopupDialogs[key]
    dialog.text = text
    dialog.button1 = L["Reload"]
    dialog.button2 = L["Cancel"]
    StaticPopup_Show(key)
  else
    if applyFn then applyFn() end
    if ReloadUI then ReloadUI() end
  end
end

local function AskLanguageReload(value)
  AskReload(L["The interface will reload to apply the language."], function()
    NS.DB().language = value
  end)
end

local function AskThemeReload(value)
  AskReload(L["The interface will reload to apply the theme."], function()
    NS.DB().theme = value ~= "default" and value or nil
  end)
end

local function CreateLanguageRow(parent, y)
  local label = S.Text(parent, 13)
  label:SetPoint("TOPLEFT", 14, -y - 11)
  label:SetText(L["Language"])

  -- Automatic + every language written in its own script.
  local choices = { { value = "auto", label = L["Automatic"] } }
  for _, lang in ipairs(NS.LANGUAGES) do
    choices[#choices + 1] = { value = lang[1], label = lang[2], font = NS.FontPath(lang[1]) }
  end
  languageSelector = S.Dropdown(parent, choices, 140,
    function() return NS.DB().language or "auto" end, AskLanguageReload)
  languageSelector:SetPoint("TOPRIGHT", -14, -y - 6)
end

local function CreateThemeRow(parent, y)
  local label = S.Text(parent, 13)
  label:SetPoint("TOPLEFT", 14, -y - 13)
  label:SetText(L["Theme"])

  local choices = {
    { value = "default", label = L["Default"] },
    { value = "forever", label = L["Forever"] or "Forever" },
  }
  themeSelector = S.Dropdown(parent, choices, 140,
    function() return NS.DB().theme or "default" end, AskThemeReload)
  themeSelector:SetPoint("TOPRIGHT", -14, -y - 8)
end

-- Build the GSF option sections in `parent`. `width` is the content width in
-- pixels. `onSizeChanged(height)` is called after every layout change so the
-- caller can resize a scroll child. The returned frame keeps its total height.
function NS.BuildOptionsPanel(parent, width, onSizeChanged)
  if panel then return panel end
  width = tonumber(width) or 560
  local db = NS.DB()
  if type(db.collapsed) ~= "table" then db.collapsed = {} end
  S.ApplyTheme(db.theme)

  local f = CreateFrame("Frame", nil, parent)
  f:SetWidth(width)
  f:SetHeight(1)
  panel, resizeCallback = f, onSizeChanged

  local lastHeight
  local function Relayout()
    local y = 0
    for _, s in ipairs(sections) do
      s:ClearAllPoints()
      s:SetPoint("TOPLEFT", 0, -y)
      s:SetWidth(width)
      y = y + s:GetHeight() + GAP
    end
    local total = math.max(1, y - GAP)
    f:SetHeight(total)
    if total ~= lastHeight then
      lastHeight = total
      if resizeCallback then pcall(resizeCallback, total) end
    end
  end

  local previous
  for _, section in ipairs(SECTIONS) do
    local key = section.label
    local bodyHeight = #section.options * ROW_H + 4 + (section.language and ROW_H or 0) + (section.theme and ROW_H or 0)
    if section.enchantCheck then bodyHeight = NS.EnchantCheckHeight() end
    if section.raidEnchants then bodyHeight = NS.RaidEnchantHeight() end
    if section.history then bodyHeight = NS.HistoryHeight() end
    local s = S.Section(f, L[section.label], bodyHeight,
      function()
        local c = NS.DB().collapsed[key]
        if c == nil then return not section.folded end
        return not c
      end,
      function(open) NS.DB().collapsed[key] = not open end,
      Relayout)
    if previous then
      s:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -GAP)
    else
      s:SetPoint("TOPLEFT", 0, 0)
    end
    s:SetWidth(width)
    previous = s
    sections[#sections + 1] = s

    local y = 0
    for _, o in ipairs(section.options) do
      CreateRow(s.body, o[1], o[2], y)
      y = y + ROW_H
    end
    if section.language then CreateLanguageRow(s.body, y) end
    if section.theme then CreateThemeRow(s.body, y + (section.language and ROW_H or 0)) end
    if section.enchantCheck then NS.BuildEnchantCheck(s, Relayout) end
    if section.history then NS.BuildHistory(s) end
    if section.raidEnchants then NS.BuildRaidEnchants(s, Relayout) end
  end

  Relayout()
  f:SetScript("OnShow", function()
    NS.UpdateOptionsPanel()
  end)
  f.Refresh = function() NS.UpdateOptionsPanel() end
  NS.UpdateOptionsPanel()
  return f
end

function NS.UpdateOptionsPanel()
  if not panel then return end
  local db = NS.DB()
  for key, switch in pairs(switches) do
    switch:SetOn(db[key], true)
  end
  if languageSelector and languageSelector.Refresh then
    languageSelector:Refresh()
  end
  if themeSelector and themeSelector.Refresh then
    themeSelector:Refresh()
  end
  if NS.UpdateEnchantCheck then NS.UpdateEnchantCheck() end
  if NS.UpdateRaidEnchants then NS.UpdateRaidEnchants() end
end

-- Open the WildInfo tab in WildSpark instead of a standalone options window.
local function OpenWildInfo()
  if addonNS.OpenModulePage then
    local ok = pcall(addonNS.OpenModulePage, "info")
    if ok then return true end
  end
  return false
end

function NS.OpenOptions()
  return OpenWildInfo()
end

function NS.ToggleOptions()
  return OpenWildInfo()
end
