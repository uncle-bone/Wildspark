-- GroupFinder.lua - WildGS
-- GearScore dans la recherche de groupe : sur chaque annonce (le joueur seul,
-- ou le chef du groupe) et, au survol, pour chaque membre.
--
-- Le jeu ne permet pas d'inspecter un joueur à distance : seuls les scores
-- déjà connus s'affichent (joueurs croisés ou partagés), et rien ne s'affiche
-- pour les autres. Survoler une annonce demande aussi son score au joueur,
-- qui répond s'il a l'addon.
--
-- On s'accroche aux fonctions globales de Blizzard_GroupFinder_VanillaStyle,
-- chargé à la demande ; LFG Forever s'en sert aussi, il est donc couvert.
-- En combat de boss tout le contenu des annonces est secret : NS.Safe.

local _, addonNS = ...
local NS = addonNS.WildGS

local MAX_MEMBERS = 10 -- comme l'infobulle du jeu
local LINE_H = 14

local labels = setmetatable({}, { __mode = "k" }) -- annonce -> texte
local panel, hovered

local function Enabled() return NS.Enabled() and NS.DB().showGroupFinder end

local function Result(id)
  local info = id and NS.Safe(C_LFGList.GetSearchResultInfo(id))
  if not info then return nil end
  local count = NS.Safe(info.numMembers)
  return count and info, count
end

local function Member(id, i)
  local info = NS.Safe(C_LFGList.GetSearchResultPlayerInfo(id, i))
  if not info then return nil end
  return NS.NameKey(info.name), NS.Safe(info.classFilename), NS.Safe(info.isLeader)
end

-- Chef (ou joueur seul) d'une annonce : nom et classe.
local function Leader(id, info)
  local name = NS.NameKey(info.leaderName)
  if not name then return Member(id, 1) end
  local count = NS.Safe(info.numMembers) or 1
  for i = 1, math.min(count, MAX_MEMBERS) do
    local memberName, class, isLeader = Member(id, i)
    if memberName == name or (isLeader and not memberName) then return name, class end
  end
  return name
end

-- =========================================================
-- 1. SUR L'ANNONCE
-- =========================================================
local function UpdateRow(row)
  local label = labels[row]
  local info = Enabled() and Result(row.resultID)
  local name, class = info and Leader(row.resultID, info)
  if not name then
    if label then label:Hide() end
    return
  end
  if not label then
    -- cadre à part, au-dessus des icônes de rôle et des boutons de LFG Forever ;
    -- le coin en haut à droite est libre dans les deux fenêtres
    local holder = CreateFrame("Frame", nil, row)
    holder:SetAllPoints()
    holder:SetFrameLevel(row:GetFrameLevel() + 10)
    label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPRIGHT", -10, -4)
    labels[row] = label
  end
  local entry = NS.GetKnownByName(name, class)
  if not entry or entry.score <= 0 then
    label:Hide() -- joueur jamais croisé : pas de « GS ? »
    return
  end
  label:SetText("GS " .. entry.score)
  if NS.Safe(info.isDelisted) then label:SetTextColor(0.5, 0.5, 0.5)
  else
    local r, g, b = NS.GetQuality(entry.score)
    label:SetTextColor(r, g, b)
  end
  label:Show()
end

-- =========================================================
-- 2. AU SURVOL : panneau sous l'infobulle du jeu
-- =========================================================
local function CreatePanel(tooltip)
  local ok, f = pcall(CreateFrame, "Frame", nil, tooltip, "TooltipBackdropTemplate")
  if not ok then f = CreateFrame("Frame", nil, tooltip) end
  f.lines = {}
  for i = 1, MAX_MEMBERS do
    local name = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    name:SetPoint("TOPLEFT", 11, -9 - (i - 1) * LINE_H)
    local score = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    score:SetPoint("TOPRIGHT", -11, -9 - (i - 1) * LINE_H)
    score:SetJustifyH("RIGHT")
    f.lines[i] = { name = name, score = score }
  end
  return f
