local addonName, ns = ...

---------------------------------------------------------------------------
-- WildFire: a tent that opens into your camping gear.
--
-- Over the tent: five "your pick" slots (food, drink or a weapon buff).
-- Under it: the Camp Benefits and Well Fed timers with the sleeping bag
-- between them. Below a gold divider: the camp-object row (Fishing, First
-- Aid, the campfire, your two professions), each with its profession button
-- under it. At a camp, what's there shows too (Camp.lua). Kit Core runs the
-- kit (opening, flyouts, pinning, dragging, screen edges, settings); this
-- file says what each slot does.
---------------------------------------------------------------------------

local Core = ns.Core
local U = Core.U
local MEDIA = ns.MEDIA

local BTN = 37
local RADIUS = 72          -- slot distance from the tent centre
local ROW_GAP = 8
local ROW_Y = RADIUS + 52  -- the camp-object row, below a gold divider clear of the timers and the bag
local DIVIDER_Y = -94      -- the divider, between the timers and bag and that row
local GLOW = { 1, 0.7, 0.25 } -- firelight

-- Screen degrees (-90 = up) to offsets (+y = up).
local function Offset(angleDeg, r)
    local a = math.rad(angleDeg)
    return r * math.cos(a), -r * math.sin(a)
end

-- Where a slot sits relative to the tent centre: on the ring, or in the row below.
local function SlotOffset(slot)
    if slot.row then
        return (slot.row - 3) * (BTN + ROW_GAP), -ROW_Y -- five across, centred
    end
    if slot.pos then return slot.pos[1], slot.pos[2] end
    return Offset(slot.angle, slot.radius or RADIUS)
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

local assigned = {}       -- [slotKey] = itemID the slot uses
local auras = {}          -- [key from ns.AURA] = { exp, dur, count, ... } or nil

---------------------------------------------------------------------------
-- Professions: which camp objects this character can place
---------------------------------------------------------------------------

local function HasProfession(key)
    local p = ns.PROFESSIONS[key]
    for _, id in ipairs(p.recipes) do if U.Known(id) then return true end end
    for _, id in ipairs(p.items) do if U.Owned(id) then return true end end
    return false
end

