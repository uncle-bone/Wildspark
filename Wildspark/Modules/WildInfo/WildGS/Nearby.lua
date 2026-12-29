-- Nearby.lua - WildGS
-- Inspecte peu à peu les joueurs proches, hors combat, pour remplir le carnet.
--
-- Le jeu ne donne pas la liste des joueurs alentour : seuls ceux qui ont une
-- « unité » sont accessibles (cible, focus, groupe, barres de vie affichées).
-- Une seule inspection à la fois, lente, et jamais pendant que le joueur ou un
-- autre addon en fait une.

local _, addonNS = ...
local NS = addonNS.WildGS

local GAP = 4             -- secondes entre deux inspections de fond
local FRESH = 3600        -- un joueur inspecté depuis moins d'une heure est laissé
local RETRY = 60          -- nouvel essai sur un joueur resté sans réponse
local QUIET = 4           -- pause après une inspection venue d'ailleurs

local units = { "target", "focus" }
for i = 1, 4 do units[#units + 1] = "party" .. i end
for i = 1, 40 do units[#units + 1] = "raid" .. i end
for i = 1, 40 do units[#units + 1] = "nameplate" .. i end

local tried, last, lastPrune = {}, 0, 0

local function Wanted(guid, now)
  if tried[guid] and now - tried[guid] < RETRY then return false end
  local known = NS.GetKnown(guid)
  return not known or known.shared or not known.seen or time() - known.seen > FRESH
end

local function Tick()
  if not NS.Enabled() then return end
  local db = NS.DB()
  if not db or (not db.autoInspect and not db.inspectNearby) then return end
  if InCombatLockdown() or NS.InspectedElsewhere(QUIET) then return end
  local now = GetTime()
  if now - lastPrune > 60 then
    lastPrune = now
    for guid, at in pairs(tried) do
      if now - at >= RETRY then tried[guid] = nil end
    end
  end
  -- le joueur survolé d'abord : sa demande a pu tomber entre deux inspections
  if db.autoInspect and NS.GUID("mouseover") and NS.RequestInspect("mouseover") then return end
  if not db.inspectNearby or now - last < GAP then return end
  local me = NS.GUID("player")
  for _, unit in ipairs(units) do
    local guid = NS.GUID(unit)
    if guid and guid ~= me and Wanted(guid, now) and NS.RequestInspect(unit, true) then
      tried[guid], last = now, now
      return
    end
  end
end

C_Timer.NewTicker(1, function()
  local ok, err = pcall(Tick)
  if not ok and NS.debug then NS.Print(err) end
end)