end

local function ScoreText(entry)
  if not entry or entry.score <= 0 then return "|cff808080-|r" end
  local r, g, b = NS.GetQuality(entry.score)
  local text = NS.ColorText("GS " .. entry.score, r, g, b)
  if entry.ilvl and entry.ilvl > 0 then
    text = text .. "  |cffffd100iLvl " .. entry.ilvl .. "|r"
  end
  local note = NS.EntryNote(entry)
  return note ~= "" and text .. "  |cff909090" .. note .. "|r" or text
end

local function UpdatePanel(tooltip, id)
  if panel then panel:Hide() end
  hovered = id
  local info, count = Result(id)
  if not (info and Enabled()) then return end
  local leader = Leader(id, info)
  if leader and not NS.Safe(info.hasSelf) then NS.AskScore(leader) end

  local list, known = {}, 0
  for i = 1, math.min(count, MAX_MEMBERS) do
    local name, class, isLeader = Member(id, i)
    if name then
      local m = { name = name, class = class, entry = NS.GetKnownByName(name, class) }
      if m.entry and m.entry.score > 0 then known = known + 1 end
      table.insert(list, isLeader and 1 or #list + 1, m)
    end
  end
  if known == 0 then return end

  panel = panel or CreatePanel(tooltip)
  local width = 0
  for i, line in ipairs(panel.lines) do
    local m = list[i]
    line.name:SetShown(m ~= nil)
    line.score:SetShown(m ~= nil)
    if m then
      local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class or ""]
      line.name:SetText(m.name)
      line.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
      line.score:SetText(ScoreText(m.entry))
      width = math.max(width, line.name:GetStringWidth() + line.score:GetStringWidth() + 16)
    end
  end
  panel:SetSize(math.max(width + 22, tooltip:GetWidth()), #list * LINE_H + 18)
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", tooltip, "BOTTOMLEFT", 0, 2)
  panel:Show()
  -- le jeu place son infobulle juste après nous : on vérifie ensuite que le
  -- panneau tient sous elle, sinon il passe au-dessus
  C_Timer.After(0, function()
    local bottom = NS.Safe(tooltip:GetBottom())
    if panel:IsShown() and bottom and bottom < panel:GetHeight() then
      panel:ClearAllPoints()
      panel:SetPoint("BOTTOMLEFT", tooltip, "TOPLEFT", 0, -2)
    end
  end)
end

local function Guard(fn)
  return function(...)
    if not NS.Enabled() then return end
    local ok, err = pcall(fn, ...)
    if not ok and NS.debug then NS.Print(err) end
  end
end

-- Un score vient d'arriver : met à jour ce qui est affiché.
NS.RefreshGroupFinder = Guard(function()
  for row in pairs(labels) do
    if row:IsVisible() then UpdateRow(row) end
  end
  local tooltip = LFGBrowseSearchEntryTooltip
  if tooltip and tooltip:IsVisible() and hovered then UpdatePanel(tooltip, hovered) end
end)

-- =========================================================
-- 3. ACCROCHAGE
-- =========================================================
local hooked = false
local function Hook()
  if hooked or not (C_LFGList and LFGBrowseGroupDataDisplay_Update
    and LFGBrowseSearchEntryTooltip_UpdateAndShow) then return end
  hooked = true
  -- appelée en dernier pour chaque annonce dessinée, par le jeu et LFG Forever
  hooksecurefunc("LFGBrowseGroupDataDisplay_Update", Guard(function(display)
    local row = display:GetParent()
    if not (row and row.resultID and row.ActivityName) then return end
    labels[row] = labels[row] or false
    UpdateRow(row)
  end))
  hooksecurefunc("LFGBrowseSearchEntryTooltip_UpdateAndShow", Guard(UpdatePanel))
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", Hook)