-- Your two primary professions, in the game's order when it can tell us.
local function PrimaryProfessions()
    local list, seen = {}, {}
    if GetProfessions and GetProfessionInfo then
        local ok, p1, p2 = pcall(GetProfessions)
        if ok then
            for _, index in ipairs({ p1 or 0, p2 or 0 }) do
                if index ~= 0 then
                    local okInfo, _, _, _, _, _, _, skillLine = pcall(GetProfessionInfo, index)
                    if okInfo then
                        for key, p in pairs(ns.PROFESSIONS) do
                            if p.skillLine == skillLine and not seen[key] then
                                list[#list + 1], seen[key] = key, true
                            end
                        end
                    end
                end
            end
        end
    end
    for _, key in ipairs(ns.PRIMARY_ORDER) do
        if #list >= 2 then break end
        if not seen[key] and HasProfession(key) then
            list[#list + 1], seen[key] = key, true
        end
    end
    return list
end

-- Point each profession slot at its item list. Out of combat only.
local function ResolveProfessions()
    local primaries = PrimaryProfessions()
    for _, slot in ipairs(ns.SLOTS) do
        local key = slot.profession or (slot.primary and primaries[slot.primary])
        if slot.profession or slot.primary then
            local p = key and ns.PROFESSIONS[key]
            slot.items = p and p.items or {}
            slot.profLabel = p and p.label or nil
            slot.profKey = p and key or nil
        end
    end
end

-- Highest rank spell you know for a profession (casting it opens the window).
local function KnownRank(key)
    for _, id in ipairs(ns.PROFESSIONS[key].ranks or {}) do
        if U.Known(id) then return id end
    end
end

-- Every profession the game lists for you (skill line IDs).
local function LearnedSkillLines()
    local set = {}
    if not (GetProfessions and GetProfessionInfo) then return set end
    local ok, a, b, c, d, e, f = pcall(GetProfessions)
    if not ok then return set end
    for _, index in ipairs({ a or 0, b or 0, c or 0, d or 0, e or 0, f or 0 }) do
        if index ~= 0 then
            local okInfo, _, _, _, _, _, _, skillLine = pcall(GetProfessionInfo, index)
            if okInfo and skillLine then set[skillLine] = true end
        end
    end
    return set
end

-- Learned the profession at all: the game's list, a rank spell, a known camp
-- recipe or a camp object in your bags.
local function ProfessionKnown(key)
    if not key then return false end
    local p = ns.PROFESSIONS[key]
    if p and LearnedSkillLines()[p.skillLine] then return true end
    return KnownRank(key) ~= nil or HasProfession(key)
end

-- For professions without a rank spell to cast (gathering, fishing).
local function OpenProfession(kit, key)
    local p = key and ns.PROFESSIONS[key]
    if not p then return end
    local api = C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill
    if api and pcall(api, p.skillLine) then return end
    kit:Print("Couldn't open " .. p.label .. " from here. Try your spellbook's Professions tab.")
end

---------------------------------------------------------------------------
-- Camp auras
---------------------------------------------------------------------------

local function ReadAura(spellID)
    if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return false end
    local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
    if not ok then return false end
    if not a then return true, nil end
    local exp, dur, count = a.expirationTime, a.duration, a.applications
    if U.Sealed(exp) or U.Sealed(dur) then exp, dur = nil, nil end
    if U.Sealed(count) then count = nil end
    local inst = a.auraInstanceID
    if U.Sealed(inst) then inst = nil end
    local icon = a.icon
    if U.Sealed(icon) then icon = nil end
    return true, { exp = exp, dur = dur, count = count, instance = inst, harmful = a.isHarmful, icon = icon }
end

-- Well Fed: any helpful aura with the client's name for Well Fed.
local wellFedName
local function ScanWellFed()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
    wellFedName = wellFedName or U.SpellName(ns.WELL_FED_SPELL) or "Well Fed"
    for i = 1, 40 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok then return end -- hidden right now: keep what we had
        if not a then break end
        if not U.Sealed(a.name) and a.name == wellFedName then
            local entry
            if a.spellId and not U.Sealed(a.spellId) then _, entry = ReadAura(a.spellId) end
            auras.wellFed = entry or { icon = a.icon }
            return
        end
    end
    auras.wellFed = nil
end

-- The client's own name for each buff in ns.CAMP_CONFLICTS, by spell ID.
-- Kept once found; one the client can't name yet is asked again next scan.
local conflictNames = {}
local function ConflictName(spellID)
    local name = conflictNames[spellID]
    if not name then
        name = U.SpellName(spellID)
        conflictNames[spellID] = name
    end
    return name
end

-- Buffs on you that cancel a camp object's bonus (ns.CAMP_CONFLICTS), by
-- profession: clashes[key] = { name, icon }, or nil. A buff counts if it has
-- one of the listed spell IDs, or the same name as one (any other rank).
local clashes = {}
local function ScanClashes()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
    local byName, byID = {}, {}
    for i = 1, 40 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or (a and U.Sealed(a.name)) then return end -- hidden right now: keep what we had
        if not a then break end
        if a.name then
            local entry = { name = a.name, icon = not U.Sealed(a.icon) and a.icon or nil }
            byName[a.name] = entry
            if a.spellId and not U.Sealed(a.spellId) then byID[a.spellId] = entry end
        end
    end
    for key, ids in pairs(ns.CAMP_CONFLICTS) do
        local found
        for _, id in ipairs(ids) do
            local name = ConflictName(id)
            found = found or byID[id] or (name and byName[name])
        end
        clashes[key] = found
    end
end

-- A loading screen, and the few seconds after it. Your buffs come back a
-- moment after the screen does, and in a battleground the client then hides
-- them: a look taken too soon ("no Camp Benefits, not Well Fed") stuck for
-- the whole match. So until things settle, a buff that's missing is kept,
-- unless it would have run out by now. Only the buffs that travel with you:
-- a campfire's own (nearby, welcoming, violet) stay behind.
local TRAVELS = { benefits = true, boosted = true, wellRested = true }
local settling, settles = true, 0
local function Keep(was)
    return settling and was and (not was.exp or was.exp <= 0 or was.exp > GetTime()) and was or nil
end

-- None of your buffs showing can also be the client hiding them without an
-- error: true if it says it is.
-- spellID: just that buff (some are never hidden).
local function AurasHidden(spellID)
    local Ask = C_Secrets and (spellID and C_Secrets.ShouldSpellAuraBeSecret or C_Secrets.ShouldAurasBeSecret)
    if not Ask then return false end
    local ok, hidden = pcall(Ask, spellID)
    return ok and not U.Sealed(hidden) and hidden and true or false
end

---------------------------------------------------------------------------
-- What the items in your "your pick" slots put on you (elixirs, flasks and
-- the like), the way Consumables Manager does it: by the buff's spell ID, so
-- in any game language. While the game hides your buffs (in a fight, and in
-- dungeons and raids) it goes by what it last saw, plus what you use since:
-- your own cast of an item's buff, or one leaving your bags.
---------------------------------------------------------------------------
local Buffs = {
    on = {},        -- [spellID] = { exp, dur }: every helpful buff on you
    hidden = false, -- the game isn't showing your buffs right now
    groups = {},    -- [grp] = { spellID, ... }: only one of these at a time
    bags = {},      -- [itemID] = how many you had at the last look
}
for _, d in pairs(ns.SLOT_BUFFS) do
    if d.grp then
        local g = Buffs.groups[d.grp] or {}
        Buffs.groups[d.grp] = g
        g[#g + 1] = d.buff
    end
end

function Buffs.Scan()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
    local fresh = {}
    for i = 1, 60 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or U.Sealed(a) or (a and U.Sealed(a.spellId)) then Buffs.hidden = true return end
        if not a then break end
        if a.spellId then
            local exp, dur = a.expirationTime, a.duration
            if U.Sealed(exp) or U.Sealed(dur) then exp, dur = nil, nil end
            fresh[a.spellId] = { exp = exp, dur = dur }
        end
    end
    if not next(fresh) and AurasHidden() then Buffs.hidden = true return end
    for id, was in pairs(Buffs.on) do
        if not fresh[id] then fresh[id] = Keep(was) end -- (just after a loading screen)
    end
    Buffs.on, Buffs.hidden = fresh, false
end

-- Seconds left on a buff ({ exp, dur }) and its full length: false if it's
-- not on (or has run out since the game hid it), math.huge if it has no end.
function Buffs.TimeLeft(b)
    if not b then return false end
    if not (b.exp and b.exp > 0) then return math.huge end
    local left = b.exp - GetTime()
    if left <= 0 then return false end
    return left, b.dur
end

-- The spell an item's Use: casts.
function Buffs.ItemSpell(id)
    if not (id and C_Item and C_Item.GetItemSpell) then return nil end
    local _, spell = C_Item.GetItemSpell(id)
    return spell
end

-- The buff an item keeps on you: { buff, dur, grp }, or nil for one that
-- doesn't (healing potions, bandages, plain food). From the list
-- (ns.SLOT_BUFFS), or, for one that isn't in it, learned from using it.
function Buffs.Of(kit, id)
    local d = ns.SLOT_BUFFS[id]
    if d then return d end
    local spell = Buffs.ItemSpell(id)
    local dur = spell and kit.db.learnedBuffs and kit.db.learnedBuffs[spell]
    return dur and { buff = spell, dur = dur } or nil
end

-- An item in a slot that isn't in the list, with its own spell on you as a
-- buff of 10 minutes or more: one to keep up from now on (a stat scroll, or
-- an elixir newer than the list).
Buffs.LONG = 600
function Buffs.Learn(kit)
    if Buffs.hidden then return end
    for _, s in ipairs(ns.SLOTS) do
        local id = s.pick and kit.cdb.picks[s.key]
        if id and not ns.SLOT_BUFFS[id] and not ns.WELL_FED_FOOD[id] then
            local spell = Buffs.ItemSpell(id)
            local b = spell and Buffs.on[spell]
            if b and b.dur and b.dur >= Buffs.LONG then
                kit.db.learnedBuffs = kit.db.learnedBuffs or {}
                kit.db.learnedBuffs[spell] = b.dur
            end
        end
    end
end

-- Time left on the buff an item gives, and its full length: nil if it isn't
-- one to keep up, false if it's not on you, math.huge if it has no end. Any
-- flask counts for a flask, and any Zanza potion for a Zanza (one at a time);
-- any Well Fed counts for food.
function Buffs.Left(kit, id)
    if ns.WELL_FED_FOOD[id] then return Buffs.TimeLeft(auras.wellFed) end
    local d = Buffs.Of(kit, id)
    if not d then return nil end
    local best, full = Buffs.TimeLeft(Buffs.on[d.buff])
    for _, spell in ipairs(d.grp and Buffs.groups[d.grp] or {}) do
        local left, dur = Buffs.TimeLeft(Buffs.on[spell])
        if left and (not best or left > best) then best, full = left, dur end
    end
    return best, full
end

-- Used while the game hides your buffs: count its buff as on.
function Buffs.NoteUse(kit, id)
    if not Buffs.hidden then return end
    if ns.WELL_FED_FOOD[id] then
        -- (15 minutes, a few seconds into eating)
        auras.wellFed = { exp = GetTime() + 910, dur = 900, icon = auras.wellFed and auras.wellFed.icon }
        return
    end
    local d = Buffs.Of(kit, id)
    if d then Buffs.on[d.buff] = { exp = d.dur > 0 and (GetTime() + d.dur) or 0, dur = d.dur } end
end

-- Your own cast (always readable): is it the buff of something in a slot?
function Buffs.OnCast(kit, unit, spellID)
    if not Buffs.hidden or U.Sealed(unit) or U.Sealed(spellID) or unit ~= "player" then return end
    for _, s in ipairs(ns.SLOTS) do
        local id = s.pick and kit.cdb.picks[s.key]
        local d = id and not ns.WELL_FED_FOOD[id] and Buffs.Of(kit, id)
        if d and d.buff == spellID then Buffs.NoteUse(kit, id) end
    end
end

-- Your bags changed: one fewer of something means you used it.
function Buffs.OnBags(kit)
    for _, list in ipairs({ ns.WELL_FED_FOOD, ns.SLOT_BUFFS }) do
        for id in pairs(list) do
            local n = U.ItemCount(id)
            if Buffs.bags[id] == n + 1 then Buffs.NoteUse(kit, id) end
            Buffs.bags[id] = n
        end
    end
end

-- Keeps what it last knew when the client won't say (usually in combat).
local lastScanVersion
local function ScanAuras()
    for key, id in pairs(ns.AURA) do
        local was = auras[key]
        local ok, a = ReadAura(id)
        if ok and (a or not AurasHidden(id)) then auras[key] = a or (TRAVELS[key] and Keep(was)) or nil end
    end
    local fed = auras.wellFed
    ScanWellFed()
    if not auras.wellFed then auras.wellFed = fed and (AurasHidden() and fed or Keep(fed)) or nil end
    ScanClashes()
    Buffs.Scan()
end

-- The world coming up after a loading screen: done runs once it's settled.
local function Settle(done)
    settles = settles + 1
    local mine = settles
    settling = true
    local function Settled()
        if mine ~= settles then return end -- (another loading screen since)
        settling = false
        done()
    end
    if C_Timer then C_Timer.After(5, Settled) else Settled() end
end

local function AtCamp() return auras.nearby ~= nil end
ns.auras, ns.clashes, ns.AtCamp = auras, clashes, AtCamp

-- The buff on you, if any, that would cancel this camp object's bonus.
local function ClashFor(kit, btn)
    local key = btn.slot.data.profKey
    return kit.db.campClash and key and clashes[key] or nil
end

---------------------------------------------------------------------------
-- Food, drink and weapon buffs
---------------------------------------------------------------------------

local FOOD_SUBCLASS = (Enum and Enum.ItemConsumableSubclass and Enum.ItemConsumableSubclass.Fooddrink) or 5
local foodNames
local function IsFoodDrink(id)
    if not (id and C_Item and C_Item.GetItemInfoInstant) then return false end
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
    local consumable = Enum and Enum.ItemClass and Enum.ItemClass.Consumable or 0
    if classID ~= consumable then return false end
    if subClassID == FOOD_SUBCLASS then return true end
    if not foodNames then
        foodNames = {}
        for _, sid in ipairs(ns.FOOD_SPELLS) do
            local name = U.SpellName(sid)
            if name then foodNames[name] = true end
        end
    end
    local spellName = C_Item.GetItemSpell and C_Item.GetItemSpell(id)
    return spellName and foodNames[spellName] or false
end

-- Weapon buffs: known IDs, or the game's Item Enhancement category (found by
-- its enum key, so no hard-coded number or English text).
local weaponIDs, ENHANCE_SUBCLASS
local function IsWeaponBuff(id)
    if not id then return false end
    if not weaponIDs then
        weaponIDs = {}
        for _, i in ipairs(ns.WEAPON_BUFFS) do weaponIDs[i] = true end
        if Enum and Enum.ItemConsumableSubclass then
            for k, v in pairs(Enum.ItemConsumableSubclass) do
                if type(k) == "string" and k:lower():find("enhanc") then ENHANCE_SUBCLASS = v end
            end
        end
    end
    if weaponIDs[id] then return true end
    if ENHANCE_SUBCLASS and C_Item and C_Item.GetItemInfoInstant then
        local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
        local consumable = Enum and Enum.ItemClass and Enum.ItemClass.Consumable or 0
        return classID == consumable and subClassID == ENHANCE_SUBCLASS
    end
    return false
end

-- The extra kinds a pick slot can be set to take (ns.PICK_EXTRAS): which
-- (class, subclass) pairs each covers, worked out once from the game's enums.
local extraSubs
local function ExtraSubs()
    if extraSubs then return extraSubs end
    extraSubs = {}
    local IC = Enum and Enum.ItemClass or {}
    local classIDs = { Consumable = IC.Consumable or 0, Tradegoods = IC.Tradegoods or 7 }
    local subEnums = { Consumable = Enum and Enum.ItemConsumableSubclass,
                       Tradegoods = Enum and Enum.ItemTradegoodsSubclass }
    local function Add(map, className, keys, fallback)
        local classID, enum = classIDs[className], subEnums[className]
        map[classID] = map[classID] or {}
        if enum then
            -- The client has the enum: go by its keys only. A key it doesn't
            -- have means that kind isn't there, so nothing is guessed.
            for k, v in pairs(enum) do
                if type(k) == "string" then
                    for _, bit in ipairs(keys) do
                        if k:lower():find(bit, 1, true) then map[classID][v] = true end
                    end
                end
            end
        elseif fallback then
            for _, v in ipairs(fallback) do map[classID][v] = true end
        end
    end
    for _, e in ipairs(ns.PICK_EXTRAS) do
        local map = {}
        Add(map, e.class, e.keys, e.sub)
        if e.also then Add(map, e.also.class, e.also.keys) end
        extraSubs[e.key] = map
    end
    return extraSubs
end

-- The extra kind an item is (its setting's key), or nil. Only usable items:
-- a part or quest item in the same category has no Use: effect.
local function ExtraKind(id)
    if not (id and C_Item and C_Item.GetItemInfoInstant) then return nil end
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
    if not classID then return nil end
    for _, e in ipairs(ns.PICK_EXTRAS) do
        local subs = ExtraSubs()[e.key][classID]
        if subs and subs[subClassID] then
            local spell = C_Item.GetItemSpell and C_Item.GetItemSpell(id)
            return spell and e.key or nil
        end
    end
    return nil
end

-- What a pick slot takes: food, drink and weapon buffs always, plus each
-- extra kind turned on in settings.
local function Accepts(id, db)
    if IsFoodDrink(id) or IsWeaponBuff(id) then return true end
    local kind = db and ExtraKind(id)
    return kind and db[kind] and true or false
end

-- "food, drink or a weapon buff", plus whatever extras are turned on.
local function AcceptsText(db)
    local parts = { "food", "drink", "weapon buffs" }
    for _, e in ipairs(ns.PICK_EXTRAS) do
        if db and db[e.key] then parts[#parts + 1] = e.label:lower() end
    end
    if #parts == 2 then return parts[1] .. " or " .. parts[2] end
    return table.concat(parts, ", ", 1, #parts - 1) .. " or " .. parts[#parts]
end

local function BagItems(db)
    local list, seen = {}, {}
    if not C_Container then return list end
    local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        for s = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local id = C_Container.GetContainerItemID(bag, s)
            if id and not seen[id] then
                seen[id] = true
                if Accepts(id, db) then list[#list + 1] = id end
            end
        end
    end
    return list -- unsorted and uncapped: PickChoices orders and trims it
end

-- Weapon subclass IDs, from the game's enum where it has one.
local WS = Enum and Enum.ItemWeaponSubclass or {}
local function Sub(name, fallback) return WS[name] or fallback end
local SHARP = { [Sub("Axe1H", 0)] = true, [Sub("Axe2H", 1)] = true, [Sub("Polearm", 6)] = true,
                [Sub("Sword1H", 7)] = true, [Sub("Sword2H", 8)] = true, [Sub("Dagger", 15)] = true }
local BLUNT = { [Sub("Mace1H", 4)] = true, [Sub("Mace2H", 5)] = true, [Sub("Staff", 10)] = true }
local NOT_MELEE = { [Sub("Bows", 2)] = true, [Sub("Guns", 3)] = true, [Sub("Thrown", 16)] = true,
                    [Sub("Crossbow", 18)] = true, [Sub("Wand", 19)] = true, [Sub("Fishingpole", 20)] = true }

-- The melee weapon in a hand (16 main, 17 off): its subclass, or nil.
local function HeldWeapon(invSlot)
    local id = GetInventoryItemID and GetInventoryItemID("player", invSlot)
    if not id then return nil end
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
    local weapon = Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2
    if classID ~= weapon or NOT_MELEE[subClassID] then return nil end
    return subClassID
end

local function Fits(itemID, subClassID)
    if not subClassID then return false end
    local kind = ns.WEAPON_BUFF_KIND[itemID]
    if kind == "sharp" then return SHARP[subClassID] or false end
    if kind == "blunt" then return BLUNT[subClassID] or false end
    return true -- oils, poisons and anything newer: any melee weapon
end

-- Weapon enchants. Forever lets a poison sit on a weapon alongside a stone or
-- oil, so each hand can carry several; C_Item.GetWeaponEnchantInfo lists them
-- all (the old global GetWeaponEnchantInfo returns false in Forever).
local WEAPON_SLOT = { [16] = Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand or 0,
                      [17] = Enum and Enum.WeaponSlot and Enum.WeaponSlot.OffHand or 1 }
local ET = Enum and Enum.ItemEnchantType or {}
local TEMPORARY = ET.Temporary or 2
local IMBUE = ET.Imbue or 3 -- Firestone, Spellstone (and shaman weapons)

-- A Firestone or Spellstone on a weapon: an imbue-type enchant, or one
-- showing the imbue spell's icon (in case the client calls it temporary).
local imbueIcons
local function IsImbueEnchant(e)
    if e.enchantType == IMBUE then return true end
    if not imbueIcons then
        imbueIcons = {}
        for _, sid in ipairs(ns.IMBUE_SPELLS) do
            local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(sid)
            if icon then imbueIcons[icon] = true end
        end
    end
    return e.enchantIconID and imbueIcons[e.enchantIconID] or false
end

-- Poison enchants, by ID (Instant, Deadly, Crippling, Mind-numbing, Wound,
-- every rank), so no names are needed. Any enchant showing a poison item's
-- icon counts too, in case Forever gives them new IDs.
local POISON_ENCHANTS = {}
for _, e in ipairs({ 323, 324, 325, 623, 624, 625, 7, 8, 626, 627, 2630, 22, 603,
                     35, 23, 643, 703, 704, 705, 706 }) do POISON_ENCHANTS[e] = true end
local poisonIcons, poisonIconsDone = {}, false
local function IsPoisonEnchant(e)
    if e.enchantID and POISON_ENCHANTS[e.enchantID] then return true end
    if not poisonIconsDone and C_Item and C_Item.GetItemIconByID then
        local all = true
        for id, kind in pairs(ns.WEAPON_BUFF_KIND) do
            if kind == "poison" then
                local icon = C_Item.GetItemIconByID(id)
                if icon then poisonIcons[icon] = true else all = false end
            end
        end
        poisonIconsDone = all
    end
    return e.enchantIconID and poisonIcons[e.enchantIconID] or false
end

-- The enchants on the weapon in a hand, each { enchantType, timeLeft (seconds
-- or nil), enchantID, enchantIconID }; empty while the client won't say.
local function HandEnchants(invSlot)
    local list = {}
    if not (C_Item and C_Item.GetWeaponEnchantInfo) then return list end
    local ok, enchants = pcall(C_Item.GetWeaponEnchantInfo, WEAPON_SLOT[invSlot])
    if not ok or type(enchants) ~= "table" or U.Sealed(enchants) then return list end
    for _, e in ipairs(enchants) do
        if type(e) == "table" and e.hasEnchant and not U.Sealed(e.hasEnchant) then
            local ms = not U.Sealed(e.timeLeft) and e.timeLeft or nil
            list[#list + 1] = {
                enchantType = not U.Sealed(e.enchantType) and e.enchantType or nil,
                timeLeft = (ms and ms > 0) and ms / 1000 or nil, -- milliseconds, as the old call gave
                enchantID = not U.Sealed(e.enchantID) and e.enchantID or nil,
                enchantIconID = not U.Sealed(e.enchantIconID) and e.enchantIconID or nil,
            }
        end
    end
    return list
end

-- Both hands: { sub = weapon subclass or nil, stone = seconds left on a
-- temporary enchant that isn't a poison (a stone or oil) or false, poison =
-- seconds left on a poison or false, imbue = the same for a Firestone or
-- Spellstone }. A time of 0 means on, time unknown.
local handsCache, handsAt
local function Hands()
    local now = GetTime()
    if handsCache and handsAt == now then return handsCache end
    local hands = {}
    for _, slot in ipairs({ 16, 17 }) do
        local h = { sub = HeldWeapon(slot), slot = slot, stone = false, poison = false, imbue = false }
        if h.sub then
            for _, e in ipairs(HandEnchants(slot)) do
                local secs = e.timeLeft or 0
                if IsPoisonEnchant(e) then
                    h.poison = math.max(h.poison or 0, secs)
                elseif IsImbueEnchant(e) then
                    h.imbue = math.max(h.imbue or 0, secs)
                elseif e.enchantType == TEMPORARY or e.enchantType == nil then
                    h.stone = math.max(h.stone or 0, secs)
                end
            end
        end
        hands[#hands + 1] = h
    end
    handsCache, handsAt = hands, now
    return hands
end

local function IsPoison(id) return id and ns.WEAPON_BUFF_KIND[id] == "poison" or false end
local function IsImbue(id) return id and ns.WEAPON_BUFF_KIND[id] == "imbue" or false end

-- The time left on the first weapon this item fits (main hand first),
-- whether a weapon it fits is missing it, and the least time left on any
-- weapon it fits. A poison looks for a poison
-- enchant; a Firestone or Spellstone for an imbue, on the main hand only
-- (it goes on one weapon); a stone or oil for any other temporary enchant.
local function WeaponBuffState(id)
    local poison, imbue = IsPoison(id), IsImbue(id)
    local left, bare, least = nil, false, nil
    for _, h in ipairs(Hands()) do
        if Fits(id, h.sub) and not (imbue and h.slot ~= 16) then
            local mine
            if poison then mine = h.poison elseif imbue then mine = h.imbue else mine = h.stone end
            if mine then
                if mine > 0 then
                    left = left or mine
                    least = math.min(least or mine, mine)
                end
            else
                bare = true
            end
        end
    end
    return left, bare, least
end

-- Snoozing (from the tent's right-click menu): every reminder glow, and the
-- pop-outs that come with them, stays off until then. Saved per character
-- as a clock time, so it carries through a reload.
local function Snoozed(kit)
    return (kit.cdb.snoozeUntil or 0) > time()
end

ns.Snoozed = Snoozed

local function SnoozeLeft(kit)
    return math.max(0, (kit.cdb.snoozeUntil or 0) - time())
end

-- A Firestone or Spellstone you have none of: the Create spell for the best
-- one of that kind you know, or nil.
local function CreateFor(id)
    if not (IsImbue(id) and U.ItemCount(id) == 0) then return nil end
    local group, best, bestItem = ns.IMBUE_GROUP[id], nil, nil
    for item, spell in pairs(ns.IMBUE_CREATE) do
        -- (item IDs rise with rank in both kinds, so the highest is the best)
        if ns.IMBUE_GROUP[item] == group and U.Known(spell) and (not bestItem or item > bestItem) then
            best, bestItem = spell, item
        end
    end
    return best
end

-- Each "your pick" slot has its own two reminder boxes (settings > Buttons,
-- as in Warlock Kit): Remind (with the kit closed it pops out beside the
-- tent, or in Kit Core's reminder panel) and Glow (it lights up, on the kit
-- and as its popped-out copy). Both on to start with.
local function RemindOn(kit, key) return kit.db["pop_" .. key] ~= false end
local function GlowOn(kit, key) return kit.db["glow_" .. key] ~= false end

-- Reminding before a buff runs out, not only once it's gone (as Warlock Kit
-- does). kit.db.earlyAt: how long before, in seconds, for every reminder (0:
-- off); kit.db.early[key]: one reminder's own (0: off for that one; nil: the
-- one for all). key: a pick slot's, or "dial_" and a timer's.
local Early = {
    CHOICES = { 30, 60, 120, 180, 300 },     -- for all of them
    OWN = { 30, 60, 120, 180, 300, 600 },    -- one reminder's own
}
function Early.At(kit, key)
    local db = kit.db
    local v = type(db.early) == "table" and db.early[key]
    if not v then v = db.earlyAt end
    return tonumber(v) or 0
end
-- left: seconds left; full: how long the buff lasts, if known (a time as
-- long as the buff itself would remind you all the time: not then).
function Early.Low(kit, key, left, full)
    local at = Early.At(kit, key)
    if not left or at <= 0 or (full and full > 0 and at >= full) then return false end
    return left < at
end

-- What a pick slot's reminder is waiting for, or nil. It depends on what the
-- slot holds: "weapon" while a weapon its stone, oil or poison fits has none
-- on it (with one in your bags, or a Firestone or Spellstone you can make);
-- "buff" while you don't have the buff of the elixir, flask or food in it
-- (ns.SLOT_BUFFS, ns.WELL_FED_FOOD); "soon" while either is running out,
-- with the seconds left. Nothing while the reminders are snoozed.
local function PickNeed(kit, btn)
    local id = btn.itemID
    if not id or Snoozed(kit) then return nil end
    local key = btn.slot.key
    if IsWeaponBuff(id) then
        if not (U.Owned(id) or CreateFor(id)) then return nil end
        local _, bare, least = WeaponBuffState(id)
        if bare then return "weapon" end
        if Early.Low(kit, key, least) then return "soon", least end
        return nil
    end
    if not U.Owned(id) then return nil end
    local left, full = Buffs.Left(kit, id)
    if left == nil then return nil end
    if left == false then return "buff" end
    if Early.Low(kit, key, left, full) then return "soon", left end
    return nil
end


---------------------------------------------------------------------------
-- Which item a slot holds
---------------------------------------------------------------------------

local function ChooseItem(kit, slot)
    if slot.pick then return kit.cdb.picks[slot.key] end -- keeps your pick even at 0
    local pick = kit.cdb.picks[slot.key]
    if pick and U.Owned(pick) and U.InList(slot.items, pick) then return pick end
    for _, id in ipairs(slot.items) do
        if U.Owned(id) then return id end
    end
    -- Nothing owned: show the entry-level one greyed out (a profession's tier 1
    -- object; your faction's banner for Tailoring).
    if slot.empty then return slot.empty end
    if slot.profKey == "tailoring" then
        return (UnitFactionGroup and UnitFactionGroup("player") == "Horde") and 279972 or 279973
    end
    return slot.items[#slot.items]
end

---------------------------------------------------------------------------
-- Camp timers: Camp Benefits and Well Fed under the tent. The rest
-- countdown sweeps over the tent itself.
---------------------------------------------------------------------------

local DIAL = 30
local DIAL_DOCKED = 20
local DIAL_EDGE = 24 -- on a screen edge (or in a Kit Dock box): a little smaller, so the two on the rim don't touch
local dials = {}
ns.dials, ns.DIAL, ns.DIAL_EDGE = dials, DIAL, DIAL_EDGE

local function AuraTooltip(kit, owner, key)
    kit:TipOwner(owner)
    local a = auras[key]
    if not a and key == "benefits" then
        GameTooltip:AddLine("No camp benefits")
        GameTooltip:AddLine("Place camp objects at a campfire and /sit by it for about a minute to get their buffs.", 1, 1, 1, true)
        return
    elseif not a and key == "wellFed" then
        GameTooltip:AddLine("Not Well Fed")
        GameTooltip:AddLine("Eat food that makes you Well Fed (cooked food, or Cookie's Feast at camp).", 1, 1, 1, true)
        return
    end
    -- The live aura tooltip, same as your buff bar.
    if a and a.instance then
        local fn = a.harmful and GameTooltip.SetUnitDebuffByAuraInstanceID or GameTooltip.SetUnitBuffByAuraInstanceID
        if fn and pcall(fn, GameTooltip, "player", a.instance, a.harmful and "HARMFUL" or "HELPFUL")
            and GameTooltip:NumLines() > 0 then
            return
        end
        kit:TipOwner(owner)
    end
    GameTooltip:SetSpellByID(ns.AURA[key] or ns.WELL_FED_SPELL)
end

local function ToggleDialPin(kit, key)
    if InCombatLockdown() then return end
    local k = "dial_" .. key
    kit.cdb.pinned[k] = not kit.cdb.pinned[k]
    for _, t in ipairs(ns.DIALS) do
        if t.key == key then kit:Print(t.label .. (kit.cdb.pinned[k] and ": always shown." or ": shows when it's missing.")) end
    end
    kit:Refresh(false)
    kit:SettingsChanged()
end

local function MakeDials(kit)
    for _, t in ipairs(ns.DIALS) do
        local f = CreateFrame("Frame", "CampingKitDial_" .. t.key, kit.holder)
        f:SetSize(DIAL, DIAL)
        f:SetFrameLevel(14)
        f:SetPoint("CENTER", kit.kit, "CENTER", t.x, t.y)
        f:EnableMouse(true)
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetPoint("TOPLEFT", 2, -2)
        f.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        local mask = f:CreateMaskTexture()
        mask:SetTexture(MEDIA .. "circle_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(f.icon)
        f.icon:AddMaskTexture(mask)
        f.time = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        f.ring = f:CreateTexture(nil, "OVERLAY", nil, 6)
        f.ring:SetAllPoints()
        f.ring:SetTexture(MEDIA .. "ring_prof_64", nil, nil, "LINEAR")
        f.def = t
        f.key, f.label = t.key, t.label
        f.stack = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        f.stack:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 1)
        if t.always then
            -- A tight halo whose brightest band sits on the border, plus the
            -- border itself brightened, pulsing together.
            kit:AddGlow(f, "glow_ring", 1.3)
            f.glowBorder = f:CreateTexture(nil, "OVERLAY", nil, 7)
            f.glowBorder:SetAllPoints(f.ring)
            f.glowBorder:SetTexture(MEDIA .. "ring_prof_64", nil, nil, "LINEAR")
            f.glowBorder:SetBlendMode("ADD")
            f.glowBorder:SetVertexColor(GLOW[1], GLOW[2], GLOW[3])
            f.glowBorder:Hide()
            f.glow:HookScript("OnShow", function() f.glowBorder:Show() end)
            f.glow:HookScript("OnHide", function() f.glowBorder:Hide() end)
        end
        f.pin = f:CreateTexture(nil, "OVERLAY", nil, 7)
        f.pin:SetTexture(MEDIA .. "pin_dot", nil, nil, "LINEAR")
        f.pin:SetSize(9, 9)
        f.pin:SetPoint("CENTER", f, "CENTER", -10, 10)
        f.pin:Hide()
        f:SetScript("OnEnter", function(self)
            kit:Hover(true)
            AuraTooltip(kit, self, self.key)
            GameTooltip:AddLine(kit.cdb.pinned["dial_" .. self.key] and "Shift-right-click: stop always showing"
                or "Shift-right-click: always show, even with the kit closed", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        f:SetScript("OnLeave", function() kit:Hover(false) end)
        f:SetScript("OnMouseUp", function(self, button)
            if button == "RightButton" and IsShiftKeyDown() then ToggleDialPin(kit, self.key) end
        end)
        f:Hide()
        dials[#dials + 1] = f
    end
end

-- Time text: beside the timer off an edge (below it, turned with the layout);
-- on an edge, inside its bottom so the timers stack in a column.
local TIME_POINT = { up = { "BOTTOM", "TOP", 0, 1 }, down = { "TOP", "BOTTOM", 0, -1 },
                     left = { "RIGHT", "LEFT", -3, 0 }, right = { "LEFT", "RIGHT", 3, 0 } }
local function SizeDial(kit, f, compact)
    local size = compact and DIAL_DOCKED or (kit.edgeSide and DIAL_EDGE) or DIAL
    local where = kit.edgeSide and "edge" or kit:FaceDir("down")
    if f.timeAt ~= where then
        f.timeAt = where
        f.time:ClearAllPoints()
        if where == "edge" then
            f.time:SetPoint("BOTTOM", f, "BOTTOM", 0, -2)
        else
            local p = TIME_POINT[where]
            f.time:SetPoint(p[1], f, p[2], p[3], p[4])
        end
    end
    if f.sizedFor == size then return end
    f.sizedFor = size
    f:SetSize(size, size)
    if f.glow then f.glow:SetSize(size * 1.3, size * 1.3) end
    local p = size / DIAL * 10
    f.pin:ClearAllPoints()
    f.pin:SetPoint("CENTER", f, "CENTER", -p, p)
    f.pin:SetSize(compact and 7 or 9, compact and 7 or 9)
    f.time:SetShown(not compact)
end

local function DialText(f)
    local a = auras[f.key]
    local left = a and a.exp and a.exp > 0 and (a.exp - GetTime()) or nil
    f.time:SetText(left and left > 0 and U.FormatLeft(left) or "")
end

-- Which timers show. Camp Benefits and Well Fed are always in view with the
-- kit open: greyed out (and glowing, if its Glow is on) while you don't have
-- the buff. With the kit closed, a timer shows if it's pinned, or while its
-- buff is missing if its Remind is on. Returns true if any came or went.
local function PaintTimers(kit)
    -- (not for Kit Core's trial layout of the other state, open or closed:
    -- the timers aren't secure, so they don't need one, and painting them for
    -- it showed and hid them on every refresh, flashing on a screen edge)
    if not kit.built or #dials == 0 or kit.trial then return false end
    local changed = false
    for _, f in ipairs(dials) do
        local t = f.def
        local a = auras[f.key]
        local always = t.always and (not t.needsItem or U.Owned(t.needsItem))
        if t.showSetting and not kit.db[t.showSetting] then a, always = nil, false end -- turned off
        f.stack:SetText(a and a.count and a.count > 1 and a.count or "")
        -- (missing, or running out with "Remind before buffs run out" on)
        local left, full = Buffs.TimeLeft(a)
        if a and not left then a = nil end -- (it ran out while the game hid your buffs)
        local missing = always and not Snoozed(kit)
            and (not a or Early.Low(kit, "dial_" .. f.key, left, full))
        f.wantPop = (missing and kit.db[t.popSetting] ~= false) and true or false
        f.wantGlow = (missing and kit.db[t.glowSetting] ~= false) and true or false
        local compact = kit.compactAngle ~= nil
        local wasShown = f:IsShown()
        local pinned = kit.cdb.pinned["dial_" .. f.key]
        local wanted = kit.open or pinned or f.wantPop
        f.wouldShow = (a or always) and (pinned or f.wantPop) and kit.db.shown ~= false and true or false
        if (a or always) and wanted and not kit.tucked and not kit.quiet and not kit.away and kit.db.shown ~= false then
            f.icon:SetTexture(a and a.icon or U.SpellIcon(ns.AURA[f.key] or ns.WELL_FED_SPELL))
            f.icon:SetDesaturated(not a)
            f.ring:SetTexture(kit:SmallRingArt(f), nil, nil, "LINEAR")
            if f.glowBorder then f.glowBorder:SetTexture(kit:SmallRingArt(f), nil, nil, "LINEAR") end
            DialText(f)
            SizeDial(kit, f, compact)
            f:SetScale(kit.db.scale)
            f:Show()
            if f.quietFade then f.quietFade = nil end
            if (compact or kit.edgeSide) and not wasShown and kit.Dock and kit.Dock.Fade then kit.Dock.Fade(f, false) end
        elseif (kit.quiet or kit.away) and wasShown and kit.Dock and kit.Dock.Fade and not InCombatLockdown() then
            -- Put away in a Kit Dock box while another kit from it is open: fade.
            if not f.quietFade then
                f.quietFade = true
                kit.Dock.Fade(f, true, function()
                    f.quietFade = nil
                    if kit.quiet or kit.away then f:Hide() end
                end)
            end
        else
            f:Hide()
        end
        if f:IsShown() ~= wasShown then changed = true end
        f.pin:SetShown(pinned and true or false)
        kit:SetGlow(f, f.wantGlow)
    end
    return changed
end

---------------------------------------------------------------------------
-- What wants your attention: a buff missing or running out (with its Remind
-- or Glow on), or a pick slot whose reminder is due (a weapon needs its
-- stone, oil or poison; time to eat, or drink an elixir). When that set changes, the kit refreshes so the
-- right things pop out, by the tent or in the reminder panel.
---------------------------------------------------------------------------

local function AttentionReasons(kit)
    local why = {}
    for _, f in ipairs(dials) do
        if f.wantPop or f.wantGlow then why[#why + 1] = (f.label or f.key) .. " wanted" end
    end
    for _, slot in ipairs(ns.SLOTS) do
        local btn = slot.pick and kit.slots[slot.key]
        local need = btn and PickNeed(kit, btn)
        if need and (RemindOn(kit, slot.key) or GlowOn(kit, slot.key)) then
            why[#why + 1] = slot.key .. ":" .. need
        end
    end
    return why
end

local lastAttention
local function RequestRefresh(kit, delay)
    if kit.QueueRefresh then
        kit:QueueRefresh(delay)
    elseif C_Timer and C_Timer.After then
        C_Timer.After(delay or 0.35, function()
            if not InCombatLockdown() and kit.Refresh then kit:Refresh(false) end
        end)
    elseif kit.Refresh then
        kit:Refresh(false)
    end
end

-- Aura changes come in bursts (procs, totems, buffs): coalesce them into one
-- refresh instead of a full kit refresh for every event.
local function AuraChanged(kit)
    RequestRefresh(kit, 0.25)
end

local function CheckAttention(kit)
    local sig = table.concat(AttentionReasons(kit), "|")
    if sig ~= lastAttention then
        lastAttention = sig
        if C_Timer and not InCombatLockdown() then RequestRefresh(kit, 0) end
    end
end

---------------------------------------------------------------------------
-- Painting helpers
---------------------------------------------------------------------------

-- Pick slot extras: the time left on its item's buff (on the weapon it fits,
-- or on you; for food, only once it's running out, as the Well Fed timer has
-- it already), below it, and a glow while its reminder is due (PickNeed) and its Glow box is on. The
-- copy in the reminder panel follows.
local function PaintPickSlot(kit, btn)
    local id = btn.itemID
    local need, left = PickNeed(kit, btn)
    if id and not left then
        if IsWeaponBuff(id) then
            left = WeaponBuffState(id)
        elseif not ns.WELL_FED_FOOD[id] then
            left = Buffs.Left(kit, id)
        end
    end
    btn.note:SetText(left and left < math.huge and U.FormatLeft(left) or "")
    kit:SetGlow(btn, (need and GlowOn(kit, btn.slot.key)) and true or false)
    if btn.twin and kit.MirrorTwin then kit:MirrorTwin(btn) end
end

-- Seconds until an item is off cooldown (the global cooldown doesn't count).
local function CooldownLeft(id)
    local start, dur = U.ItemCooldown(id)
    if U.Sealed(start) or U.Sealed(dur) or not start or not dur or start == 0 or dur <= 1.5 then return 0 end
    return math.max(0, start + dur - GetTime())
end

-- A camp object's heads-up badge: the icon of a buff you already have that
-- cancels the object's bonus, in a small gold ring on the slot's corner.
-- Shown at a campfire while the camping cooldown is up.
local function AddClashBadge(kit, btn)
    local b = CreateFrame("Frame", nil, btn)
    b:SetSize(18, 18)
    b:SetFrameLevel(btn:GetFrameLevel() + 3) -- over the cooldown swipe
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    local mask = b:CreateMaskTexture()
    mask:SetTexture(MEDIA .. "circle_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(b.icon)
    b.icon:AddMaskTexture(mask)
    b.ring = b:CreateTexture(nil, "OVERLAY")
    b.ring:SetAllPoints()
    b:SetPoint("CENTER", btn, "CENTER", -15, 15)
    b:Hide()
    btn.clash = b
end

local function PaintClash(kit, btn)
    local c, id = ClashFor(kit, btn), btn.itemID
    local wanted = c and id and U.Owned(id) and AtCamp() or false
    local left = wanted and CooldownLeft(id) or 0
    local show = wanted and left == 0
    if show then
        btn.clash.icon:SetTexture(c.icon or 134400)
        btn.clash.ring:SetTexture(kit:SmallRingArt(btn.clash), nil, nil, "LINEAR")
        btn.clash:ClearAllPoints()
        btn.clash:SetPoint("CENTER", btn, "CENTER", btn.isRound and -13 or -15, btn.isRound and 13 or 15)
    end
    btn.clash:SetShown(show and true or false)
    if wanted and left > 0 and C_Timer then
        local at = GetTime() + left
        if not btn.clashAt or math.abs(btn.clashAt - at) > 1 then
            btn.clashAt = at
            C_Timer.After(left + 0.2, function()
                if btn.clashAt ~= at then return end
                btn.clashAt = nil
                kit:PaintAll()
            end)
        end
    end
end

---------------------------------------------------------------------------
-- Profession buttons: small round buttons under each camp object (Cooking
-- under the campfire).
---------------------------------------------------------------------------

local function ApplyProfShape(kit, sb)
    sb.ring:SetTexture(kit:SmallRingArt(sb), nil, nil, "LINEAR") -- (ring art for its size on screen)
end

local function ApplyProfShapes(kit)
    for _, btn in pairs(kit.slots) do
        if btn.sub then ApplyProfShape(kit, btn.sub) end
    end
end

local function ProfKey(data) return data.campfire and "cooking" or data.profKey end

local function ProfSub(data)
    return {
        key = "prof_" .. data.key, label = "Profession", below = true,
        binding = data.campfire and "Open Cooking" or ("Open " .. data.label:lower() .. " profession"),
        Update = function(kit, sb)
            local key = ProfKey(data)
            local known = ProfessionKnown(key)
            sb.profKey, sb.unknown = key, not known
            -- Fishing and First Aid (anyone can learn them) always show, greyed
            -- out until you do. Others only once learned.
            if not kit.db.showProfButtons or kit.compactAngle or not (known or data.profession ~= nil) then
                sb.hidden = true
                return
            end
            if not sb.hasOpen then
                sb:SetAttribute("_ckprof", function(b)
                    if kit:Debounced() then OpenProfession(kit, b.profKey) end
                end)
                sb.hasOpen = true
            end
            local rank = known and KnownRank(key)
            if rank then
                sb:SetAttribute("type", "spell")
                sb:SetAttribute("spell", rank)
            elseif known then
                sb:SetAttribute("type", "ckprof")
                sb:SetAttribute("spell", nil)
            else
                sb:SetAttribute("type", nil) -- not learned: the click does nothing
                sb:SetAttribute("spell", nil)
            end
        end,
        Paint = function(kit, sb)
            local p = sb.profKey and ns.PROFESSIONS[sb.profKey]
            sb.icon:SetTexture(p and U.SpellIcon(p.icon) or 134400)
            sb.icon:SetDesaturated(sb.unknown and true or false)
        end,
        Tooltip = function(kit, sb)
            local p = sb.profKey and ns.PROFESSIONS[sb.profKey]
            GameTooltip:AddLine(p and p.label or "Profession")
            if sb.unknown then
                GameTooltip:AddLine("You haven't learned " .. (p and p.label or "this profession")
                    .. " yet. Any " .. (p and p.label or "profession") .. " trainer can teach it.", 1, 0.3, 0.3, true)
            else
                GameTooltip:AddLine("Click: open " .. (p and (p.window or p.label) or "the profession") .. " to craft", 0.3, 1, 0.4)
            end
        end,
    }
end

---------------------------------------------------------------------------
-- The slots (Data.lua)
---------------------------------------------------------------------------

local CLEAR = "clear"

-- (CreateFor, a Firestone or Spellstone's Create spell, is with the reminders above)

local function SlotUpdate(kit, btn)
    local data = btn.slot.data
    local id = ChooseItem(kit, data)
    assigned[data.key] = id
    btn.itemID = id
    if data.pick then
        -- A macro: "/use" the item, and for a weapon buff also put it on
        -- the weapon or open the character panel (see the slot's PreClick).
        btn:SetAttribute("type", "macro")
    else
        btn:SetAttribute("type", "item")
        btn:SetAttribute("item", id and ("item:" .. id) or nil)
    end
    if data.onlyIfOwned and not (id and U.Owned(id)) then btn.hidden = true end
end

local function SlotPaint(kit, btn)
    local data, id = btn.slot.data, btn.itemID
    local n = U.ItemCount(id)
    local uses = U.ItemUses(id)
    btn.icon:SetTexture(id and U.ItemIcon(id) or nil) -- nothing chosen: just the empty slot
    btn.count:SetText(uses > 1 and uses or "")
    if id then U.SetCooldown(btn.cooldown, U.ItemCooldown(id)) else btn.cooldown:Clear() end
    local blocked = n == 0 and not (data.pick and CreateFor(id)) -- (a click makes one)
    btn.icon:SetDesaturated(blocked)
    btn.icon:SetVertexColor(blocked and 0.6 or 1, blocked and 0.6 or 1, blocked and 0.6 or 1)
    if data.pick then PaintPickSlot(kit, btn) else kit:SetGlow(btn, false) end
    if btn.clash then PaintClash(kit, btn) end
end

local function SlotTooltip(kit, btn)
    local data, id = btn.slot.data, btn.itemID
    if data.pick and not id then
        GameTooltip:AddLine("Your pick")
        GameTooltip:AddLine("Drag " .. AcceptsText(kit.db) .. " here, or right-click to choose from what you carry. Weapon buffs are sharpening stones, weightstones, oils, poisons, Firestones and Spellstones.", 1, 1, 1, true)
    elseif id then
        GameTooltip:SetItemByID(id)
        -- An elixir, flask or food: whether you have its buff.
        local left = nil
        if data.pick and not IsWeaponBuff(id) then left = Buffs.Left(kit, id) end
        if left == false then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("You don't have this buff.", GLOW[1], GLOW[2], GLOW[3])
        elseif left then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(left < math.huge and ("You have this buff: " .. U.FormatLeft(left) .. " left.") or "You have this buff.", 0.3, 1, 0.4)
        end
        if not U.Owned(id) then
            GameTooltip:AddLine(" ")
            local create = data.pick and CreateFor(id)
            if create then
                GameTooltip:AddLine("None in your bags. Click to cast " .. (U.SpellName(create) or "Create") .. ".", 0.3, 1, 0.3, true)
            else
                GameTooltip:AddLine("None in your bags.", 1, 0.3, 0.3)
            end
        end
    else
        GameTooltip:AddLine(data.profLabel or data.label)
        GameTooltip:AddLine(data.primary and "No second profession with camp objects yet." or "Nothing for this slot yet.", 1, 0.3, 0.3, true)
    end
    local clash = id and ClashFor(kit, btn)
    if clash then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("You already have " .. clash.name .. ", so you won't get this one's bonus.", 1, 0.82, 0, true)
    elseif id and data.profKey and ns.CAMP_CONFLICTS[data.profKey] then
        -- A tier 1 object (the one with a bonus): say which class buff it doesn't stack with.
        local p = ns.PROFESSIONS[data.profKey]
        for i = #p.recipes, #p.items do
            if p.items[i] == id then
                local name = ns.Camp.Competes(ns.Camp.ObjectBySpell(p.recipes[#p.recipes]))
                if name then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine("Doesn't stack with " .. name .. ".", 1, 0.55, 0.25, true)
                end
                break
            end
        end
    end
    -- A camp object you can place: its bonus at each level, yours highlighted.
    local brackets = id and data.profKey and ns.Camp.Brackets(data.profKey)
    if brackets then
        local lvl = UnitLevel("player") or 1
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Bonus by level")
        for _, b in ipairs(brackets) do
            local range = b.to > b.from and (b.from .. "-" .. b.to) or tostring(b.from)
            local mine = lvl >= b.from and lvl <= b.to
            if mine then
                GameTooltip:AddDoubleLine(range, b.text, 0.25, 0.82, 0.29, 0.25, 0.82, 0.29)
            else
                GameTooltip:AddDoubleLine(range, b.text, 0.62, 0.62, 0.62, 0.62, 0.62, 0.62)
            end
        end
    end
end

-- Kit Core shows at most this many choices in a slot's grid and drops the rest.
local MAX_CHOICES = 24

-- What a pick slot's grid offers, most useful first, trimmed to fit with
-- room left for "Clear this slot": the slot's current item, then stones,
-- oils and poisons for the weapons you're holding, then food and drink,
-- then any extra kinds turned on in settings (potions and so on), then
-- weapon buffs for weapons you aren't. Alphabetical within each.
local function PickChoices(kit, data)
    local current = kit.cdb.picks[data.key]
    local hands = Hands()
    local function Rank(id)
        if id == current then return 1 end
        if IsWeaponBuff(id) then
            for _, h in ipairs(hands) do
                if Fits(id, h.sub) then return 2 end
            end
            return 5
        end
        if IsFoodDrink(id) then return 3 end
        return 4
    end
    local rank, name = {}, {}
    local list = BagItems(kit.db)
    for _, id in ipairs(list) do
        rank[id] = Rank(id)
        name[id] = U.ItemName(id) or tostring(id)
    end
    table.sort(list, function(a, b)
        if rank[a] ~= rank[b] then return rank[a] < rank[b] end
        if name[a] ~= name[b] then return name[a] < name[b] end
        return a < b
    end)
    local room = MAX_CHOICES - (current and 1 or 0)
    while #list > room do table.remove(list) end
    if current then list[#list + 1] = false end -- "clear", always last and always there
    return list
end

local function SlotChoices(kit, btn)
    local data = btn.slot.data
    local opts = {}
    if data.pick then
        opts = PickChoices(kit, data)
    else
        for _, id in ipairs(data.items or {}) do if U.Owned(id) then opts[#opts + 1] = id end end
    end
    local list = {}
    for _, id in ipairs(opts) do
        if id then
            list[#list + 1] = {
                icon = U.ItemIcon(id), item = id, pick = id, close = true,
                selected = function() return assigned[data.key] == id end,
                count = function() return U.ItemUses(id) end,
                hint = "Click to put this in the slot",
            }
        else
            list[#list + 1] = {
                icon = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", label = "Clear this slot", pick = CLEAR, close = true,
                hint = "Click to empty the slot",
            }
        end
    end
    return list
end

-- The hand a sharpening stone, weightstone or oil goes on: of the weapons it
-- fits, the one whose stone or oil runs out first (a bare one before any,
-- the main hand on a tie). nil if none fits, or for poisons (a rogue picks
-- which hand gets which) and Firestones/Spellstones (they cast themselves).
local function StoneHand(id)
    if not id or IsPoison(id) or IsImbue(id) or U.ItemCount(id) == 0 then return nil end
    local best, bestLeft
    for _, h in ipairs(Hands()) do
        if Fits(id, h.sub) then
            local left = h.stone or -1 -- (false: nothing on it)
            if not best or left < bestLeft then best, bestLeft = h.slot, left end
        end
    end
    return best, bestLeft and bestLeft >= 0
end

-- The Accept button of the game's "Replace enchant?" popup, to /click from
-- the macro when the weapon already has a stone or oil (ReplaceEnchant() is
-- protected, but a /click in the same secure macro is not: the popup opens
-- during "/use 16"). Only while no popup is up, so it lands in the first one;
-- otherwise nil and you confirm it yourself. If no popup opens after all (the
-- stone didn't go on), the click does nothing: the game's popup ignores
-- clicks while it's hidden.
local function ReplaceAccept()
    for i = 1, (STATICPOPUP_NUMDIALOGS or 4) do
        local f = _G["StaticPopup" .. i]
        if f and f:IsShown() then return nil end
    end
    return _G.StaticPopup1Button1 and "StaticPopup1Button1" or nil
end

-- One click does it all, as in Consumables Manager: "/use" the item, then
-- "/use 16" or "/use 17" so it lands on the weapon. A stone or oil goes on
-- the weapon it fits whose buff runs out first; a Firestone or Spellstone
-- on the main hand, and with none left the click makes one instead. If the
-- weapon already has a buff, the game's "Replace enchant?" question is
-- answered too. A poison (a rogue picks the hand), or a stone no weapon in
-- hand fits, opens the character panel instead, so your weapons are right
-- there to click ("/click" on the character button; opening it from addon
-- code taints it).
-- The macro for item id. atClick: it's being clicked right now (out of
-- combat), so the "Replace enchant?" answer can go in too. Otherwise (made
-- ahead, on a refresh) it's left out, so a click later on, in combat, can't
-- answer some other popup that happens to be up by then.
local function PickMacro(id, atClick)
    local text = id and ("/use item:" .. id) or ""
    local hand, replacing
    if id and IsImbue(id) then
        local create = CreateFor(id)
        local name = create and U.SpellName(create)
        if name then return "/cast " .. name end
        if U.ItemCount(id) > 0 then
            hand, replacing = 16, Hands()[1].imbue and true or false
        end
    elseif id and IsWeaponBuff(id) then
        hand, replacing = StoneHand(id)
    end
    if hand then
        text = text .. "\n/use " .. hand
        local accept = atClick and replacing and ReplaceAccept()
        if accept then text = text .. "\n/click " .. accept end
    elseif id and IsWeaponBuff(id) and not IsImbue(id) and CharacterMicroButton and not (CharacterFrame and CharacterFrame:IsShown()) then
        text = text .. "\n/click CharacterMicroButton"
    end
    return text
end

-- Made fresh as it's clicked, and put back to the made-ahead one after.
local function PickClicks(b, src)
    b:HookScript("PreClick", function(self, mouse)
        if InCombatLockdown() or mouse ~= "LeftButton" then return end
        self:SetAttribute("macrotext", PickMacro(src.itemID, true))
    end)
    b:HookScript("PostClick", function(self)
        if InCombatLockdown() then return end
        self:SetAttribute("macrotext", PickMacro(src.itemID))
    end)
end

local function PickSetup(kit, btn)
    PickClicks(btn, btn)
end

-- Its copy in Kit Core's reminder panel (Kit Core makes it the first time
-- it's needed, and copies the slot's macro over whenever it changes) makes
-- its macro the same way as it's clicked.
local function PickTwinSetup(btn)
    local t = btn.twin
    if not t or t.ckPick or InCombatLockdown() then return end
    t.ckPick = true
    PickClicks(t, btn)
end

local function DropOnPick(kit, btn)
    if InCombatLockdown() then return end
    local kind, id = GetCursorInfo()
    if kind ~= "item" or not id then return end
    if not Accepts(id, kit.db) then
        if UIErrorsFrame then UIErrorsFrame:AddMessage("That slot takes " .. AcceptsText(kit.db) .. ".", 1, 0.3, 0.3) end
        return
    end
    kit.cdb.picks[btn.slot.key] = id
    ClearCursor()
    kit:Refresh(false)
end

-- The sit button: the game's own command for the Sit emote, in this client's
-- language (found by the emote's token), or /sit if the client doesn't list it.
local sitCommand
local function SitCommand()
    if sitCommand then return sitCommand end
    sitCommand = "/sit"
    for i = 1, 1000 do
        if _G["EMOTE" .. i .. "_TOKEN"] == "SIT" then
            sitCommand = _G["EMOTE" .. i .. "_CMD1"] or sitCommand
            break
        end
    end
    return sitCommand
end

local function SitSlot(s, x, y)
    return {
        key = s.key, label = s.label, pos = { x, y }, data = s, small = true, rim = true, noPin = true,
        noPanel = true, -- (only any use at the fire: stays by the tent, out of Kit Core's reminder panel)
        binding = "Sit",
        Pop = function() return AtCamp() end,
        Update = function(kit, btn)
            btn:SetAttribute("type", "macro")
            btn:SetAttribute("macrotext", SitCommand())
            if not AtCamp() then btn.hidden = true end
        end,
        Paint = function(kit, btn)
            U.SetIcon(btn, "Interface\\Icons\\Spell_Nature_Sleep")
            btn.cooldown:Clear()
        end,
        Tooltip = function()
            GameTooltip:AddLine("Sit")
            GameTooltip:AddLine("Sit by the fire for about a minute to get the camp's bonuses.", 1, 1, 1, true)
        end,
    }
end

local slots = {}
for _, s in ipairs(ns.SLOTS) do
    local x, y = SlotOffset(s)
    local d = {
        key = s.key, label = s.label, pos = { x, y }, grid = s.grid, data = s,
        Update = SlotUpdate, Paint = SlotPaint, Tooltip = SlotTooltip,
        Choices = SlotChoices, flyout = "right", perRow = 3,
        flyoutHint = s.pick and "Right-click: choose what goes here" or "Right-click: choose type",
        nothing = s.pick and "Nothing in your bags these slots take."
            or ("You have nothing for the " .. s.label:lower() .. " slot to choose from."),
        OnPick = function(kit, btn, value)
            kit.cdb.picks[btn.slot.key] = (value ~= CLEAR) and value or nil
        end,
        binding = "Use " .. s.label:lower() .. " slot",
    }
    if s.row then
        d.noPin = true -- camp objects: placed at a camp, not kept out
        d.sub = ProfSub(s)
        d.flyGap = 24 -- the flyout clears the profession button under it
        d.Setup = AddClashBadge
    end
    if s.pick then
        d.Setup = PickSetup
        d.OnDrop = DropOnPick
        -- The macro's made ahead too (PreClick makes it again as it's
        -- clicked), so its copy in the reminder panel has it from the start.
        d.Update = function(kit, btn)
            SlotUpdate(kit, btn)
            btn:SetAttribute("macrotext", PickMacro(btn.itemID))
        end
        d.Paint = function(kit, btn)
            SlotPaint(kit, btn)
            PickTwinSetup(btn)
        end
        -- With the kit closed, a pick slot whose reminder is due (its buff
        -- is missing or running out: PickNeed) pops out, if its Remind box is on: beside the tent, or in
        -- the reminder panel. Pinned, it stays by the tent and its copy goes
        -- in the panel too (panelPinned, below).
        d.Pop = function(kit, btn) return RemindOn(kit, s.key) and PickNeed(kit, btn) ~= nil end
        -- Right-click its copy in the reminder panel: the same choices, there.
        d.panelFlyout = true
    end
    if s.sit then d = SitSlot(s, x, y) end
    slots[#slots + 1] = d
end

---------------------------------------------------------------------------
-- The kit
---------------------------------------------------------------------------

local function Refresh(kit) kit:Refresh(false) end

local function TentGlows(kit)
    return (kit.db.campGlow and not Snoozed(kit) and AtCamp() and not auras.benefits) and true or false
end

-- What shows and glows changes with a snooze: redo it now (after combat,
-- if need be; the glows go at once either way).
local function AfterSnooze(kit)
    if InCombatLockdown() then kit.pending = true kit:PaintAll() else kit:Refresh(false) end
end

-- Wake up when the snooze runs out. An older wake-up for a snooze since
-- replaced finds it still snoozed and does nothing.
local function WakeLater(kit)
    if not (C_Timer and Snoozed(kit)) then return end
    C_Timer.After(SnoozeLeft(kit) + 1, function()
        if not Snoozed(kit) then
            kit.cdb.snoozeUntil = nil
            AfterSnooze(kit)
        end
    end)
end

-- seconds, or nil to wake the reminders now.
local function Snooze(kit, seconds)
    kit.cdb.snoozeUntil = seconds and (time() + seconds) or nil
    if seconds then
        kit:Print(("Reminder glows snoozed for %s."):format(U.FormatLeft(seconds)))
        WakeLater(kit)
    else
        kit:Print("Reminder glows are back on.")
    end
    AfterSnooze(kit)
end

-- "Only show near a campfire": away from a fire (no Campfire Nearby) the
-- tent, its pinned and popped slots and the timers go. The kit sits out of
-- Kit Dock (pin and boxes) the same way it does when hidden from settings,
-- so the other kits close up. Opening it (key binding, minimap button)
-- brings it back until it's closed. Out of combat only; a refresh when
-- combat ends catches up.
-- "Hide while you have Camp Benefits": the same stepping out, while the buff
-- has more than benefitsShowAt minutes left (0: as long as you have it).
-- A buff the client won't time (no expiry) counts as plenty left.
local function BenefitsLeft()
    local b = auras.benefits
    if not b then return nil end
    if not (b.exp and b.exp > 0) then return math.huge end
    return b.exp - GetTime()
end

-- How many seconds before Camp Benefits runs out the kit comes back: its own
-- setting, or sooner if the Camp Benefits reminder is set to remind sooner.
local function BenefitsShowAt(kit)
    local db = kit.db
    local at = (db.benefitsShowAt or 0) * 60
    if db.showBenefits ~= false and (db.benefitsPop ~= false or db.benefitsGlow ~= false) then
        at = math.max(at, Early.At(kit, "dial_benefits"))
    end
    return at
end

local function CoveredByBenefits(kit)
    if not kit.db.hideWithBenefits then return false end
    local left = BenefitsLeft()
    return left ~= nil and left > BenefitsShowAt(kit)
end

local function WantAway(kit)
    if kit.db.shown == false or kit.open then return false end
    if kit.db.onlyNearCamp and not AtCamp() then return true end
    return CoveredByBenefits(kit)
end

-- Hidden for Camp Benefits: wake when it drops under the set time (an older
-- wake-up for a buff since refreshed finds it still covered and waits again).
local function WakeForBenefits(kit)
    if not (C_Timer and kit.away and CoveredByBenefits(kit)) then return end
    local left = BenefitsLeft()
    if left == math.huge then return end -- (no timer: the buff dropping refreshes the kit)
    local wait = left - BenefitsShowAt(kit) + 0.5
    local key = auras.benefits.exp .. ":" .. BenefitsShowAt(kit)
    if kit.benefitsWake == key then return end -- (already set for this buff and time)
    kit.benefitsWake = key
    C_Timer.After(math.max(1, wait), function()
        if kit.benefitsWake == key then kit.benefitsWake = nil end
        if kit.away and not CoveredByBenefits(kit) then
            if InCombatLockdown() then kit.pending = true else kit:Refresh(false) end
        end
    end)
end

local function ApplyAway(kit)
    if kit.trial or InCombatLockdown() then return end
    local away = WantAway(kit)
    local changed = (kit.away or false) ~= away
    kit.away = away or nil
    local b = kit.kit
    local want = kit.db.shown ~= false and not kit.tucked and not away
    local fadingOut = b.awayFading
    if (b:IsShown() ~= want and not (away and fadingOut)) or (want and fadingOut) then
        local D = kit.Dock
        if D and D.Fade then
            if want then
                b.awayFading = nil -- (back before it finished fading: fade it in again)
                b:Show()
                D.Fade(b, false)
            else
                b.awayFading = true
                D.Fade(b, true, function()
                    b.awayFading = nil
                    if kit.away and not InCombatLockdown() then b:Hide() end
                end)
            end
        else
            b:SetShown(want)
        end
    end
    if away then WakeForBenefits(kit) end
    -- The dock asks IsHidden while it lays out; tell it once things settle.
    if changed and kit.Dock and kit.Dock.Layout then
        C_Timer.After(0, function() if not InCombatLockdown() then kit.Dock.Layout() end end)
    end
end

-- Pinned and popped slots go with the tent while it's away.
local function HookAway(kit)
    local base = kit.SlotVisible
    kit.SlotVisible = function(self, slot, btn)
        -- (all four answers back: the last, whether its reminder goes in the
        -- reminder panel, was dropped here, so none of the kit's reminders
        -- ever reached the panel. Its copy there stays while the tent is
        -- away: the panel is where you've asked for its reminders.)
        local visible, available, pop, panel = base(self, slot, btn)
        if self.away and not self.open then visible = false end
        return visible, available, pop, panel
    end
    local api = kit.Dock and kit.Dock.kits and kit.Dock.kits[kit.key]
    if api and api.IsHidden then
        local hidden = api.IsHidden
        api.IsHidden = function() return hidden() or (kit.away and true or false) end
    end
end

local SNOOZES = { { 5 * 60, "5 minutes" }, { 30 * 60, "30 minutes" }, { 60 * 60, "1 hour" } }

local function CopyValue(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = CopyValue(item) end
    return copy
end

local function BeforeDefaults(db, cdb)
    if db.settingsMigrated ~= nil then return end
    local root = rawget(_G, "WildsparkCharDB")
    local existing = type(root) == "table"
        and ((root.settingsMigrationBase and root.legacyCharacter == true) or (not root.settingsMigrationBase and (root.categories ~= nil or root.bodyScale ~= nil)))
    local legacy = rawget(_G, "CampingKitDB")
    if existing and type(legacy) == "table" then
        for key, value in pairs(legacy) do
            if db[key] == nil then db[key] = CopyValue(value) end
        end
    end
    db.settingsMigrated = true
end

ns.kit = Core.NewKit({
    addon = addonName,
    key = "ck",
    name = "WildFire",
    settingsTitle = "WildFire Settings",
    prefix = "CampingKit",
    color = "e0a040",
    media = MEDIA,
    db = "CampingKitCharDB",
    charDb = "CampingKitCharDB",
    BeforeDefaults = BeforeDefaults,
    glowColor = GLOW,
    defaults = {
        enabled = true,
        point = { "CENTER", "CENTER", -220, -180 },
        -- Each "your pick" slot's reminder (RemindOn, GlowOn): pop out while
        -- it's due, and glow. (Before 1.12: weaponGlow and poisonGlow, by kind.)
        pop_food = true, glow_food = true, pop_food2 = true, glow_food2 = true,
        pop_pick5 = true, glow_pick5 = true, pop_weapon = true, glow_weapon = true,
        pop_weapon2 = true, glow_weapon2 = true,
        earlyAt = 0,          -- remind this many seconds before a buff runs out too (0: only once it's gone); early[key]: one reminder's own (Early)
        -- Extra kinds the "your pick" slots take (ns.PICK_EXTRAS), all off:
        pickPotions = false, pickElixirs = false, pickFlasks = false,
        pickScrolls = false, pickBandages = false, pickGadgets = false,
        showProfButtons = true, -- the small buttons that open each profession's window
        showBenefits = true,  -- the timer icons under the tent, each can be turned off
        showWellFed = true,
        benefitsPop = true,   -- closed kit: the Camp Benefits timer pops out while you don't have the buff
        benefitsGlow = true,  -- ... and glows
        wellFedPop = true,    -- same for Well Fed
        wellFedGlow = true,
        campGlow = true,      -- glow the tent while you're near a campfire without Camp Benefits
        campClash = true,     -- badge a camp object whose bonus a buff you already have cancels
        hideInCombat = true,  -- camping can't be done in a fight (always: alwaysHideInCombat below)
        campPips = true,      -- closed kit at a camp: a small pip per camp slot
        campRow = true,       -- open kit at a camp: what's there, in a row over the kit
        campAnnounce = true,  -- the chat button that announces the camp
        campShare = true,     -- share camps with other kit users on your layer (CampNet.lua)
        campLookupHelp = true, -- answer when others look for camps on your layer (CampWhisper.lua, CampLookup.lua)
        campJoin = "ask",    -- a player wants an invite to a camp on your layer: "ask" you, "auto" invite, "never" (CampJoin.lua)
        campOthers = false,   -- optional reports from other addons and chat (CampOthers.lua)
        campWorldMap = true,  -- tent pins for camps on the world map
        campMinimap = true,   -- ... and on the minimap
        onlyNearCamp = false, -- hide the kit unless you have Campfire Nearby (ApplyAway)
        hideWithBenefits = false, -- hide the kit while you have Camp Benefits ...
        benefitsShowAt = 0,   -- ... until it has fewer than this many minutes left (0: until it's gone)
        -- Where the announce button posts (Camp.lua CHANNELS), any number of them:
        announceGeneral = true, announceSay = false, announceYell = false,
        announceGroup = false, announceGuild = false,
        announceCustom = false, -- post your own message instead of the kit's
        announceText = "",    -- that message, with {fire}, {pin}, {count}, {objects}, {looking}
    },
    dock = ns.Dock,
    optionsWindow = true, -- settings in the kit's own window (Kit Core v15)
    alwaysHideInCombat = true, -- (Kit Core v7: no "Hide in combat" setting; older copies keep it, on by default)
    staysInBox = true, -- ... except in a Kit Dock box (Kit Core v12)
    panelPinned = true, -- a pinned slot's reminder shows in the reminder panel too, as Warlock Kit's do (Kit Core v26)
    buttonTable = true, -- pin, remind (pop out) and glow per button in one table, as Warlock Kit's (Kit Core v24)
    slots = slots,
    menuOrder = ns.MENU_ORDER,
    divider = {
        y = DIVIDER_Y, width = 260, texture = "divider",
        below = { "fishing", "firstaid", "campfire", "prof1", "prof2" },
        edgeAfter = 1, -- on a screen edge: between the camp objects and your picks
    },
    -- On a screen edge the camp's own column goes between these two (Camp.lua),
    -- and the timers and sleeping bag sit on the tent's rim.
    edgeCols = {
        { "fishing", "firstaid", "campfire", "prof1", "prof2" },
        { "food", "food2", "pick5", "weapon", "weapon2" },
    },
    extraFrames = function(kit) return ns.Camp.Extras(kit) end,
    -- Open in a Kit Dock box: the timers (and sleeping bag) go in a column of
    -- their own after the others, not on the tent's rim (the box is there).
    EdgeExtraCol = function(kit, hypothetical, asOpen)
        local col = {}
        if not kit.parked then return col end
        for _, f in ipairs(dials) do
            if (hypothetical and ((asOpen and kit.db[f.def.showSetting] ~= false) or f.wouldShow))
                or (not hypothetical and f:IsShown()) then
                col[#col + 1] = { frame = f, size = DIAL_EDGE }
            end
        end
        local bag = kit.slots.bag
        if bag and ((hypothetical and ((asOpen and not bag.hidden) or bag.wouldShow)) or (not hypothetical and bag:IsShown() and not bag.closing)) then
            col[#col + 1] = { frame = bag, size = kit.BTN }
        end
        return col
    end,
    -- The timers: under the tent (turned with the layout); shrunk on the
    -- dock, small on the tent's rim a quarter turn either side of the fan.
    -- Then what's at the camp (Camp.lua).
    PlaceExtras = function(kit, angle)
        local half = kit:KitHalfUnits()
        for k, f in ipairs(dials) do
            if angle then
                if f:IsShown() then
                    local a = math.rad(angle + (k == 1 and -90 or 90))
                    kit:PlaceAt(f, (half - 2) * math.cos(a), (half - 2) * math.sin(a))
                end
            else
                kit:PlaceAt(f, kit:Face(f.def.x, f.def.y))
            end
        end
        ns.Camp.Place(kit, angle)
    end,
    slash = { "/ck", "/campingkit" },
    bindingHeader = "CAMPINGKIT",
    helpLines = { "/ck auras - list your buffs with spell IDs", "/ck layer - which layer the kit thinks you're on",
        "/ck object - what the game tells addons about the last object you moused over",
        "/ck net - your zone's camp channels: joined or turned away, and messages a minute",
        "/ck search - find a camp with a Loom, a Laboratory and so on, on any layer of your zone" },
    minimapArt = MEDIA .. "tent_closed_48",

    AfterBuild = function(kit)
        local db, cdb = kit.db, kit.cdb
        cdb.hideEmpty = nil -- option removed in 0.1.11
        db.campObjectGlow = nil -- camp object glow removed in 1.5.7
        db.popAtCamp = nil  -- auto pop-out at a camp removed in 0.1.26
        if (db.settingsVersion or 0) < 1 then
            db.hideInCombat = true -- make sure it's on after the 0.1.20 fix
            db.settingsVersion = 1
            kit:ApplyCombatHide()
        end
        if db.settingsVersion < 2 then
            db.roundSlots = true -- round slots are now the default (square is the opt-in)
            db.settingsVersion = 2
            kit:ApplyShapes()
        end
        if db.settingsVersion < 3 then
            -- 1.12: reminders per slot (Remind and Glow) instead of by kind.
            -- A kind you'd turned off stays off on the slots holding it now
            -- (its glow and its pop-out went together then), and a timer
            -- whose glow was off doesn't pop out either, as before.
            for _, s in ipairs(ns.SLOTS) do
                local id = s.pick and cdb.picks[s.key]
                if id and IsWeaponBuff(id) then
                    local off
                    if IsPoison(id) then off = db.poisonGlow == false else off = db.weaponGlow == false end
                    if off then db["pop_" .. s.key], db["glow_" .. s.key] = false, false end
                end
            end
            if db.benefitsGlow == false then db.benefitsPop = false end
            if db.wellFedGlow == false then db.wellFedPop = false end
            db.weaponGlow, db.poisonGlow = nil, nil
            db.settingsVersion = 3
        end
        for _, t in ipairs(ns.DIALS) do
            cdb.pinned["dial_" .. t.key] = cdb.pinned["dial_" .. t.key] and true or false
        end
        if not Snoozed(kit) then cdb.snoozeUntil = nil end
        WakeLater(kit)
        MakeDials(kit)
        for _, f in ipairs(dials) do f:SetScale(db.scale) end
        -- The rest countdown sweeps over the tent.
        local cd = CreateFrame("Cooldown", nil, kit.kit, "CooldownFrameTemplate")
        cd:SetPoint("TOPLEFT", 6, -6)
        cd:SetPoint("BOTTOMRIGHT", -6, 6)
        pcall(cd.SetSwipeTexture, cd, MEDIA .. "circle_mask")
        pcall(cd.SetUseCircularEdge, cd, true)
        kit.kit.cooldown = cd
        ApplyProfShapes(kit)
        HookAway(kit)
        ns.Camp.Init(kit)
    end,
    OnShapes = ApplyProfShapes,
    KitArt = function(kit)
        local b = kit.kit
        local px = U.ScreenPx(b, b:GetWidth())
        b.icon:SetTexture(MEDIA .. (kit.open and "tent_open_" or "tent_closed_") .. U.ArtSize(px, Core.ART_SIZES), nil, nil, "LINEAR")
        -- Timers (and the rest countdown on the tent).
        if PaintTimers(kit) and (kit.compactAngle or kit.edgeSide) then
            if InCombatLockdown() then kit.pending = true else kit:PlaceSlots() end
        end
        local cd, a = b.cooldown, auras.welcoming
        if cd then
            if a and a.exp and a.dur and a.exp > 0 and a.dur > 0 then
                if cd.lastExp ~= a.exp then
                    cd:SetCooldown(a.exp - a.dur, a.dur)
                    cd.lastExp = a.exp
                end
            else
                cd:Clear()
                cd.lastExp = nil
            end
        end
        -- The tent glows near a fire without Camp Benefits.
        kit:SetGlow(b, TentGlows(kit))
        ns.Camp.Paint(kit)
        CheckAttention(kit)
    end,
    KitTooltip = function(kit)
        if AtCamp() and not auras.benefits then
            GameTooltip:AddLine("There's a fire nearby, get the camping benefit.", GLOW[1], GLOW[2], GLOW[3], true)
        elseif AtCamp() then
            GameTooltip:AddLine("You're at a camp.", GLOW[1], GLOW[2], GLOW[3])
        end
        if Snoozed(kit) then
            GameTooltip:AddLine("Reminder glows snoozed: " .. U.FormatLeft(SnoozeLeft(kit)) .. " left", 0.6, 0.6, 0.6)
        end
    end,
    Menu = function(kit, root)
        if ns.Camp.HasCamp() then
            root:CreateButton("This campfire…", function() ns.Camp.OpenPanel(kit) end)
        end
        root:CreateButton("Find a camp with…", function() ns.CampSearch.Open(kit) end)
        -- (no "Hide in combat" here: the kit always hides in combat)
        local snoozed = Snoozed(kit)
        local sub = root:CreateButton(snoozed and ("Reminder glows snoozed (" .. U.FormatLeft(SnoozeLeft(kit)) .. ")")
            or "Snooze reminder glows")
        for _, o in ipairs(SNOOZES) do
            sub:CreateButton(o[2], function() Snooze(kit, o[1]) end)
        end
        if snoozed then
            sub:CreateDivider()
            sub:CreateButton("Turn them back on", function() Snooze(kit, nil) end)
        end
    end,
    -- The tent and pinned slots fade (if that's on) only away from a camp.
    Busy = function() return AtCamp() end,
    -- The timers and the camp's row aren't slots: they fade with the kit here.
    OnFade = function(kit, faded, alpha)
        local a = alpha or (faded and 0.4 or 1)
        for _, f in ipairs(dials) do f:SetAlpha(a) end
        ns.Camp.SetFaded(a)
    end,
    BeforeRefresh = function(kit)
        -- One aura scan per refresh, even when the trial layout runs the updates too.
        local version = kit.refreshVersion
        if version == nil or version ~= lastScanVersion then
            lastScanVersion = version
            ScanAuras()
        end
        Buffs.Learn(kit)
        ApplyAway(kit)
        ResolveProfessions()
        -- Which timers show decides where everything sits on an edge, so
        -- they're sorted out before the slots are placed. So does what's at
        -- the camp.
        PaintTimers(kit)
        ns.Camp.BeforeRefresh(kit)
    end,
    Tick = function(kit)
        for _, f in ipairs(dials) do
            if f:IsShown() then DialText(f) end
        end
        for _, slot in ipairs(ns.SLOTS) do
            local w = slot.pick and kit.slots[slot.key]
            -- (also while only its copy in the reminder panel shows)
            if w and (w:IsShown() or (w.twin and w.twin:IsShown())) then PaintPickSlot(kit, w) end
        end
        kit:SetGlow(kit.kit, TentGlows(kit))
        ns.Camp.Tick(kit)
        CheckAttention(kit)
    end,
    events = {
        PLAYER_LEAVING_WORLD = function() settling = true end, -- (a loading screen: Settle)
        PLAYER_ENTERING_WORLD = function(kit) Settle(function() Refresh(kit) end) end,
        UI_ERROR_MESSAGE = function(kit, ...) ns.Camp.OnError(kit, ...) end,
        UNIT_SPELLCAST_SUCCEEDED = function(kit, unit, castGUID, spellID)
            Buffs.OnCast(kit, unit, spellID)
            ns.Camp.OnCast(kit, unit, castGUID, spellID)
        end,
        BAG_UPDATE_DELAYED = Buffs.OnBags, -- (Kit Core refreshes the kit after)
        SKILL_LINES_CHANGED = Refresh,
        PLAYER_EQUIPMENT_CHANGED = function(kit) RequestRefresh(kit) end, -- weapon swapped
        UNIT_INVENTORY_CHANGED = function(kit, unit) if unit == "player" then kit:PaintAll() end end, -- weapon buff on/off
    },
    unitEvents = {
        UNIT_AURA = { units = { "player" }, fn = AuraChanged },
    },

    -- A Buttons page of the kit's own, right after General (Kit Core v24), in
    -- Warlock Kit's way: a row per button, with Pinned, Remind and Glow boxes.
    -- Which reminders go in the reminder panel is on its own page.
    FirstSettings = function(kit, S)
        if not S.window then return end -- (the game's options page: the kit's window has these)
        local db, cdb = kit.db, kit.cdb
        local function both() kit:PaintAll() kit:Refresh(false) end
        local function ItemIcon(id) return function() return U.ItemIcon(id) end end
        local function SpellIcon(id) return function() return U.SpellIcon(id) end end
        local function Pin(key, tip)
            return { tbl = cdb.pinned, key = key, default = false, fn = both, tip = tip }
        end
        local function Box(key, tip, off)
            return { tbl = db, key = key, default = true, fn = both, tip = tip, off = off }
        end
        local function Ago(v) return v >= 60 and (math.floor(v / 60) .. " min") or (v .. " sec") end
        -- One reminder's own time, in its row (opened).
        local function EarlyTime(key)
            local list = { { "all", "As above" }, { 0, "Off" } }
            for _, v in ipairs(Early.OWN) do list[#list + 1] = { v, Ago(v) } end
            return {
                kind = "dropdown", name = "Before it runs out", list = list,
                tip = "How long before it runs out this one reminds you, with the time left on it. As above: the time at the top of this page. Off: only once it's gone.",
                get = function()
                    local at = tonumber(db.earlyAt) or 0
                    list[1][2] = "As above (" .. (at > 0 and Ago(at) or "Off") .. ")"
                    local v = type(db.early) == "table" and db.early[key]
                    return v or "all"
                end,
                set = function(v)
                    db.early = type(db.early) == "table" and db.early or {}
                    db.early[key] = v ~= "all" and v or nil
                end,
                fn = both,
            }
        end
        S.Header("Buttons")
        local earlyList = { { 0, "Off" } }
        for _, v in ipairs(Early.CHOICES) do earlyList[#earlyList + 1] = { v, Ago(v) } end
        S.Dropdown(db, "earlyAt", "Remind before buffs run out",
            "What's in your 'your pick' slots, Camp Benefits and Well Fed remind you this long before they run out, not only once they're gone, with the time left on them. Off: only once they're gone. To give one its own time, click its name below.",
            0, earlyList, both)
        S.Note("Click a button's name for more. Hover a box for what it does. Which reminders go in the reminder panel is on its own page.")

        local rows = { { group = "Your pick slots" } }
        for _, s in ipairs(ns.SLOTS) do
            if s.pick then
                rows[#rows + 1] = {
                    label = s.label,
                    -- (what it holds now; empty, the table's question mark)
                    icon = function()
                        local b = kit.slots and kit.slots[s.key]
                        return b and b.itemID and U.ItemIcon(b.itemID) or nil
                    end,
                    hint = "What it reminds you of depends on what it holds: a sharpening stone, weightstone, oil or poison while a weapon it fits has none on it; a Firestone or Spellstone while your main hand doesn't have it (with none left, a click makes one); food or drink that makes you Well Fed while you're not Well Fed; an elixir, flask or anything else with a long buff while you don't have that buff. Healing potions, bandages and the like don't remind you. Something the kit doesn't know yet starts reminding you once you've used it from the slot.",
                    more = { EarlyTime(s.key) },
                    cells = {
                        pin = Pin(s.key),
                        remind = Box("pop_" .. s.key, "With the kit closed, " .. s.label .. " pops out beside the tent while its reminder is due (or in the reminder panel, if you've put it there). Pinned, it's out anyway, and its copy goes in the reminder panel too."),
                        glow = Box("glow_" .. s.key, s.label .. " glows while its reminder is due: on the kit, popped out, and its copy in the reminder panel."),
                    },
                }
            end
        end
        rows[#rows + 1] = { group = "Under the tent" }
        rows[#rows + 1] = {
            label = "Camp Benefits", icon = SpellIcon(ns.AURA.benefits),
            hint = "The timer under the tent, greyed out while you don't have the buff. Show or hide it on General.",
            more = { EarlyTime("dial_benefits") },
            cells = {
                pin = Pin("dial_benefits", "Always beside the tent when the kit is closed, even while you have the buff (this character only). Shift-right-clicking the timer does the same."),
                remind = Box("benefitsPop", "With the kit closed, the Camp Benefits timer shows beside the tent while you don't have the buff.", function() return db.showBenefits == false end),
                glow = Box("benefitsGlow", "The Camp Benefits timer glows while you don't have the buff.", function() return db.showBenefits == false end),
            },
        }
        rows[#rows + 1] = {
            label = "Well Fed", icon = SpellIcon(ns.WELL_FED_SPELL),
            hint = "The timer under the tent, greyed out while you're not Well Fed. Food that makes you Well Fed in a 'your pick' slot reminds you too, on its own row. Show or hide the timer on General.",
            more = { EarlyTime("dial_wellFed") },
            cells = {
                pin = Pin("dial_wellFed", "Always beside the tent when the kit is closed, even while you're Well Fed (this character only). Shift-right-clicking the timer does the same."),
                remind = Box("wellFedPop", "With the kit closed, the Well Fed timer shows beside the tent while you're not Well Fed.", function() return db.showWellFed == false end),
                glow = Box("wellFedGlow", "The Well Fed timer glows while you're not Well Fed.", function() return db.showWellFed == false end),
            },
        }
        rows[#rows + 1] = {
            label = "Cozy Sleeping Bag", icon = ItemIcon(211527),
            hint = "Shows only while it's in your bags.",
            cells = { pin = Pin("bag") },
        }
        rows[#rows + 1] = { group = "The tent" }
        rows[#rows + 1] = {
            label = "Near a campfire", icon = function() return MEDIA .. "tent_closed_64" end,
            hint = "While you have Campfire Nearby but not Camp Benefits, there's a fire close by, and sitting at it gets you the buffs.",
            cells = {
                glow = Box("campGlow", "The tent glows while you're near a campfire without Camp Benefits."),
            },
        }

        S.Table({
            cols = {
                { key = "pin", label = "Pinned", tip = "Stays out when the kit is closed (this character only). Shift-right-clicking the button does the same." },
                { key = "remind", label = "Remind", tip = "With the kit closed, the button pops out beside the tent when it's needed (or in the reminder panel, if you've put it there). Click it to use what's in it." },
                { key = "glow", label = "Glow", tip = "The button glows when it's needed, on the kit and as a popped-out copy." },
            },
            rows = rows,
        })
        S.Button("Slot choices", "Reset", "Put every slot back to its starting choice, and every list back in its starting order.",
            function() kit:ResetSlotChoices() end)
    end,

    -- Added to the end of Kit Core's General section (before its Combat part).
    GeneralSettings = function(kit, S)
        local db = kit.db
        local refresh = function() kit:Refresh(false) end
        S.Subheader("Show / hide")
        S.Checkbox(db, "onlyNearCamp", "Only show near a campfire",
            "Hide the tent, its pinned slots and its timers unless you have Campfire Nearby. It comes back when you reach a fire, and opening it (key binding or the minimap button) brings it back until you close it. In Kit Dock it steps out of the pin or box while hidden, and the other kits close up.",
            false, refresh)
        S.Checkbox(db, "hideWithBenefits", "Hide while you have Camp Benefits",
            "Hide the tent, its pinned slots and its timers while you already have Camp Benefits, at a fire or not. Opening it (key binding or the minimap button) brings it back until you close it. With Only show near a campfire on too, the kit shows only at a fire and only while you need the buff.",
            false, refresh)
        S.Only(function() return db.hideWithBenefits end)
        S.Slider(db, "benefitsShowAt", "Show again when Camp Benefits is under",
            "With some time on the buff left, the kit comes back so you can top it up before it runs out. Off: it stays hidden until the buff is gone.",
            0, 0, 60, 5, function(v) return v == 0 and "Off" or (v .. " min") end, refresh)
        S.Checkbox(db, "showProfButtons", "Show profession buttons",
            "The small buttons under the camp-object row that open each profession's window.", true, refresh)
        S.Checkbox(db, "showBenefits", "Show the Camp Benefits timer",
            "The Camp Benefits icon and time under the tent.", true, refresh)
        S.Checkbox(db, "showWellFed", "Show the Well Fed timer",
            "The Well Fed icon and time under the tent.", true, refresh)
    end,

    Settings = function(kit, S)
        local db = kit.db
        local refresh = function() kit:Refresh(false) end
        local paint = function() kit:PaintAll() end
        S.Header("Your pick slots")
        S.Subheader("What they can hold")
        for _, e in ipairs(ns.PICK_EXTRAS) do
            S.Checkbox(db, e.key, e.label,
                "Let the 'your pick' slots over the tent take " .. e.label:lower() .. ", as well as food, drink and weapon buffs. Off: they're left out of the right-click list, and can't be dragged in. One already in a slot stays until you change it.",
                false, refresh)
        end
        S.Group("Camps")
        S.Header("At a camp")
        S.Subheader("What's at the camp")
        S.Checkbox(db, "campPips", "Show the camp's slots when the kit is closed",
            "At a camp, small pips under the tent show how many objects the camp takes and which you've seen. Off: the camp only shows with the kit open, or from the tent's right-click menu (This campfire...).",
            true, refresh)
        S.Checkbox(db, "campRow", "Show the camp when the kit is open",
            "At a camp, what's there shows in a row over the kit (in a column on a screen edge). Mouse over the camp's objects in the world to fill it in. Off: use the tent's right-click menu (This campfire...) instead.",
            true, refresh)
        S.Subheader("Camp objects")
        S.Checkbox(db, "campClash", "Flag camp objects your buffs would cancel",
            "Some camp objects give a bonus that doesn't stack with a class buff (the Fish Bowl and Blessing of Kings, for one). At a campfire with the camping cooldown up, such an object shows the buff you already have on its corner, and its tooltip says so. You can still place it.",
            true, paint)
        S.Header("Announcing")
        S.Subheader("The announce button")
        S.Checkbox(db, "campAnnounce", "Show the announce button",
            "The chat bubble by the camp's slots. Click it to post the camp, with a map pin link for players without WildFire; right-click it to come back here. This campfire... has an Announce button either way.",
            true, refresh)
        S.Subheader("Post in")
        for _, c in ipairs(ns.Camp.CHANNELS) do
            S.Checkbox(db, c.key, c.label, c.tip, c.key == "announceGeneral")
        end
        S.Subheader("Message")
        S.Checkbox(db, "announceCustom", "Use your own message",
            "Post your own words instead of the kit's message. Off: the kit's own (the campfire, a map pin, what's at it and what you're looking for).",
            false)
        local tokenTips = {}
        for _, t in ipairs(ns.Camp.TOKENS) do tokenTips["{" .. t[1] .. "}"] = t[2] end
        local inserts = {}
        for _, t in ipairs(ns.Camp.TOKENS) do inserts[#inserts + 1] = "{" .. t[1] .. "}" end
        if S.Text then
            S.Only(function() return db.announceCustom end)
            S.Text(db, "announceText", "Your message",
                "Up to " .. ns.Camp.CUSTOM_MAX .. " letters. The words in braces are filled in when it's sent; click one below to add it. If it comes out too long for chat, what's at the camp is shortened. Left empty, the kit's own message is sent.",
                "", { maxLetters = ns.Camp.CUSTOM_MAX, lines = 3, inserts = inserts, tips = tokenTips,
                    preview = function(text) return "|cffc8a64dPreview:|r " .. ns.Camp.Message(kit, text, true) end })
        else
            -- (an older Kit Core loaded first: no text box in its window)
            S.Only(function() return db.announceCustom end)
            S.Button("Your message", "Edit...",
                "Up to " .. ns.Camp.CUSTOM_MAX .. " letters, with the words in braces filled in when it's sent. Left empty, the kit's own message is sent.",
                function() ns.Camp.EditMessage(kit) end)
        end
        S.Header("Camps on the map")
        S.Subheader("Where camps come from")
        S.Checkbox(db, "campShare", "Share camps with other WildFire users",
            "While you're at a camp, other WildFire users on your layer see it on their map, with what's at it, and you see theirs. Sent over the same hidden channels as Camping Kit, so Camping Kit users share with you too; nothing shows in chat. Off: you don't send or see other players' camps.",
            true, function() ns.CampNet.Apply() end)
        S.Only(function() return db.campShare ~= false end)
        S.Checkbox(db, "campLookupHelp", "Help WildFire users on other layers find camps",
            "Find a camp (the tent's right-click menu) looks for camps on every layer of your zone. When a WildFire user looks, your kit tells theirs about the camps on your map, by a whisper neither of you sees. Two WildFire users on each layer also wait in one more hidden channel, as a backup and for older versions of the kit. Off: your kit doesn't answer. You can still look yourself.",
            true, function() ns.CampNet.Apply() end)
        S.Only(function() return db.campShare ~= false end)
        S.Dropdown(db, "campJoin", "When a player asks to join a camp",
            "A player on another layer found a camp on yours and would like a group invite to get there. Ask me: a window with an Invite button comes up (not in combat). Invite them: your kit invites them right away and says so in chat. Turn them down: your kit says no for you.",
            "ask", { { "ask", "Ask me" }, { "auto", "Invite them automatically" }, { "never", "Turn them down" } })
        S.Checkbox(db, "campOthers", "Show camps from other addons and chat",
            "Adds camps from other camping addons, and map pins players post about a camp in chat. The kit doesn't join another addon's channel or send anything there: kit users who also have that addon installed pass on its camps in their zone and on their layer to the rest of the kit users there (you do too, if you have it). Chat posts stay on your map. Faded means it can't tell if that camp is on your layer, or it was only posted in chat or roughly placed.",
            true, function() ns.CampOthers.Apply() end)
        S.Subheader("Where they show")
        S.Checkbox(db, "campWorldMap", "Camps on the world map",
            "A tent pin for each camp on your layer: on a zone's map, the camps in it; on a continent or the world, just the ones in your zone. Mouse over a pin for the campfire, what's at it and how long it burns. Also in the world map's filter menu (the magnifying glass).",
            true, function() ns.CampMap.Refresh() end)
        S.Checkbox(db, "campMinimap", "Camps on the minimap",
            "The same tent pins on the minimap, for camps close by. Also in the minimap's tracking menu.", true, function() ns.CampMap.Refresh() end)
    end,
    Slash = function(kit, cmd)
        if cmd == "layer" then
            local layer, cont, guid = ns.CampNet.LayerInfo()
            if layer then
                kit:Print(("Layer %s (continent %s), from %s"):format(layer, tostring(cont), tostring(guid)), true)
            else
                kit:Print("Layer not known yet: target or mouse over an NPC (not a player).", true)
            end
            local n = 0
            for _, f in ipairs(ns.CampNet.fires) do
                n = n + 1
                kit:Print(("  camp: layer %s, tier %d, %d objects, fire at %.0f, %.0f (%s)%s"):format(tostring(f.layer),
                    f.tier or 0, #f.spells, f.wx or 0, f.wy or 0, f.exact and "built here" or f.cooked and "found by cooking range" or f.pinned and "pinned by an announce" or ("estimate, " .. (f.n or 0) .. " samples"),
                    f.mine and " (you're here)" or (f.yours and " (yours)" or (f.from and (", from " .. f.from) or ""))), true)
            end
            for _, f in pairs(ns.CampOthers.camps) do
                n = n + 1
                kit:Print(("  %s: layer %s, tier %d, %d objects, at %.0f, %.0f, from %s%s"):format(f.chat and "chat" or f.source,
                    tostring(f.layer), f.tier or 0, #f.spells, f.wx, f.wy, tostring(f.from), f.noFire ~= nil and " (no fire found)" or ""), true)
            end
            if n == 0 then kit:Print("  No camps known.", true) end
            return true
        end
        if cmd == "search" then
            ns.CampSearch.Toggle(kit)
            return true
        end
        if cmd == "net" then
            for _, line in ipairs(ns.CampNet.ChannelStatus()) do kit:Print(line, true) end
            return true
        end
        if cmd == "object" then
            local o = ns.Camp.lastObject
            if not o then
                kit:Print("Mouse over an object in the world first.", true)
            else
                kit:Print(o.name, true)
                if o.guid then kit:Print("  " .. o.guid, true) end
                for _, t in ipairs(o.lines) do kit:Print("  " .. t, true) end
            end
            return true
        end
        if cmd == "auras" then
            if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
                kit:Print("Aura API not available on this client.")
                return true
            end
            for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
                for i = 1, 40 do
                    local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, filter)
                    if not ok then kit:Print("Auras are hidden from addons right now.") return true end
                    if not a then break end
                    if U.Sealed(a.name) or U.Sealed(a.spellId) then
                        kit:Print(("  %s #%d: hidden"):format(filter:lower(), i))
                    else
                        kit:Print(("  %s  id=%s  (%s)"):format(tostring(a.name), tostring(a.spellId), filter:lower()))
                    end
                end
            end
            return true
        end
    end,
})

-- WildSpark module switch for the whole WildFire kit.
function ns.kit:IsEnabled()
    return self.db == nil or self.db.enabled ~= false
end

function ns.kit:SetEnabled(value)
    if not self.db then return end
    local on = value and true or false
    if (self.db.enabled ~= false) == on then return end
    self.db.enabled = on
    if not on then
        if self.open and self.SetOpen then pcall(self.SetOpen, self, false) end
        if self.optionsUI and self.optionsUI.frame then pcall(self.optionsUI.frame.Hide, self.optionsUI.frame) end
        if self.kit then pcall(self.kit.Hide, self.kit) end
        if self.ApplyMinimap then self:ApplyMinimap() end
        if ns.CampMap and ns.CampMap.Refresh then ns.CampMap.Refresh() end
    else
        if self.ApplyMinimap then self:ApplyMinimap() end
        if InCombatLockdown() then self.pending = true else self:Refresh(false) end
        if ns.CampMap and ns.CampMap.Refresh then ns.CampMap.Refresh() end
    end
end
