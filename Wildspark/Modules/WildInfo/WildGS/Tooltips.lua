-- Tooltips.lua - WildGS
-- GearScore dans les infobulles des objets et des joueurs, et cible des joueurs survolés.

local _, addonNS = ...
local NS = addonNS.WildGS

local L_GS = "GearScore"

-- =========================================================
-- 1. INFOBULLE D'OBJET
-- =========================================================
local function OnItemTooltip(tooltip)
  if not NS.Enabled() then return end
  local db = NS.DB()
  if not (db.showItemTooltip or db.showItemLevelTooltip or db.showItemDelta) or not tooltip.GetItem then return end
  local _, link = tooltip:GetItem()
  link = NS.Safe(link)
  if not link then return end

  local score, _, r, g, b, equipLoc = NS.GetItemScore(link)
  if not score or not NS.SlotMOD[equipLoc] or equipLoc == "INVTYPE_BODY" then return end

  if db.showItemLevelTooltip then
    local level = NS.GetItemLevel(link)
    if level and level > 0 then
      tooltip:AddLine(NS.L["Item Level"] .. " : " .. math.floor(level + 0.5), 1, 0.82, 0)
    end
  end

  -- « +12 GS » à droite du score qui compte pour ce personnage
  local gain, gr, gg, gb
  local delta = db.showItemDelta and NS.GetItemDelta(link)
  if delta then
    gain = (delta > 0 and "+" or "") .. delta .. " GS"
    if delta > 0 then gr, gg, gb = 0.25, 1, 0.35
    elseif delta < 0 then gr, gg, gb = 1, 0.35, 0.35
    else gr, gg, gb = 0.65, 0.65, 0.65 end
  end
  local function AddScore(text, withGain)
    if withGain and gain then tooltip:AddDoubleLine(text, gain, r, g, b, gr, gg, gb)
    else tooltip:AddLine(text, r, g, b) end
  end

  if not db.showItemTooltip then
    if gain then tooltip:AddLine(gain, gr, gg, gb) end
    return
  end
  local _, class = UnitClass("player")
  local hunterScore = class == "HUNTER" and NS.GetItemHunterScore(link)
  if hunterScore == score then hunterScore = nil end
  AddScore(L_GS .. " : " .. score, not hunterScore)
  if hunterScore then AddScore(NS.L["GearScore (hunter)"] .. " : " .. hunterScore, true) end
end

-- =========================================================
-- 2. INFOBULLE DE JOUEUR
-- =========================================================
-- Un score ancien ou partagé est suivi de sa provenance en gris ; la ligne est
-- réécrite sur place quand l'inspection arrive.
local function AddUnitLines(tooltip, entry)
  local r, g, b = NS.GetQuality(entry.score)
  local text, note = L_GS .. " : " .. entry.score, NS.EntryNote(entry)
  if note ~= "" then text = text .. "  |cff909090" .. note .. "|r" end
  local showLevel = NS.DB().showItemLevel and entry.ilvl and entry.ilvl > 0
  local level = showLevel and ("iLvl " .. entry.ilvl) or nil
  local index = tooltip.gsfScoreLine
  local left = index and _G[tooltip:GetName() .. "TextLeft" .. index]
  if left then
    left:SetText(text)
    left:SetTextColor(r, g, b)
    local right = _G[tooltip:GetName() .. "TextRight" .. index]
    if right then right:SetText(level or "") end
    return
  end
  if level then
    tooltip:AddDoubleLine(text, level, r, g, b, 1, 0.82, 0)
  else
    tooltip:AddLine(text, r, g, b)
  end
  tooltip.gsfScoreLine = tooltip:NumLines()
end

-- Ligne « Feu 0/48/3 » sous le GearScore (une seule fois par infobulle).
local function AddTalentLine(tooltip, guid)
  if tooltip.gsfTalents == guid or not NS.DB().showTalentTooltip or not NS.GetTalentSummary then return false end
  local spec, points, r, g, b = NS.GetTalentSummary(guid)
  if not spec then return false end
  tooltip:AddLine(NS.ColorText(spec, r, g, b) .. " " .. points, 1, 1, 1)
  tooltip.gsfTalents = guid
  return true
