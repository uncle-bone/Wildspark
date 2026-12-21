-- EnchantCheck.lua - GearScore (Forever)
-- Contrôle des enchantements du personnage, dans la fenêtre d'options :
-- pour chaque emplacement enchantable, enchantement manquant, enchantement
-- qui n'est pas le meilleur (BiS) pour la spécialisation, ou BiS.
--
-- La spécialisation est l'arbre de talents qui a le plus de points.
-- Les enchantements sont repérés par leur numéro (2e champ du lien d'objet).
-- Sources : choix des guides de classe Wowhead Forever pour le niveau 60
-- (décembre 2026) ; pour les spécialisations que ces guides ne détaillent
-- pas, les meilleurs enchantements Forever du même rôle.
-- Les enchantements de la phase 2 (Zul'Gurub, Naxxramas...) sont acceptés
-- quand ils sont posés, mais jamais réclamés.

local _, addonNS = ...
local NS = addonNS.WildInfoGearScore
local L = NS.L
local S, C = NS.Skin, NS.Skin.C

-- =========================================================
-- ENCHANTEMENTS CONNUS
-- =========================================================
-- Noms courts, toujours en anglais comme les étiquettes des cases.
local NAMES = {
  -- tête et jambes
  [2543] = "Arcanum of Rapidity", [2544] = "Arcanum of Focus", [2545] = "Arcanum of Protection",
  [1506] = "+8 Strength", [1507] = "+8 Stamina", [1508] = "+8 Agility",
  [1509] = "+8 Intellect", [1510] = "+8 Spirit",
  [1483] = "+150 Mana", [1503] = "+100 Health", [1504] = "+125 Armor", [1505] = "+20 Fire Res",
  [2583] = "Presence of Might", [2584] = "Syncretist's Sigil", [2585] = "Death's Embrace",
  [2586] = "Falcon's Call", [2587] = "Vodouisant's Embrace", [2588] = "Presence of Sight",
  [2589] = "Hoodoo Hex", [2590] = "Prophetic Aura", [2591] = "Animist's Caress",
  -- cou
  [856] = "+5 Strength", [904] = "+5 Agility", [925] = "+5 Defense",
  [8218] = "+6 Spell Power", [8219] = "+7 Healing",
  -- dos
  [7667] = "+5 Agility", [2621] = "Subtlety", [2622] = "+1% Dodge",
  [1888] = "+5 All Res", [1889] = "+70 Armor", [804] = "+10 Shadow Res",
  -- torse
  [1891] = "+4 All Stats", [1892] = "+10 Stamina", [1893] = "+10 Intellect", [928] = "+3 All Stats",
  -- kits d'armure (torse, mains, jambes, pieds)
  [8492] = "Mystic Armor Kit (+6 SP)", [8491] = "Forceful Armor Kit (+10 AP)",
  [8490] = "Rugged Armor Kit", [8719] = "Wild Leather Armor Kit",
  -- poignets
  [7656] = "+9 Agility", [1885] = "+9 Strength", [7665] = "+16 Spell Power",
  [1901] = "+9 Intellect", [2566] = "+24 Healing", [2565] = "+4 MP5",
  [8214] = "+9 Defense", [1886] = "+9 Stamina", [1887] = "+7 Agility", [927] = "+7 Strength",
  -- mains
  [8206] = "+10 Agility", [8207] = "+10 Strength", [931] = "+1% Haste",
  [7646] = "+20 Holy Power", [7647] = "+20 Arcane Power", [8213] = "+20 Nature Power",
  [2614] = "+20 Shadow Power", [2615] = "+20 Frost Power", [2616] = "+20 Fire Power",
  [2617] = "+30 Healing", [2613] = "+2% Threat",
  -- pieds
  [929] = "+7 Stamina", [8737] = "Speed", [911] = "Minor Speed",
  -- armes
  [1900] = "Crusader", [2563] = "+15 Strength", [2564] = "+15 Agility",
  [2646] = "+25 Agility", [8215] = "+25 Strength", [34] = "Weapon Counterweight",
  [7662] = "Spellblasting (+65 SP)", [8211] = "Mighty Spell Power", [8212] = "Mighty Healing",
  [8216] = "Insight", [8217] = "Revelation", [8721] = "Recovery",
  [2504] = "Spell Power (+30)", [2505] = "Healing Power (+55)", [2568] = "+22 Intellect",
  -- main gauche et bouclier
  [7661] = "Wisdom (+6 Int +5 Spi)", [7659] = "+9 Intellect",
  [7663] = "+12 Stamina", [7664] = "+1% Crit", [1890] = "+9 Spirit",
  -- lunettes
  [664] = "Sniper Scope", [8720] = "SAF-T Precision Scope", [2523] = "Biznicks Accurascope",
}

-- Armes : sur quel genre d'objet l'enchantement se pose. Sans genre : toute
-- arme (une ou deux mains).
local KIND = {
  [2646] = "twohand", [8215] = "twohand", [34] = "twohand",
  [7662] = "twohand", [8211] = "twohand", [8212] = "twohand",
  [7661] = "held", [7659] = "held",
  [7663] = "shield", [7664] = "shield", [1886] = "shield", [1890] = "shield",
}

-- =========================================================
-- BIS PAR SPÉCIALISATION
-- =========================================================
-- Pour chaque emplacement : enchantements acceptés, le premier qui convient
-- à l'objet porté est conseillé. weapon = main droite et arme de main gauche,
-- held = objet tenu en main gauche, shield = bouclier.

local function merge(base, extra)
  local t = {}
  for k, v in pairs(base) do t[k] = v end
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end

local STR_MELEE = {
  head = { 2543, 1506 }, legs = { 2543, 1506 }, neck = { 856, 904 }, back = { 7667 },
  chest = { 1891 }, wrist = { 1885 }, hands = { 2563, 8207, 931 }, feet = { 1887, 8737 },
  weapon = { 1900, 2563, 8215 },
}
local AGI_MELEE = {
  head = { 2543, 1508 }, legs = { 2543, 1508 }, neck = { 904 }, back = { 7667 },
  chest = { 1891 }, wrist = { 7656 }, hands = { 8206, 2564, 931 }, feet = { 1887, 8737 },
  weapon = { 1900, 2564, 2646 },
}
local TANK = {
  head = { 2545, 1507 }, legs = { 2545, 1507 }, neck = { 925, 904 }, back = { 7667, 2622, 1889 },
  chest = { 1891, 1892 }, wrist = { 8214, 1886 }, hands = { 2564, 8206, 2613 }, feet = { 1887, 929 },
  weapon = { 1900, 2564 }, shield = { 7663, 1886 },
}
local CASTER = {
  head = { 2544 }, legs = { 2544, 8492 }, neck = { 8218 }, back = { 2621, 1888 },
  chest = { 8492, 1893, 1891 }, wrist = { 7665, 1901 }, hands = { 8492, 931 }, feet = { 8492, 8737 },
  weapon = { 7662, 8211, 8217, 8216, 2504 }, held = { 7661, 7659 }, shield = { 7663, 1886, 1890 },
}
local HEALER = {
  head = { 2544, 1510 }, legs = { 2544, 1510 }, neck = { 8219 }, back = { 2621, 1888 },
  chest = { 1891, 8492, 1893 }, wrist = { 2566, 2565 }, hands = { 8492, 2617 }, feet = { 8492, 8737 },
  weapon = { 8212, 8216, 2505, 8721 }, held = { 7661, 7659 }, shield = { 7663, 1886, 1890 },
}

-- Ajoute l'enchantement de Zul'Gurub de la classe (phase 2) à la tête et aux jambes.
local function zg(spec, id)
  local t = merge(spec)
  t.head = { unpack(spec.head) }; t.head[#t.head + 1] = id
  t.legs = { unpack(spec.legs) }; t.legs[#t.legs + 1] = id
  return t
end

local HUNTER = {
  head = { 2543, 1508, 2586 }, legs = { 2543, 1508, 2586 }, neck = { 904 }, back = { 7667 },
  chest = { 1891 }, wrist = { 7656 }, hands = { 8206, 931, 2564 }, feet = { 1887 },
  weapon = { 2646, 2564 }, ranged = { 664, 8720, 2523 },
}

local SPECS = {
  WARRIOR = {
    STR_MELEE,
    STR_MELEE,
    zg(TANK, 2583),
  },
  PALADIN = {
    zg(HEALER, 2584),
    zg(TANK, 2584),
    { head = { 2543 }, legs = { 2543, 1506 }, neck = { 8218, 856 }, back = { 7667 }, chest = { 1891 },
      wrist = { 7665, 1885 }, hands = { 7646, 931, 8207 }, feet = { 1887 },
      weapon = { 1900, 7662, 34 } },
  },
  HUNTER = {
    HUNTER,
    merge(HUNTER, { head = { 1508, 2543, 2586 }, legs = { 1508, 2543, 2586 } }),
    merge(HUNTER, { hands = { 931, 8206, 2564 } }),
  },
  ROGUE = { zg(AGI_MELEE, 2585), zg(AGI_MELEE, 2585), zg(AGI_MELEE, 2585) },
  PRIEST = {
    zg(HEALER, 2590),
    zg(HEALER, 2590),
    merge(CASTER, { weapon = { 7662, 8216, 8217 }, back = { 1888, 804, 2621 }, chest = { 8492 },
      wrist = { 7665 }, hands = { 8492, 2614 } }),
  },
  SHAMAN = {
    zg(merge(CASTER, { weapon = { 8217, 7662, 8211, 8216 }, back = { 2621 }, chest = { 8492 },
      wrist = { 7665 }, hands = { 8213, 8492 }, feet = { 8492 } }), 2587),
    merge(STR_MELEE, { head = { 2543 }, legs = { 2543 }, neck = { 856 }, hands = { 2563 },
      feet = { 1887 } }),
    zg(merge(HEALER, { weapon = { 8212, 2505, 8216 }, back = { 2621 }, chest = { 8492, 1891 },
      wrist = { 2566 }, feet = { 8492 } }), 2587),
  },
  MAGE = {
    zg(merge(CASTER, { hands = { 8492, 7647, 931 } }), 2588),
    zg(merge(CASTER, { hands = { 8492, 931, 2616 } }), 2588),
    zg(merge(CASTER, { chest = { 1893, 8492 }, hands = { 8492, 2615, 931 }, feet = { 8737, 8492 } }), 2588),
  },
  WARLOCK = {
    zg(merge(CASTER, { hands = { 8492, 2614 } }), 2589),
    zg(merge(CASTER, { hands = { 8492, 2614, 2616 } }), 2589),
    zg(merge(CASTER, { hands = { 8492, 2616, 2614 } }), 2589),
  },
  DRUID = {
    merge(CASTER, { weapon = { 7662, 8217, 8211 }, chest = { 8492 }, hands = { 7647, 8213, 8492 },
      feet = { 8492 } }),
    merge(AGI_MELEE, { head = { 2543, 1508, 2545 }, legs = { 2543, 1508, 2545 }, weapon = { 2646, 1900, 2564 } }),
    zg(merge(HEALER, { head = { 1510, 2544 }, legs = { 1510, 2544 }, weapon = { 8216, 8212, 2505 },
      back = { 1888, 2621 }, feet = { 8737, 8492 } }), 2591),
  },
}

-- Sans talent (bas niveau) : la spécialisation la plus courante de la classe.
local DEFAULT_TREE = {
  WARRIOR = 2, PALADIN = 3, HUNTER = 1, ROGUE = 2, PRIEST = 2,
  SHAMAN = 2, MAGE = 3, WARLOCK = 3, DRUID = 3,
}

-- =========================================================
-- CONTRÔLE
-- =========================================================
local SLOTS = {
  { id = 1,  key = "head",  label = "Head" },
  { id = 2,  key = "neck",  label = "Neck" },
  { id = 15, key = "back",  label = "Back" },
  { id = 5,  key = "chest", label = "Chest" },
  { id = 9,  key = "wrist", label = "Wrist" },
  { id = 10, key = "hands", label = "Hands" },
  { id = 7,  key = "legs",  label = "Legs" },
  { id = 8,  key = "feet",  label = "Feet" },
  { id = 16, key = "main",  label = "Main Hand" },
  { id = 17, key = "off",   label = "Off Hand" },
  { id = 18, key = "ranged", label = "Ranged" },
}

local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local WEAPON_LOC = {
  INVTYPE_WEAPON = "weapon", INVTYPE_WEAPONMAINHAND = "weapon", INVTYPE_WEAPONOFFHAND = "weapon",
  INVTYPE_2HWEAPON = "twohand", INVTYPE_SHIELD = "shield", INVTYPE_HOLDABLE = "held",
}

-- Genre de l'objet porté dans une case d'arme (nil : rien à enchanter).
local function ItemKind(link)
  local ok, _, _, _, equipLoc = pcall(GetItemInfoInstant, link)
  return ok and WEAPON_LOC[equipLoc or ""] or nil
end

-- L'enchantement de genre k se pose-t-il sur un objet de genre item ?
local function Fits(id, item)
  local k = KIND[id]
  if item == "twohand" then return k == nil or k == "twohand" end
  if item == "weapon" then return k == nil end
  return k == item
end

-- Liste des enchantements acceptés pour une case, filtrée sur l'objet porté.
local function Accepted(spec, slot, link)
  local list
  if slot.key == "main" or slot.key == "off" then
    local kind = ItemKind(link)
    if not kind then return nil end
    list = (kind == "twohand" or kind == "weapon") and spec.weapon or spec[kind]
    local fit = {}
    for _, id in ipairs(list or {}) do
      if Fits(id, kind) then fit[#fit + 1] = id end
    end
    return #fit > 0 and fit or nil
  end
  return spec[slot.key]
end

local function EnchantID(link)
  local id = link and tonumber(link:match("item:%d+:(%d*)") or "")
  return id and id > 0 and id or nil
end

local function EnchantName(id, link)
  if NAMES[id] then return NAMES[id] end
  local text = NS.GetEnchantText and NS.GetEnchantText(link)
  return text and text:gsub("\n", ", ") or ("#" .. id)
end

-- Résultat : spécialisation affichée et une ligne par case contrôlée
-- { label, state = "ok" | "notbis" | "missing", current, best, accepted }.
-- linkOf(case) renvoie le lien de l'objet porté ; tree / treeName : arbre
-- principal (nil si inconnu : spécialisation la plus courante de la classe).
local function Check(class, tree, treeName, linkOf)
  local specs = SPECS[class or ""]
  if not specs then return nil end
  local assumed = not tree
  tree = tree or DEFAULT_TREE[class] or 1
  treeName = treeName or NS.GetTreeName(class, tree) or "?"
  local spec = specs[tree]

  local rows, okCount, missing = {}, 0, 0
  for _, slot in ipairs(SLOTS) do
    local link = linkOf(slot.id)
    local accepted = link and Accepted(spec, slot, link)
    if accepted then
      local id = EnchantID(link)
      local row = { label = slot.label, accepted = accepted, best = NAMES[accepted[1]] }
      if not id then
        row.state = "missing"
        missing = missing + 1
      else
        row.current = EnchantName(id, link)
        row.state = "notbis"
        for _, a in ipairs(accepted) do
          if a == id then row.state = "ok" end
        end
      end
      if row.state == "ok" then okCount = okCount + 1 end
      rows[#rows + 1] = row
    end
  end
  return { class = class, specName = treeName, assumed = assumed, rows = rows, ok = okCount, missing = missing }
end

function NS.CheckEnchants()
  local class, tree, treeName = NS.GetPlayerSpec()
  return Check(class, tree, treeName, function(slot) return GetInventoryItemLink("player", slot) end)
end

-- Membre du groupe déjà inspecté (équipement relevé à l'inspection).
local function CheckMember(guid)
  local gear = NS.gearCache[guid]
  if not gear then return nil end
  local tree, treeName = NS.GetSpecByGUID(guid)
  return Check(gear.class, tree, treeName, function(slot) return gear.links[slot] end)
end

-- =========================================================
-- AFFICHAGE (section de la fenêtre d'options)
-- =========================================================
local ROW_H, SUMMARY_H = 20, 26
local MAX_ROWS = #SLOTS

local COLORS = {
  ok      = C.enchant,
  notbis  = { 1, 0.62, 0.25, 1 },
  missing = { 1, 0.35, 0.35, 1 },
}

local section, onResize, summary, rows = nil, nil, nil, {}

local function ShowRowTooltip(row)
  local r = row.data
  if not r then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:AddLine(L[r.label])
  if r.state == "missing" then
    GameTooltip:AddLine(L["Missing enchant"], S.Color(COLORS.missing))
  elseif r.state == "notbis" then
    GameTooltip:AddLine(L["Not the BiS enchant"], S.Color(COLORS.notbis))
    GameTooltip:AddLine(r.current, 1, 1, 1)
  else
    GameTooltip:AddLine(L["BiS enchant"], S.Color(COLORS.ok))
    GameTooltip:AddLine(r.current, 1, 1, 1)
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine(L["BiS for this slot:"], 1, 0.82, 0)
  for i, id in ipairs(r.accepted) do
    if NAMES[id] then
      GameTooltip:AddLine((i == 1 and "» " or "   ") .. NAMES[id], 0.85, 0.85, 0.85)
    end
  end
  GameTooltip:Show()
end

local function CreateRow(parent, i)
  local row = CreateFrame("Button", nil, parent)
  row:SetPoint("TOPLEFT", 4, -(SUMMARY_H + (i - 1) * ROW_H))
  row:SetPoint("TOPRIGHT", -4, -(SUMMARY_H + (i - 1) * ROW_H))
  row:SetHeight(ROW_H)

  local wash = row:CreateTexture(nil, "BACKGROUND")
  wash:SetAllPoints()
  wash:SetColorTexture(1, 1, 1, 0.035)
  S.HoverFade(row, wash)

  local dot = row:CreateTexture(nil, "ARTWORK")
  dot:SetSize(7, 7)
  dot:SetPoint("LEFT", 10, 0)
  dot:SetTexture(S.MEDIA .. "Disc")
  row.dot = dot

  row.slot = S.Text(row, 11, "muted")
  row.slot:SetPoint("LEFT", dot, "RIGHT", 7, 0)
  row.slot:SetWidth(86)
  row.slot:SetWordWrap(false)

  row.current = S.Text(row, 11)
  row.current:SetPoint("LEFT", row.slot, "RIGHT", 4, 0)
  row.current:SetWidth(154)
  row.current:SetWordWrap(false)

  row.best = S.Text(row, 11, "title")
  row.best:SetPoint("LEFT", row.current, "RIGHT", 6, 0)
  row.best:SetPoint("RIGHT", -10, 0)
  row.best:SetJustifyH("RIGHT")
  row.best:SetWordWrap(false)

  row:SetScript("OnEnter", ShowRowTooltip)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

-- Hauteur du contenu pour n lignes (au moins la ligne de résumé).
local function BodyHeight(n)
  return SUMMARY_H + math.max(n, 0) * ROW_H + 6
end

function NS.EnchantCheckHeight()
  local result = NS.CheckEnchants()
  return BodyHeight(result and #result.rows or 0)
end

function NS.BuildEnchantCheck(s, relayout)
  section, onResize = s, relayout
  summary = S.Text(s.body, 12)
  summary:SetPoint("TOPLEFT", 14, -6)
  summary:SetPoint("RIGHT", -14, 0)
  summary:SetWordWrap(false)
  for i = 1, MAX_ROWS do rows[i] = CreateRow(s.body, i) end
end

function NS.UpdateEnchantCheck()
  if not NS.Enabled() then return end
  if not section then return end
  local result = NS.CheckEnchants()
  local list = result and result.rows or {}

  if not result then
    summary:SetText("")
  elseif #list == 0 then
    summary:SetText(L["No enchantable item equipped."])
  else
    local all = result.ok == #list
    local count = S.Hex(all and COLORS.ok or COLORS.notbis) .. result.ok .. "/" .. #list .. "|r"
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[result.class]
    local spec = color and NS.ColorText(result.specName, color.r, color.g, color.b) or result.specName
    summary:SetText(string.format(L["%s  ·  %s BiS enchants"], spec, count)
      .. (result.assumed and ("  " .. S.Hex(C.dim) .. L["(no talents)"] .. "|r") or ""))
  end

  for i, row in ipairs(rows) do
    local r = list[i]
    row.data = r
    row:SetShown(r ~= nil)
    if r then
      row.dot:SetVertexColor(S.Color(COLORS[r.state]))
      row.slot:SetText(L[r.label])
      if r.state == "missing" then
        row.current:SetText(L["None"])
        row.current:SetTextColor(S.Color(COLORS.missing))
      else
        row.current:SetText(r.current)
        row.current:SetTextColor(S.Color(r.state == "ok" and COLORS.ok or COLORS.notbis))
      end
      if r.state == "ok" then
        row.best:SetText("BiS")
        row.best:SetTextColor(S.Color(COLORS.ok))
      else
        row.best:SetText("» " .. (r.best or "?"))
        row.best:SetTextColor(S.Color(C.title))
      end
    end
  end

  section:SetBodyHeight(BodyHeight(#list))
  if onResize then onResize() end
end

-- Talents changés : la spécialisation peut avoir changé.
local events = CreateFrame("Frame")
for _, event in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function()
  if not NS.Enabled() then return end
  C_Timer.After(0.3, function()
    if NS.Enabled() and section and section:IsVisible() then NS.UpdateEnchantCheck() end
  end)
end)

-- =========================================================
-- GEARSCORE ET ENCHANTEMENTS DU GROUPE / RAID (section sous celle du joueur)
-- =========================================================
-- Tant que la fenêtre est ouverte, les membres pas encore inspectés (ou
-- inspectés il y a plus de 5 min) le sont un par un, à portée et hors combat.
-- Chaque ligne : nom, GearScore, iLvl, spécialisation, enchantements BiS / contrôlés et
-- enchantements manquants ; le détail par case est dans l'infobulle.

local MAX_VISIBLE = 14   -- lignes affichées (molette au-delà)
local GEAR_TTL = 300     -- secondes avant de réinspecter un membre
local RAID_TOP = SUMMARY_H + 20 -- résumé puis titres des colonnes
local TICK = 1           -- rafraîchissement et inspection suivante

local raidSection, raidResize, raidSummary, raidRows = nil, nil, nil, {}
local raidList, raidOffset = {}, 0
local CreateScrollBar
local announce -- bouton « Annoncer »
local measure -- texte caché pour mesurer les noms et les spécialisations
local scrollBar -- barre de défilement (raid de plus de MAX_VISIBLE joueurs)

local function GroupUnits()
  local units = {}
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
  elseif IsInGroup() then
    units[1] = "player"
    for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
  end
  return units
end
NS.GroupUnits = GroupUnits

-- Tri : clic sur un titre de colonne ; un second clic inverse l'ordre.
local function RaidHeight(n)
  return n == 0 and BodyHeight(0) or RAID_TOP + n * ROW_H + 6
end

-- reversed : a et b arrivent déjà échangés.
local function IssuesFirst(a, b, reversed)
  if (a.result ~= nil) ~= (b.result ~= nil) then return (reversed and b or a).result ~= nil end
  if a.result and a.issues ~= b.issues then return a.issues > b.issues end
end
-- Plus grand d'abord ; les inconnus restent en bas dans les deux sens.
local function Highest(field)
  return function(a, b, reversed)
    local x, y = a.entry and a.entry[field], b.entry and b.entry[field]
    if (x ~= nil) ~= (y ~= nil) then
      if reversed then return y ~= nil end
      return x ~= nil
    end
    if x ~= y then return x > y end
  end
end
local SORTS = {
  name = function(a, b) if a.name ~= b.name then return a.name < b.name end end,
  gs = Highest("score"),
  ilvl = Highest("ilvl"),
  spec = function(a, b, reversed)
    if a.spec ~= b.spec then
      if a.spec == "" or b.spec == "" then return (reversed and a or b).spec == "" end
      return a.spec < b.spec
    end
  end,
  enchants = IssuesFirst,
}

-- Membres du groupe, triés : problèmes d'abord, non inspectés à la fin.
local function BuildRaidList()
  local list, me = {}, NS.GUID("player")
  for _, unit in ipairs(GroupUnits()) do
    local guid = NS.GUID(unit)
    if guid then
      local _, class = UnitClass(unit)
      -- nom complet : sur Forever, UnitName renvoie le prénom puis le nom de
      -- famille (« Daeler », « Backbi ») ; affichés avec un espace
      local first, last = UnitName(unit)
      local name = NS.Safe(first) or "?"
      last = NS.Safe(last)
      if last and last ~= "" then name = name .. " " .. last end
      local m = { unit = unit, guid = guid, name = name, class = NS.Safe(class) }
      m.result = guid == me and NS.CheckEnchants() or CheckMember(guid)
      m.entry = guid == me and NS.GetPlayerEntry() or NS.GetKnown(guid)
      if m.entry and m.entry.score <= 0 then m.entry = nil end
      if m.result then
        m.spec = m.result.specName .. (m.result.assumed and " ?" or "")
      else
        m.spec = NS.GetSavedTalents(guid) or ""
      end
      if m.result then
        m.issues = #m.result.rows - m.result.ok
      end
      list[#list + 1] = m
    end
  end
  local db = NS.DB()
  local before, reversed = SORTS[db.groupSort or ""] or IssuesFirst, db.groupSortReversed
  table.sort(list, function(a, b)
    if reversed then a, b = b, a end
    local answer = before(a, b, reversed)
    if answer ~= nil then return answer end
    if a.name ~= b.name then return a.name < b.name end
    return a.guid < b.guid
  end)
  return list
end

-- Inspecte le prochain membre qui en a besoin (NS.RequestInspect gère le
-- délai entre deux inspections, la portée et le combat).
local function InspectNext()
  if InCombatLockdown() then return end
  local now, me = GetTime(), NS.GUID("player")
  for _, unit in ipairs(GroupUnits()) do
    local guid = NS.GUID(unit)
    if guid and guid ~= me and NS.Safe(UnitIsConnected(unit)) then
      local gear = NS.gearCache[guid]
      if not gear or now - gear.time > GEAR_TTL then
        if NS.RequestInspect(unit, true) then return end
      end
    end
  end
end

local function ResultColor(m)
  if not m.result then return C.dim end
  if m.result.missing > 0 then return COLORS.missing end
  if m.issues > 0 then return COLORS.notbis end
  return COLORS.ok
end

local function ShowMemberTooltip(row)
  local m = row.member
  if not m then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class or ""]
  GameTooltip:AddLine(m.name, color and color.r or 1, color and color.g or 1, color and color.b or 1)
  if m.entry then
    local gr, gg, gb = NS.GetQuality(m.entry.score)
    GameTooltip:AddDoubleLine("GearScore : " .. m.entry.score, "iLvl " .. m.entry.ilvl, gr, gg, gb, 1, 0.82, 0)
    local note = NS.EntryNote(m.entry)
    if note ~= "" then GameTooltip:AddLine(note, 0.56, 0.56, 0.56) end
  end
  local r = m.result
  if not r then
    GameTooltip:AddLine(L["Not inspected yet: stay in range of this player."], 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
    return
  end
  GameTooltip:AddLine(r.specName .. (r.assumed and (" " .. L["(no talents)"]) or ""), 0.7, 0.7, 0.7)
  GameTooltip:AddLine(" ")
  for _, s in ipairs(r.rows) do
    local right
    if s.state == "missing" then
      right = S.Hex(COLORS.missing) .. L["None"] .. "|r  " .. S.Hex(C.title) .. "» " .. (s.best or "?") .. "|r"
    elseif s.state == "notbis" then
      right = S.Hex(COLORS.notbis) .. s.current .. "|r  " .. S.Hex(C.title) .. "» " .. (s.best or "?") .. "|r"
    else
      right = S.Hex(COLORS.ok) .. s.current .. "|r"
    end
    GameTooltip:AddDoubleLine(L[s.label], right, 0.6, 0.6, 0.6)
  end
  GameTooltip:Show()
end

local GS_W, ILVL_W = 34, 28

-- Titres des colonnes, calés sur celles de la première ligne.
local headers = {}
local function UpdateHeaders()
  local current = NS.DB().groupSort or "enchants"
  for key, h in pairs(headers) do
    h.text:SetTextColor(S.Color(key == current and C.title or C.dim))
  end
end

local function CreateHeader(parent, key, label, justify)
  local h = CreateFrame("Button", nil, parent)
  h:SetHeight(18)
  h.text = S.Text(h, 10, "dim")
  h.text:SetAllPoints()
  h.text:SetJustifyH(justify)
  h.text:SetWordWrap(false)
  h.text:SetText(label)
  h:SetScript("OnEnter", function(self) self.text:SetTextColor(S.Color(C.text)) end)
  h:SetScript("OnLeave", UpdateHeaders)
  h:SetScript("OnClick", function()
    local db = NS.DB()
    db.groupSortReversed = (db.groupSort or "enchants") == key and not db.groupSortReversed or nil
    db.groupSort = key
    NS.UpdateRaidEnchants()
  end)
  headers[key] = h
end

local function CreateMemberRow(parent, i)
  local row = CreateFrame("Button", nil, parent)
  row:SetPoint("TOPLEFT", 4, -(RAID_TOP + (i - 1) * ROW_H))
  row:SetPoint("TOPRIGHT", -4, -(RAID_TOP + (i - 1) * ROW_H))
  row:SetHeight(ROW_H)

  local wash = row:CreateTexture(nil, "BACKGROUND")
  wash:SetAllPoints()
  wash:SetColorTexture(1, 1, 1, 0.035)
  S.HoverFade(row, wash)

  row.dot = row:CreateTexture(nil, "ARTWORK")
  row.dot:SetSize(7, 7)
  row.dot:SetPoint("LEFT", 10, 0)
  row.dot:SetTexture(S.MEDIA .. "Disc")

  row.name = S.Text(row, 11)
  row.name:SetPoint("LEFT", row.dot, "RIGHT", 7, 0)
  row.name:SetWidth(110)
  row.name:SetWordWrap(false)

  row.spec = S.Text(row, 11, "muted")
  row.gs = S.Text(row, 11)
  row.gs:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
  row.gs:SetWidth(GS_W)
  row.gs:SetJustifyH("RIGHT")
  row.ilvl = S.Text(row, 11, "muted")
  row.ilvl:SetPoint("LEFT", row.gs, "RIGHT", 6, 0)
  row.ilvl:SetWidth(ILVL_W)
  row.ilvl:SetJustifyH("RIGHT")
  row.spec:SetPoint("LEFT", row.ilvl, "RIGHT", 10, 0)
  row.spec:SetWidth(86)
  row.spec:SetWordWrap(false)

  row.result = S.Text(row, 11)
  row.result:SetPoint("LEFT", row.spec, "RIGHT", 4, 0)
  row.result:SetPoint("RIGHT", -10, 0)
  row.result:SetJustifyH("RIGHT")
  row.result:SetWordWrap(false)

  row:SetScript("OnEnter", ShowMemberTooltip)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

local function TextWidth(text)
  measure:SetText(text)
  return math.ceil((measure.GetUnboundedStringWidth and measure:GetUnboundedStringWidth())
    or measure:GetStringWidth()) + 2
end

-- Colonnes ajustées au plus long nom et à la plus longue spécialisation du
-- groupe (les noms ne sont jamais coupés) ; le résultat garde au moins
-- MIN_RESULT px, la spécialisation rétrécit d'abord si la place manque.
local MIN_RESULT = 112
local function LayoutColumns(scrollable)
  local nameW, specW = 40, 0
  for _, m in ipairs(raidList) do
    nameW = math.max(nameW, TextWidth(m.name))
    specW = math.max(specW, TextWidth(m.spec))
  end
  local rowW = (raidSection:GetWidth() or 0) > 0 and raidSection:GetWidth() - 8 or 432
  local room = rowW - 24 - (6 + GS_W + 6 + ILVL_W + 10) - 4 - (scrollable and 18 or 10) - MIN_RESULT
  nameW = math.min(nameW, room - 40)
  specW = math.max(40, math.min(specW, room - nameW))
  for _, row in ipairs(raidRows) do
    row.name:SetWidth(nameW)
    row.spec:SetWidth(specW)
  end
  local x = 28
  local function Place(key, width, gap)
    headers[key]:ClearAllPoints()
    headers[key]:SetPoint("TOPLEFT", x, -SUMMARY_H)
    headers[key]:SetWidth(width)
    x = x + width + gap
  end
  Place("name", nameW, 6)
  Place("gs", GS_W, 6)
  Place("ilvl", ILVL_W, 10)
  Place("spec", specW, 4)
  Place("enchants", rowW + 4 - (scrollable and 18 or 10) - x, 0)
end

local function FillRaidRows()
  local scrollable = #raidList > MAX_VISIBLE
  if scrollBar then scrollBar:Refresh() end
  LayoutColumns(scrollable)
  for i, row in ipairs(raidRows) do
    row.result:SetPoint("RIGHT", scrollable and -18 or -10, 0)
    local m = raidList[i + raidOffset]
    row.member = m
    row:SetShown(m ~= nil)
    if m then
      row.dot:SetVertexColor(S.Color(ResultColor(m)))
      local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class or ""]
      row.name:SetText(m.name)
      if color then row.name:SetTextColor(color.r, color.g, color.b) end
      row.spec:SetText(m.spec)
      local e = m.entry
      row.gs:SetText(e and e.score or "-")
      row.ilvl:SetText(e and e.ilvl or "")
      if e then
        local gr, gg, gb = NS.GetQuality(e.score) -- 4e valeur : le libellé
        row.gs:SetTextColor(gr, gg, gb)
      else
        row.gs:SetTextColor(S.Color(C.dim))
      end
      local r = m.result
      if r then
        local text = S.Hex(ResultColor(m)) .. r.ok .. "/" .. #r.rows .. "|r BiS"
        if r.missing > 0 then
          text = text .. "  " .. S.Hex(COLORS.missing) .. string.format(L["%d missing"], r.missing) .. "|r"
        end
        row.result:SetText(text)
      else
        row.result:SetText(S.Hex(C.dim) .. L["Not inspected"] .. "|r")
      end
    end
  end
end

-- Barre fine à droite de la liste : rail, poignée proportionnelle au nombre
-- de joueurs affichés, glissable, clic sur le rail = saut à cet endroit.
-- Couleurs du thème (bleu par défaut, or avec le thème Forever).
CreateScrollBar = function(parent, scrollTo)
  local bar = CreateFrame("Button", nil, parent)
  bar:SetWidth(6)
  bar:SetPoint("TOPRIGHT", -8, -(RAID_TOP + 2))
  bar:SetHeight(MAX_VISIBLE * ROW_H - 4)

  local track = bar:CreateTexture(nil, "ARTWORK", nil, 0)
  track:SetAllPoints()
  track:SetTexture(S.MEDIA .. "PillFill")
  track:SetVertexColor(0, 0, 0, 0.45)

  local thumb = CreateFrame("Frame", nil, bar)
  thumb:SetWidth(6)
  thumb:EnableMouse(true)
  local knob = thumb:CreateTexture(nil, "ARTWORK", nil, 1)
  knob:SetAllPoints()
  knob:SetTexture(S.MEDIA .. "PillFill")

  local hovered, dragging, grabY = false, false, 0
  local function Tint()
    local col = (dragging or hovered) and C.accent or C.border
    knob:SetVertexColor(col[1], col[2], col[3], (dragging or hovered) and 1 or 0.9)
  end

  local function Metrics()
    local total = math.max(1, #raidList)
    local h = bar:GetHeight()
    local th = math.max(18, h * math.min(1, MAX_VISIBLE / total))
    return h, th, math.max(0, total - MAX_VISIBLE)
  end

  function bar:Refresh()
    local h, th, max = Metrics()
    self:SetShown(max > 0)
    thumb:SetHeight(th)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOP", self, "TOP", 0, -(max > 0 and (h - th) * raidOffset / max or 0))
    Tint()
  end

  -- position du curseur (y depuis le haut du rail) -> premier joueur affiché
  local function CursorOffset(grab)
    local h, th, max = Metrics()
    local _, y = GetCursorPosition()
    y = y / bar:GetEffectiveScale()
    local fromTop = bar:GetTop() - y - grab
    return (h - th) > 0 and fromTop / (h - th) * max or 0
  end

  thumb:SetScript("OnEnter", function() hovered = true; Tint() end)
  thumb:SetScript("OnLeave", function() hovered = false; Tint() end)
  thumb:SetScript("OnMouseDown", function(self)
    local _, y = GetCursorPosition()
    grabY = self:GetTop() - y / self:GetEffectiveScale()
    dragging = true
    Tint()
    self:SetScript("OnUpdate", function() scrollTo(CursorOffset(grabY)) end)
  end)
  thumb:SetScript("OnMouseUp", function(self)
    dragging = false
    Tint()
    self:SetScript("OnUpdate", nil)
  end)
  bar:SetScript("OnClick", function()
    local _, th = Metrics()
    scrollTo(CursorOffset(th / 2))
  end)
  bar:Hide()
  return bar
end

function NS.RaidEnchantHeight()
  return RaidHeight(math.min(#GroupUnits(), MAX_VISIBLE))
end

function NS.UpdateRaidEnchants()
  if not NS.Enabled() then return end
  if not raidSection then return end
  raidList = BuildRaidList()
  raidOffset = math.max(0, math.min(raidOffset, #raidList - MAX_VISIBLE))

  if #raidList == 0 then
    raidSummary:SetText(S.Hex(C.dim) .. L["You are not in a group."] .. "|r")
  else
    local known, total, allBis = 0, 0, 0
    for _, m in ipairs(raidList) do
      if m.result and m.issues == 0 then allBis = allBis + 1 end
      if m.entry then known, total = known + 1, total + m.entry.score end
    end
    local average = known > 0 and math.floor(total / known + 0.5) or 0
    local r, g, b = NS.GetQuality(average)
    raidSummary:SetText(string.format(L["Average GS %s  ·  %d/%d known  ·  %d all BiS"],
      NS.ColorText(tostring(average), r, g, b), known, #raidList, allBis))
  end
  for _, h in pairs(headers) do h:SetShown(#raidList > 0) end
  announce:SetShown(#raidList > 0)
  UpdateHeaders()
  FillRaidRows()

  raidSection:SetBodyHeight(RaidHeight(math.min(#raidList, MAX_VISIBLE)))
  if raidResize then raidResize() end
end

function NS.BuildRaidEnchants(s, relayout)
  raidSection, raidResize = s, relayout
  raidSummary = S.Text(s.body, 12)
  raidSummary:SetPoint("TOPLEFT", 14, -6)
  announce = S.Button(s.body, L["Announce"], 92, NS.AnnounceGroup)
  announce:SetPoint("TOPRIGHT", -12, -1)
  raidSummary:SetPoint("RIGHT", announce, "LEFT", -8, 0)
  raidSummary:SetWordWrap(false)
  measure = S.Text(s.body, 11)
  measure:Hide()
  for i = 1, MAX_VISIBLE do raidRows[i] = CreateMemberRow(s.body, i) end
  CreateHeader(s.body, "name", L["Player"], "LEFT")
  CreateHeader(s.body, "gs", "GS", "RIGHT")
  CreateHeader(s.body, "ilvl", "iLvl", "RIGHT")
  CreateHeader(s.body, "spec", L["Spec"], "LEFT")
  CreateHeader(s.body, "enchants", L["Enchants"], "RIGHT")

  -- molette et barre de défilement : raid de plus de MAX_VISIBLE joueurs
  local function ScrollTo(offset)
    local max = math.max(0, #raidList - MAX_VISIBLE)
    offset = math.max(0, math.min(max, math.floor(offset + 0.5)))
    if offset ~= raidOffset then
      raidOffset = offset
      FillRaidRows()
    end
  end
  s.body:EnableMouseWheel(true)
  s.body:SetScript("OnMouseWheel", function(_, delta) ScrollTo(raidOffset - delta * 2) end)
  scrollBar = CreateScrollBar(s.body, ScrollTo)

  -- fenêtre ouverte : rafraîchit la liste et inspecte le membre suivant
  local elapsed = 0
  s:SetScript("OnUpdate", function(_, dt)
    if not NS.Enabled() then return end
    elapsed = elapsed + dt
    if elapsed < TICK then return end
    elapsed = 0
    if #GroupUnits() > 0 then InspectNext() end
    NS.UpdateRaidEnchants()
  end)
end
