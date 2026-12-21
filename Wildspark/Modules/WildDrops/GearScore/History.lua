-- History.lua - GearScore (Forever)
-- Historique du GearScore de chaque personnage et sa courbe dans la fenêtre.
--
-- db.history[guid] = { n = nom, c = classe, p = { { d = "20261220",
--   t = time(), s = score, i = iLvl }, ... } } : un point par jour, le meilleur
-- score de la journée (changer d'arme ou pêcher ne fait pas plonger la courbe).

local _, addonNS = ...
local NS = addonNS.WildInfoGearScore
local L = NS.L
local S, C = NS.Skin, NS.Skin.C

local MAX_POINTS = 365   -- points gardés
local MAX_DRAWN = 90     -- points affichés
local MAX_DOTS = 31      -- au-delà, la ligne seule
local BODY_H = 136
local PLOT_TOP, PLOT_BOTTOM, PLOT_LEFT, PLOT_RIGHT = 36, 14, 46, 18

-- =========================================================
-- 1. RELEVÉ
-- =========================================================
local function History()
  local db = NS.DB()
  if type(db.history) ~= "table" then db.history = {} end
  return db.history
end

local section, Draw

local Schedule
local retries = 0

local function Record()
  if not NS.Enabled() then return end
  local guid = NS.GUID("player")
  local score, ilvl, complete = NS.GetUnitScore("player")
  if not guid or not complete or score <= 0 then
    if not complete and retries < 5 then -- objets pas encore chargés
      retries = retries + 1
      Schedule(10)
    end
    return
  end
  retries = 0
  local all = History()
  local h = all[guid]
  if type(h) ~= "table" or type(h.p) ~= "table" then
    h = { p = {} }
    all[guid] = h
  end
  h.n, h.c = NS.FullName("player"), select(2, UnitClass("player"))

  local points, day = h.p, date("%Y%m%d")
  local last, before = points[#points], points[#points - 1]
  if last and last.d == day then
    if score <= last.s then return end
    last.s, last.i, last.t = score, ilvl, time()
  elseif last and before and last.s == score and before.s == score then
    last.d, last.t, last.i = day, time(), ilvl -- palier : on prolonge son dernier point
  else
    points[#points + 1] = { d = day, t = time(), s = score, i = ilvl }
    while #points > MAX_POINTS do table.remove(points, 1) end
  end
  if section and section:IsVisible() then Draw() end
end

local timer = 0
function Schedule(delay)
  if not NS.Enabled() then return end
  timer = timer + 1
  local mine = timer
  C_Timer.After(delay, function() if mine == timer then Record() end end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:SetScript("OnEvent", function(_, event) Schedule(event == "PLAYER_LOGIN" and 6 or 10) end)

-- =========================================================
-- 2. COURBE (section de la fenêtre de l'addon)
-- =========================================================
local plot, summary, hint, topLabel, bottomLabel, startLabel, endLabel, marker
local lines, dots, coords = {}, {}, {}
local selected -- guid affiché (nil : le personnage connecté)
local reveal = 1

function NS.HistoryHeight() return BODY_H end

local function Points()
  local h = History()[selected or NS.GUID("player") or ""]
  local list, all = {}, h and h.p or {}
  for i = math.max(1, #all - MAX_DRAWN + 1), #all do list[#list + 1] = all[i] end
  return list, all
end

local function Line(i)
  local l = lines[i]
  if not l then
    l = plot:CreateLine(nil, "ARTWORK")
    l:SetThickness(2)
    l:SetColorTexture(S.Color(C.accent))
    lines[i] = l
  end
  return l
end

local function Dot(i)
  local d = dots[i]
  if not d then
    d = plot:CreateTexture(nil, "OVERLAY")
    d:SetSize(6, 6)
    d:SetTexture(S.MEDIA .. "Disc")
    d:SetVertexColor(S.Color(C.accent))
    dots[i] = d
  end
  return d
end

-- Gain sur 30 jours : par rapport au dernier point d'avant cette période, ou
-- au premier connu.
local function Gain(all)
  local last, limit = all[#all], time() - 30 * 86400
  local from = all[1]
  for _, p in ipairs(all) do
    if p.t <= limit then from = p end
  end
  return last.s - from.s
end

function Draw()
  local list, all = Points()
  wipe(coords)
  for _, l in ipairs(lines) do l:Hide() end
  for _, d in ipairs(dots) do d:Hide() end
  marker:Hide()
  local known = #list > 0
  hint:SetShown(#list < 2)
  topLabel:SetShown(known); bottomLabel:SetShown(known)
  startLabel:SetShown(#list > 1); endLabel:SetShown(#list > 1)
  if not known then summary:SetText("") return end

  local low, high, best = list[1].s, list[1].s, 0
  for _, p in ipairs(list) do low, high = math.min(low, p.s), math.max(high, p.s) end
  for _, p in ipairs(all) do best = math.max(best, p.s) end
  local gain = Gain(all)
  local color = gain > 0 and C.enchant or gain < 0 and { 1, 0.45, 0.4 } or C.muted
  local r, g, b = NS.GetQuality(best)
  summary:SetText(L["%s GS in 30 days  ·  best %s"]:format(
    S.Hex(color) .. (gain > 0 and "+" or "") .. gain .. "|r", NS.ColorText(tostring(best), r, g, b)))

  topLabel:SetText(high)
  bottomLabel:SetText(low)
  bottomLabel:SetShown(high > low)
  startLabel:SetText(date("%d/%m", list[1].t))
  endLabel:SetText(date("%d/%m", list[#list].t))

  local w, h = plot:GetWidth(), plot:GetHeight()
  local t0, t1 = list[1].t, list[#list].t
  for i, p in ipairs(list) do
    local x = t1 > t0 and (p.t - t0) / (t1 - t0) * w or w / 2
    local y = (high > low and (p.s - low) / (high - low) or 0.5) * h * reveal
    coords[i] = { x = x, y = y, p = p }
    if i > 1 then
      local l = Line(i - 1)
      l:SetStartPoint("BOTTOMLEFT", plot, coords[i - 1].x, coords[i - 1].y)
      l:SetEndPoint("BOTTOMLEFT", plot, x, y)
      l:Show()
    end
    if #list <= MAX_DOTS then
      local d = Dot(i)
      d:ClearAllPoints()
      d:SetPoint("CENTER", plot, "BOTTOMLEFT", x, y)
      d:Show()
    end
  end
end

local function Reveal()
  S.Tween(plot, { dur = 0.45, from = 0, to = 1, set = function(v)
    reveal = v
    plot:SetAlpha(v)
    Draw()
  end })
end

-- Survol : le point le plus proche de la souris.
local function Hover()
  local scale = plot:GetEffectiveScale()
  local left = plot:GetLeft()
  if not left or #coords == 0 then return end
  local mx = GetCursorPosition() / scale - left
  local near = coords[1]
  for _, c in ipairs(coords) do
    if math.abs(c.x - mx) < math.abs(near.x - mx) then near = c end
  end
  marker:ClearAllPoints()
  marker:SetPoint("CENTER", plot, "BOTTOMLEFT", near.x, near.y)
  marker:Show()
  if plot.near == near.p then return end
  plot.near = near.p
  local r, g, b = NS.GetQuality(near.p.s)
  GameTooltip:SetOwner(plot, "ANCHOR_NONE")
  GameTooltip:SetPoint("BOTTOM", marker, "TOP", 0, 6)
  GameTooltip:AddLine(date("%d/%m/%Y", near.p.t), 0.7, 0.7, 0.7)
  GameTooltip:AddDoubleLine("GearScore : " .. near.p.s, "iLvl " .. near.p.i, r, g, b, 1, 0.82, 0)
  GameTooltip:Show()
end

-- Choix du personnage, dès qu'il y en a plusieurs.
local function CreateSelector(parent)
  local choices, me = {}, NS.GUID("player")
  for guid, h in pairs(History()) do
    if type(h) == "table" and type(h.p) == "table" and (#h.p > 0 or guid == me) then
      choices[#choices + 1] = { value = guid, label = h.n or "?" }
    end
  end
  if #choices < 2 then return end
  table.sort(choices, function(a, b) return a.label < b.label end)
  while #choices > 20 do table.remove(choices) end
  local hasMe = false
  for _, c in ipairs(choices) do hasMe = hasMe or c.value == me end
  if not hasMe and me then choices[#choices + 1] = { value = me, label = NS.FullName("player") or "?" } end
  local d = S.Dropdown(parent, choices, 140, function() return selected or me end, function(guid)
    selected = guid
    Reveal()
  end)
  d:SetPoint("TOPRIGHT", -12, -2)
  return d
end

function NS.BuildHistory(s)
  section = s
  local selector = CreateSelector(s.body)

  summary = S.Text(s.body, 12)
  summary:SetPoint("TOPLEFT", 14, -8)
  if selector then summary:SetPoint("RIGHT", selector, "LEFT", -8, 0)
  else summary:SetPoint("RIGHT", -14, 0) end
  summary:SetWordWrap(false)

  plot = CreateFrame("Frame", nil, s.body)
  plot:SetPoint("TOPLEFT", PLOT_LEFT, -PLOT_TOP)
  plot:SetPoint("TOPRIGHT", -PLOT_RIGHT, -PLOT_TOP)
  plot:SetHeight(BODY_H - PLOT_TOP - PLOT_BOTTOM - 14)
  plot:EnableMouse(true)

  -- deux repères horizontaux discrets : le plus haut et le plus bas
  for _, point in ipairs({ "TOP", "BOTTOM" }) do
    local rule = plot:CreateTexture(nil, "BACKGROUND")
    rule:SetHeight(1)
    rule:SetPoint(point .. "LEFT")
    rule:SetPoint(point .. "RIGHT")
    rule:SetColorTexture(C.border[1], C.border[2], C.border[3], 0.6)
  end
  topLabel = S.Text(s.body, 11, "muted")
  topLabel:SetPoint("RIGHT", plot, "TOPLEFT", -8, 0)
  bottomLabel = S.Text(s.body, 11, "muted")
  bottomLabel:SetPoint("RIGHT", plot, "BOTTOMLEFT", -8, 0)
  startLabel = S.Text(s.body, 10, "dim")
  startLabel:SetPoint("TOPLEFT", plot, "BOTTOMLEFT", 0, -4)
  endLabel = S.Text(s.body, 10, "dim")
  endLabel:SetPoint("TOPRIGHT", plot, "BOTTOMRIGHT", 0, -4)
  hint = S.Text(s.body, 11, "dim")
  hint:SetPoint("BOTTOM", plot, "BOTTOM", 0, 6)
  hint:SetText(L["The curve grows day after day: one point per day."])

  marker = plot:CreateTexture(nil, "OVERLAY", nil, 2)
  marker:SetSize(10, 10)
  marker:SetTexture(S.MEDIA .. "Disc")
  marker:SetVertexColor(S.Color(C.text))
  marker:Hide()

  plot:SetScript("OnEnter", function(self) self:SetScript("OnUpdate", Hover) end)
  plot:SetScript("OnLeave", function(self)
    self:SetScript("OnUpdate", nil)
    self.near = nil
    marker:Hide()
    GameTooltip:Hide()
  end)
  plot:SetScript("OnShow", function()
    Record()
    Reveal()
  end)
end