end

local UNIT_FALLBACKS = { "mouseover", "target", "focus" }

local function TooltipUnit(tooltip, data, wantGuid)
  -- Forever returns a secret unit token from GetUnit() for units outside the
  -- player's party/raid. Use the readable tooltip GUID against readable tokens
  -- first, then fall back to GetUnit() for solo/group tokens.
  local guid = NS.Safe(data and data.guid) or NS.Safe(wantGuid)
  if type(guid) == "string" and guid ~= "" then
    if guid == NS.GUID("player") then return "player" end
    for _, token in ipairs(UNIT_FALLBACKS) do
      if NS.GUID(token) == guid then return token end
    end
    if UnitTokenFromGUID then
      local ok, token = pcall(UnitTokenFromGUID, guid)
      token = ok and NS.Safe(token) or nil
      if type(token) == "string" and token ~= "" then return token end
    end
  end
  local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
  unit = ok and NS.Safe(unit) or nil
  if type(unit) == "string" and unit ~= "" then return unit end
  return nil
end

local function CurrentTooltipUnit(tooltip, wantGuid)
  local data
  if tooltip.GetPrimaryTooltipData then
    local ok, value = pcall(tooltip.GetPrimaryTooltipData, tooltip)
    if ok then data = value end
  end
  return TooltipUnit(tooltip, data, wantGuid)
end

-- =========================================================
-- 3. CIBLE DU JOUEUR SURVOLÉ (« Target : Vous » / « Target : Nom »)
-- =========================================================
local function Call(fn, ...)
  local ok, a, b = pcall(fn, ...)
  if not ok then return nil end
  return NS.Safe(a), NS.Safe(b)
end

-- Texte de la ligne, ou nil si le joueur ne cible rien.
local function TargetText(unit)
  local target = unit .. "target"
  if not Call(UnitExists, target) then return nil end
  local label = NS.L["Target"] .. " : "
  if Call(UnitIsUnit, target, "player") then
    return label .. NS.ColorText(NS.L["You"], 1, 0.25, 0.25)
  end
  local name = Call(UnitName, target)
  if not name then return nil end
  local r, g, b = 1, 1, 1
  if Call(UnitIsPlayer, target) then
    local _, class = Call(UnitClass, target)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then r, g, b = c.r, c.g, c.b end
  else
    local reaction = Call(UnitReaction, target, "player")
    local c = reaction and FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
    if c then r, g, b = c.r, c.g, c.b end
  end
  return label .. NS.ColorText(name, r, g, b)
end

local targetWatcher = CreateFrame("Frame")
targetWatcher:Hide()

-- Ajoute la ligne, ou met à jour celle déjà affichée si la cible a changé.
local function UpdateTargetLine(tooltip, unit)
  local text = TargetText(unit)
  local line = tooltip.gsfTargetLine and _G[tooltip:GetName() .. "TextLeft" .. tooltip.gsfTargetLine]
  if line then
    text = text or (NS.L["Target"] .. " : -")
    if line:GetText() ~= text then
      line:SetText(text)
      tooltip:Show()
    end
  elseif text then
    tooltip:AddLine(text, 1, 0.82, 0)
    tooltip.gsfTargetLine = tooltip:NumLines()
    tooltip:Show()
  end
end

-- La cible du joueur survolé peut changer pendant l'affichage de l'infobulle.
local elapsedSince = 0
targetWatcher:SetScript("OnUpdate", function(self, elapsed)
  if not NS.Enabled() then
    self:Hide()
    return
  end
  elapsedSince = elapsedSince + elapsed
  if elapsedSince < 0.2 then return end
  elapsedSince = 0
  local guid = GameTooltip.gsfTargetGuid
  if not guid or not GameTooltip:IsShown() or not NS.DB().showTargetTooltip then
    self:Hide()
    return
  end
  local unit = CurrentTooltipUnit(GameTooltip, guid)
  if unit and NS.GUID(unit) == guid then
    local ok, err = pcall(UpdateTargetLine, GameTooltip, unit)
    if not ok then
      NS.lastError = err
      NS.errorCount = (NS.errorCount or 0) + 1
      if NS.debug then NS.Print(err) end
    end
  end
end)

