-- aotc.gg addon: the Gear Score of a player's equipped items, a port of
-- lib/gear-score.ts' calculateGearScore (the classic GearScore of
-- Mirrikat45 / TacoTip) for Forever, which the data package's Gear Score
-- values were computed with. Pure Lua: no WoW API (the inspect code reads the
-- items), so scripts/build-addon-data/gear-score-test.lua checks it against
-- the site's function on shared vectors. Forever uses the site's "forever"
-- version, whose formula is the Classic / TBC one: Formula B, and Formula C for
-- epics below item level 100 (as in TacoTip). The progressive-only high item
-- level formula (A) is left out.

local _, addonNS = ...
local ns = addonNS.WildInfoRankings or {}
addonNS.WildInfoRankings = ns

local GearScore = {}

local floor = math.floor

local SCALE = 1.8618
local HUNTER_CLASS_ID = 3
local HUNTER_MELEE_MOD = 0.3164
local HUNTER_RANGED_MOD = 5.3224
local HEIRLOOM_ITEM_LEVEL = 187.05

-- Inventory type (the item's equip location without "INVTYPE_") -> slot
-- modifier; a type left out, and BODY (shirt), score 0.
local SLOT_MOD = {
  RELIC = 0.3164,
  TRINKET = 0.5625,
  ["2HWEAPON"] = 2.0,
  TWOHWEAPON = 2.0,
  WEAPONMAINHAND = 1.0,
  WEAPONOFFHAND = 1.0,
  RANGED = 0.3164,
  THROWN = 0.3164,
  RANGEDRIGHT = 0.3164,
  SHIELD = 1.0,
  WEAPON = 1.0,
  HOLDABLE = 1.0,
  HEAD = 1.0,
  NECK = 0.5625,
  SHOULDER = 0.75,
  CHEST = 1.0,
  ROBE = 1.0,
  WAIST = 0.75,
  LEGS = 1.0,
  FEET = 0.75,
  WRIST = 0.5625,
  HAND = 0.75,
  FINGER = 0.5625,
  CLOAK = 0.5625,
  BODY = 0,
}

-- Formula B by rarity (2 uncommon, 3 rare, 4 epic; 1 is never reached).
local FORMULA = {
  [4] = { a = 26.0, b = 1.2 },
  [3] = { a = 0.75, b = 1.8 },
  [2] = { a = 8.0, b = 2.0 },
}

-- Formula C: epics (rarity 4, legendaries included) below item level 100.
local FORMULA_C = { a = 0.25, b = 1.6275 }

-- Item quality names the site stores -> the game's quality number.
GearScore.RARITY = {
  POOR = 0,
  COMMON = 1,
  UNCOMMON = 2,
  RARE = 3,
  EPIC = 4,
  LEGENDARY = 5,
  ARTIFACT = 6,
  HEIRLOOM = 7,
}

function GearScore.isTwoHand(inventoryType)
  return inventoryType == "2HWEAPON" or inventoryType == "TWOHWEAPON"
end

-- One item's score. `item` = { inventoryType, quality (the game's number),
-- itemLevel }; nil fields score 0.
local function itemScore(item)
  local slotMod = item.inventoryType and SLOT_MOD[item.inventoryType]
  if not slotMod or slotMod == 0 then
    return 0
  end
  local rarity, itemLevel = item.quality, item.itemLevel
  if itemLevel == nil or rarity == nil then
    return 0
  end
  local qualityScale = 1
  if rarity == 5 then
    qualityScale = 1.3
    rarity = 4
  elseif rarity == 1 or rarity == 0 then
    qualityScale = 0.005
    rarity = 2
  elseif rarity == 7 then
    rarity = 3
    itemLevel = HEIRLOOM_ITEM_LEVEL
  end
  local coeffs = FORMULA[rarity]
  if rarity == 4 and itemLevel < 100 then
    coeffs = FORMULA_C
  end
  if not coeffs then
    return 0
  end
  local score = floor(((itemLevel - coeffs.a) / coeffs.b) * slotMod * SCALE * qualityScale)
  return score < 0 and 0 or score
end

-- The Gear Score of a character's equipped items, or nil when nothing
-- scorable is worn. `items` is a list of { slot, inventoryType, quality,
-- itemLevel }, `slot` the site's name (MAIN_HAND, OFF_HAND, RANGED, or any
-- other: only those three weigh differently; SHIRT and TABARD never count);
-- a slot given twice keeps the last. Same order of operations as the site's,
-- so the same float sums.
function GearScore.calculate(items, classId)
  local bySlot, order = {}, {}
  for _, item in ipairs(items) do
    local slot = item.slot
    if slot and slot ~= "SHIRT" and slot ~= "TABARD" then
      if not bySlot[slot] then
        order[#order + 1] = slot
      end
      bySlot[slot] = item
    end
  end
  if #order == 0 then
    return nil
  end

  local mainHand, offHand = bySlot.MAIN_HAND, bySlot.OFF_HAND
  local isHunter = classId == HUNTER_CLASS_ID

  -- Titan Grip: dual-wielded 2H weapons each count at half score.
  local titanGrip = 1
  if mainHand and offHand and GearScore.isTwoHand(mainHand.inventoryType) then
    titanGrip = 0.5
  end
  if offHand and GearScore.isTwoHand(offHand.inventoryType) then
    titanGrip = 0.5
  end

  local total = 0
  if offHand then
    local score = itemScore(offHand)
    if isHunter then
      score = score * HUNTER_MELEE_MOD
    end
    total = total + score * titanGrip
  end
  for _, slot in ipairs(order) do
    if slot ~= "OFF_HAND" then
      local score = itemScore(bySlot[slot])
      if isHunter then
        if slot == "MAIN_HAND" then
          score = score * HUNTER_MELEE_MOD
        elseif slot == "RANGED" then
          score = score * HUNTER_RANGED_MOD
        end
      end
      if slot == "MAIN_HAND" then
        score = score * titanGrip
      end
      total = total + score
    end
  end
  if total <= 0 then
    return nil
  end
  return floor(total)
end

if type(ns) == "table" then
  ns.GearScore = GearScore
end

return GearScore