local function AddTargetLine(tooltip, unit, guid)
  if not NS.DB().showTargetTooltip or tooltip.gsfTargetGuid == guid then return end
  tooltip.gsfTargetGuid = guid
  UpdateTargetLine(tooltip, unit)
  elapsedSince = 0
  targetWatcher:Show()
end

local function OnUnitTooltip(tooltip, data)
  if not NS.Enabled() or tooltip ~= GameTooltip then return end
  local unit = TooltipUnit(tooltip, data)
  if not unit then return end
  local ok, isPlayer = pcall(UnitIsPlayer, unit)
  if not ok or not NS.Safe(isPlayer) then return end
  local guid = NS.GUID(unit)
  if not guid then return end

  AddTargetLine(tooltip, unit, guid)
  -- score et spécialisation : deux options indépendantes, une même inspection
  local db = NS.DB()
  if not (db.showUnitTooltip or db.showTalentTooltip) then return end

  local entry
  if guid == NS.GUID("player") then
    entry = db.showUnitTooltip and NS.GetPlayerEntry()
  else
    entry = NS.GetCached(guid)
    if not entry then
      NS.RequestInspect(unit)
      -- dernier score connu (base fournie, sinon carnet), en attendant le nouveau
      entry = NS.GetKnownByName(NS.FullName(unit), NS.UnitClassToken(unit)) or NS.GetKnown(guid)
    end
  end
  if db.showUnitTooltip and entry and entry.score > 0 then
    AddUnitLines(tooltip, entry)
  end
  AddTalentLine(tooltip, guid)
end

-- Quand une inspection se termine, compléter l'infobulle déjà affichée.
NS.OnScoreUpdated(function(guid, entry)
  if not NS.Enabled() or not GameTooltip:IsShown() then return end
  local unit = CurrentTooltipUnit(GameTooltip, guid)
  if not unit or NS.GUID(unit) ~= guid then return end
  local showScore = NS.DB().showUnitTooltip and entry.score > 0
  if showScore then AddUnitLines(GameTooltip, entry) end
  if AddTalentLine(GameTooltip, guid) or showScore then GameTooltip:Show() end
end)

-- Talents lus un peu après le score (relectures différées de Talents.lua).
function NS.NotifyTalents(guid)
  if not NS.Enabled() or not GameTooltip:IsShown() or GameTooltip.gsfTalents == guid then return end
  local unit = CurrentTooltipUnit(GameTooltip, guid)
  if unit and NS.GUID(unit) == guid and AddTalentLine(GameTooltip, guid) then
    GameTooltip:Show()
  end
end

GameTooltip:HookScript("OnTooltipCleared", function(self)
  self.gsfTalents = nil; self.gsfScoreLine = nil
  self.gsfTargetGuid = nil; self.gsfTargetLine = nil
end)

local function SafeCall(fn)
  return function(tooltip, ...)
    if not NS.Enabled() then return end
    local ok, err = pcall(fn, tooltip, ...)
    if not ok then
      NS.lastError = err
      NS.errorCount = (NS.errorCount or 0) + 1
      if NS.debug then NS.Print(err) end
    end
  end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, SafeCall(OnItemTooltip))
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, SafeCall(OnUnitTooltip))
else
  -- ancien moteur (Classic) : scripts OnTooltipSet*
  for _, tt in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
    if tt then tt:HookScript("OnTooltipSetItem", SafeCall(OnItemTooltip)) end
  end
  GameTooltip:HookScript("OnTooltipSetUnit", SafeCall(OnUnitTooltip))
end
