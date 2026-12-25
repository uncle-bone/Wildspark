-- WildTarget: core logic (Dungeon Tracker, kept inside WildSpark as a module).
-- Finds the dungeon or raid you are in, keeps the boss list, and notes which
-- bosses are dead. Boss targeting and marking live in UI.lua.

local ADDON_NAME, ns = ...
local DT = ns.WildTarget

local state = {
  active = nil,       -- dungeon table shown now
  candidates = nil,   -- all dungeons of this instance (wings share one instance)
  instID = nil,
  visitKey = nil,
  kills = {},         -- [dungeon key] = { [boss name] = true }
  manual = nil,       -- wing key picked by hand this visit
  pendingWing = nil,  -- wing to switch to when combat ends
  wingScore = {},     -- creature signs seen in this instance
  wingSeen = {},
  closed = false,     -- hidden by the player for this visit
  test = nil,         -- dungeon shown by /ws target test instead of the real one
}
DT.state = state

local PREFIX = "|cffe3b34eWildTarget:|r "
local function msg(text)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. text)
  else
    print(PREFIX .. text)
  end
end
DT.Msg = msg

-- saved settings -----------------------------------------------------------------
local function db()
  local root = ns.db
  if type(root) ~= "table" then root = WildsparkCharDB end
  if type(root) ~= "table" then
    root = {}
    WildsparkCharDB = root
  end
  local d = root.wildTarget
  if type(d) ~= "table" then
    d = {}
    root.wildTarget = d
  end
  if d.locked == nil then d.locked = false end
  if d.enabled == nil then d.enabled = true end
  return d
end
DT.DB = db

function DT.LearnedDisplay(npc)
  if not npc then return nil end
  local l = db().learnedDisplay
  return l and l[npc] or nil
end

function DT.RememberDisplay(npc, displayID)
  if not (npc and displayID) then return end
  local d = db()
  d.learnedDisplay = d.learnedDisplay or {}
  d.learnedDisplay[npc] = displayID
end

-- data indexes -------------------------------------------------------------------
local function lower(s) return type(s) == "string" and s:lower() or "" end
local function normalise(s)
  return lower(s):gsub("^the ", ""):gsub("[^%a%d]", "")
end

local function plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

-- Saved boss kills ---------------------------------------------------------------
-- Kills stay in saved variables for this character, so the box keeps them after
-- a reload or after leaving and entering the same dungeon visit again. Each kill
-- stores the time it happened. WoW Forever resets raids once a week at a fixed
-- UTC time for the realm's region, so kills older than the last reset are dropped.
local DAY = 86400
local WEEK = 7 * DAY

-- Weekly reset by region: day of the week (Monday = 0) and seconds into that
-- UTC day. Americas: Tuesday 15:00 UTC. Europe: Wednesday 04:00 UTC. Korea and
-- Taiwan: Thursday 08:00 KST and 07:00 CST, both Wednesday 23:00 UTC.
local RESET_US = { day = 1, sec = 15 * 3600 }
local RESET_EU = { day = 2, sec = 4 * 3600 }
local RESET_ASIA = { day = 2, sec = 23 * 3600 }

local function clientRegion()
  if type(GetCurrentRegion) == "function" then
    local ok, region = pcall(GetCurrentRegion)
    region = ok and plain(region) or nil
    if region == 1 then return "us" end
    if region == 2 then return "kr" end
    if region == 3 then return "eu" end
    if region == 4 then return "tw" end
  end
  local locale = GetLocale and GetLocale() or "enUS"
  if locale == "koKR" then return "kr" end
  if locale == "zhCN" or locale == "zhTW" then return "tw" end
  if locale == "enGB" or locale == "deDE" or locale == "frFR" or locale == "esES"
    or locale == "itIT" or locale == "ptPT" or locale == "ruRU" then return "eu" end
  return "us"
end

-- Start of the current raid week (epoch seconds in UTC) for this realm.
local function weeklyResetStart(now)
  local region = clientRegion()
  local reset = RESET_US
  if region == "eu" then reset = RESET_EU elseif region == "kr" or region == "tw" then reset = RESET_ASIA end
  local days = math.floor(now / DAY)
  local weekday = (days + 3) % 7 -- Monday = 0; 1 January 1970 was a Thursday
  local start = days * DAY - ((weekday - reset.day + 7) % 7) * DAY + reset.sec
  if start > now then start = start - WEEK end
  return start
end

local function playerKey()
  local name = UnitName and plain(UnitName("player")) or nil
  local realm = GetRealmName and plain(GetRealmName()) or nil
  if type(name) ~= "string" or name == "" then return "player" end
  if type(realm) == "string" and realm ~= "" then return name .. "-" .. realm end
  return name
end

local function savedProgress(create)
  local d = db()
  if type(d.progress) ~= "table" then
    if not create then return nil end
    d.progress = {}
  end
  local key = playerKey()
  local mine = d.progress[key]
  if type(mine) ~= "table" then
    if not create then return nil end
    mine = {}
    d.progress[key] = mine
  end
  return mine
end

local function loadProgress()
  local mine = savedProgress(false)
  local out = {}
  if type(mine) ~= "table" then return out end
  local now = time and time() or nil
  local weekStart = now and weeklyResetStart(now) or nil
  for dkey, kills in pairs(mine) do
    if type(dkey) == "string" and type(kills) == "table" then
      local copy = {}
      for name, dead in pairs(kills) do
        if type(name) == "string" and type(dead) == "number" and weekStart and dead >= weekStart then
          copy[name] = true
        else
          -- Old saves stored true with no time, and kills from an earlier raid
          -- week are gone after the reset.
          kills[name] = nil
        end
      end
      if next(copy) then out[dkey] = copy else mine[dkey] = nil end
    end
  end
  return out
end

local function persistKill(dungeonKey, bossName, dead)
  if state.test or type(dungeonKey) ~= "string" or type(bossName) ~= "string" then return end
  local mine = savedProgress(true)
  local kills = mine[dungeonKey]
  if dead then
    if type(kills) ~= "table" then kills = {}; mine[dungeonKey] = kills end
    kills[bossName] = (time and time()) or true
  elseif type(kills) == "table" then
    kills[bossName] = nil
    if next(kills) == nil then mine[dungeonKey] = nil end
  end
end

local function clearSavedDungeon(dungeonKey)
  if state.test or type(dungeonKey) ~= "string" then return end
  local mine = savedProgress(false)
  if type(mine) == "table" then mine[dungeonKey] = nil end
end

DT.byKey = {}       -- dungeon key -> dungeon
DT.bossByNpc = {}   -- npc ID -> array of { d = dungeon, b = boss }
DT.bossByName = {}  -- lower boss name or alias -> array of { d = dungeon, b = boss }

local function addIndex(index, k, entry)
  local list = index[k]
  if not list then list = {}; index[k] = list end
  for _, e in ipairs(list) do
    if e.b == entry.b and e.d == entry.d then return end
  end
  list[#list + 1] = entry
end

for _, d in ipairs(DT.DUNGEONS) do
  DT.byKey[d.key] = d
  d._byName = {}
  for _, b in ipairs(d.bosses) do
    b.dungeon = d
    d._byName[lower(b.name)] = b
    addIndex(DT.bossByName, lower(b.name), { d = d, b = b })
    for _, alias in ipairs(b.aliases or {}) do
      d._byName[lower(alias)] = d._byName[lower(alias)] or b
      addIndex(DT.bossByName, lower(alias), { d = d, b = b })
    end
    if b.npc then addIndex(DT.bossByNpc, b.npc, { d = d, b = b }) end
  end
end

local inited = false
function DT.Init()
  if inited then return end
  inited = true
  -- NPC IDs learned in game for bosses that came without one
  local learned = db().learnedNpc
  if type(learned) == "table" then
    for name, npc in pairs(learned) do
      local list = DT.bossByName[lower(name)]
      if list then
        for _, e in ipairs(list) do
          if not e.b.npc then
            e.b.npc = npc
            addIndex(DT.bossByNpc, npc, e)
          end
        end
      end
    end
  end
end

function DT.LearnNpc(boss, npc)
  if not (boss and npc) or boss.npc then return end
  boss.npc = npc
  local d = db()
  d.learnedNpc = d.learnedNpc or {}
  d.learnedNpc[boss.name] = npc
  for _, e in ipairs(DT.bossByName[lower(boss.name)] or {}) do
    if e.b == boss then addIndex(DT.bossByNpc, npc, e) end
  end
end

-- public helpers for the UI ------------------------------------------------------
function DT.GetBosses(dungeon)
  if not dungeon then return {} end
  local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
  local list = {}
  for _, b in ipairs(dungeon.bosses) do
    if not b.faction or not faction or faction == b.faction then
      list[#list + 1] = b
    end
  end
  return list
end

function DT.IsDead(dungeon, boss)
  local k = dungeon and state.kills[dungeon.key]
  return (k and boss and k[boss.name]) and true or false
end

-- A rare (or optional boss) gets a skull on left-click and has no mark bar.
function DT.CanMark(boss)
  return not (boss and (boss.rare or boss.optional))
end

-- Macro text of the secure target button. Rares get a skull while they live.
function DT.TargetMacro(boss, dead)
  local lines = { "/cleartarget" }
  local names = { boss.name }
  if boss.name:find(" / ", 1, true) and boss.aliases then
    local alt = {}
    for _, a in ipairs(boss.aliases) do
      if not a:find(" / ", 1, true) then alt[#alt + 1] = a end
    end
    if #alt > 0 then names = alt end
  end
  for _, n in ipairs(names) do lines[#lines + 1] = "/targetexact " .. n end
  if (boss.rare or boss.optional) and not dead then
    lines[#lines + 1] = "/targetmarker 8"
  end
  return table.concat(lines, "\n")
end

-- who is in the instance ---------------------------------------------------------
local function combat()
  return InCombatLockdown and InCombatLockdown() and true or false
end

local function getInstance()
  local inInst, kind, name, instanceID
  if IsInInstance then
    local ok, a, b = pcall(IsInInstance)
    if ok then inInst, kind = a, b end
  end
  if GetInstanceInfo then
    local ok, n, _, _, _, _, _, _, id = pcall(GetInstanceInfo)
    if ok then name, instanceID = n, id end
  end
  return inInst, kind, name, instanceID
end

local function currentMapID()
  if C_Map and C_Map.GetBestMapForUnit then
    local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    if ok then return mapID end
  end
end

local function zoneWing()
  local zone = (GetMinimapZoneText and GetMinimapZoneText()) or ""
  local k = DT.ZONE_WINGS[zone]
  if k then return k end
  zone = (GetSubZoneText and GetSubZoneText()) or ""
  return DT.ZONE_WINGS[zone]
end

local function findCandidates()
  local inInst, kind, name, instanceID = getInstance()
  if not inInst or (kind ~= "party" and kind ~= "raid") then return nil end
  local cands = {}
  if instanceID then
    for _, d in ipairs(DT.DUNGEONS) do
      if d.instance == instanceID then cands[#cands + 1] = d end
    end
  end
  if #cands == 0 then
    local w = normalise(name)
    if w ~= "" then
      for _, d in ipairs(DT.DUNGEONS) do
        if normalise(d.name) == w or normalise(d.short or d.name) == w then
          cands[#cands + 1] = d
        end
      end
      if #cands == 0 then
        for _, d in ipairs(DT.DUNGEONS) do
          local dn = normalise(d.name)
          if #dn >= 4 and (dn:find(w, 1, true) or w:find(dn, 1, true)) then
            cands[#cands + 1] = d
          end
        end
      end
    end
  end
  if #cands == 0 then return nil end
  return cands, instanceID
end

local function isCandidate(dungeon)
  if not (dungeon and state.candidates) then return false end
  for _, c in ipairs(state.candidates) do
    if c == dungeon then return true end
  end
  return false
end

-- Pick the dungeon to show. Manual choice wins, then the client's map, then
-- the room name, then the creatures seen, then the dungeon shown before.
local function pickCandidate(cands)
  if #cands == 1 then return cands[1] end
  if state.manual then
    for _, d in ipairs(cands) do
      if d.key == state.manual then return d end
    end
  end
  local mapID = currentMapID()
  if mapID then
    for _, d in ipairs(cands) do
      for _, m in ipairs(d.uiMaps or {}) do
        if m == mapID then return d end
      end
    end
  end
  local wk = zoneWing()
  if wk then
    for _, d in ipairs(cands) do
      if d.key == wk then return d end
    end
  end
  local best, bestScore, tie
  for _, d in ipairs(cands) do
    local score = state.wingScore[d.key] or 0
    if score >= 2 then
      if not bestScore or score > bestScore then
        best, bestScore, tie = d, score, false
      elseif score == bestScore then
        tie = true
      end
    end
  end
  if best and not tie then return best end
  if state.active then
    for _, d in ipairs(cands) do
      if d.key == state.active.key then return d end
    end
  end
  return cands[1]
end

local function pickFromList(list)
  if not list or #list == 0 then return nil end
  if #list == 1 then return list[1].d, list[1].b end
  if state.active then
    for _, e in ipairs(list) do
      if e.d == state.active then return e.d, e.b end
    end
  end
  if state.candidates then
    for _, e in ipairs(list) do
      if isCandidate(e.d) then return e.d, e.b end
    end
  end
  return list[1].d, list[1].b
end

local function bossByNpcAny(npc)
  return pickFromList(npc and DT.bossByNpc[npc])
end

local function bossByNameAny(name)
  return pickFromList(name and name ~= "" and DT.bossByName[lower(name)])
end

-- a boss died or was seen dead ---------------------------------------------------
local function bossKilled(dungeon, boss)
  if not (dungeon and boss) then return end
  local kills = state.kills[dungeon.key]
  if not kills then kills = {}; state.kills[dungeon.key] = kills end
  local fresh = not kills[boss.name]
  kills[boss.name] = true
  if fresh then persistKill(dungeon.key, boss.name, true) end

  if state.active ~= dungeon then
    if not isCandidate(dungeon) then return end
    if combat() then
      -- do not reshuffle the tiles during a fight: the secure buttons cannot move then
      state.pendingWing = dungeon.key
      return
    end
    state.active = dungeon
    state.manual = dungeon.key
    if DT.UI then DT.UI.Refresh() end
    return
  end
  if fresh and DT.UI then DT.UI.Refresh() end
end

local function clearDead(dungeon, boss)
  if not (dungeon and boss) then return end
  local kills = state.kills[dungeon.key]
  if kills and kills[boss.name] then
    if state.test then
      kills[boss.name] = nil
    else
      -- A boss marked dead is alive again, so the dungeon has reset or this is
      -- a new run. Drop all saved kills for this dungeon.
      state.kills[dungeon.key] = nil
      clearSavedDungeon(dungeon.key)
    end
    if dungeon == state.active and DT.UI then DT.UI.Refresh() end
  end
end

-- Wings of one instance (Scarlet Monastery, Blackrock Spire, Dire Maul,
-- Stratholme) are told apart by the creatures seen: each wing has its own NPCs.
local function wingSign(npc, weight)
  local cands = state.candidates
  if not (cands and #cands > 1 and state.instID and npc) then return end
  local w = DT.WINGS[state.instID]
  local k = w and w[npc]
  if not k then return end
  local seen = state.wingSeen[npc] or 0
  if seen >= weight then return end
  state.wingScore[k] = (state.wingScore[k] or 0) + (weight - seen)
  state.wingSeen[npc] = weight

  if state.manual or not state.active or k == state.active.key then return end
  local score = state.wingScore[k] or 0
  local mine = state.wingScore[state.active.key] or 0
  if score < 2 or score <= mine then return end
  if next(state.kills[state.active.key] or {}) then return end
  for _, d in ipairs(cands) do
    if d.key == k then
      if combat() then
        state.pendingWing = k
      else
        state.active = d
        if DT.UI then DT.UI.Refresh() end
      end
      return
    end
  end
end

local function applyPendingWing()
  local key = state.pendingWing
  state.pendingWing = nil
  if not (key and state.candidates) then return false end
  for _, d in ipairs(state.candidates) do
    if d.key == key then
      if state.active ~= d then
        state.active = d
        state.manual = d.key
        if DT.UI then DT.UI.Refresh() end
      end
      return true
    end
  end
  return false
end

-- choose another wing by hand (the arrows in the title bar)
function DT.CycleWing(step)
  local cands = state.candidates
  if not (cands and #cands > 1 and state.active) then return end
  local idx
  for i, d in ipairs(cands) do
    if d == state.active then idx = i; break end
  end
  if not idx then return end
  idx = ((idx - 1 + step) % #cands) + 1
  local d = cands[idx]
  state.manual = d.key
  state.active = d
  state.pendingWing = nil
  if DT.UI then DT.UI.Refresh() end
end

-- unit and event helpers ---------------------------------------------------------

-- Creature-0-server-map-zoneUID-npcID-spawnUID
local function npcFromGuid(guid)
  guid = plain(guid)
  if type(guid) ~= "string" then return nil end
  local kind, _, _, _, npc = guid:match("^(%a+)%-%d+%-(%d+)%-(%d+)%-(%d+)%-(%d+)%-")
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(npc)
end

local function formatToPattern(fmt)
  if type(fmt) ~= "string" then return nil end
  local p = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
  p = p:gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)")
  return "^" .. p .. "$"
end

local deathPat, xpPat

-- A unit you target, mouse over or see on a nameplate: learn the wing from its
-- NPC ID, note a dead boss, and forget a kill when the boss stands alive again.
local function seeUnit(unit)
  if not (UnitExists and UnitExists(unit)) then return end
  local okG, guid = pcall(UnitGUID, unit)
  if not okG or plain(guid) == nil then return end
  local npc = npcFromGuid(guid)
  if not npc then return end
  wingSign(npc, 1)

  local dungeon, boss = bossByNpcAny(npc)
  if not boss then
    local okN, name = pcall(UnitName, unit)
    name = okN and plain(name) or nil
    if type(name) == "string" then
      local d2, b2 = bossByNameAny(name)
      if b2 and not b2.npc then
        DT.LearnNpc(b2, npc)
        dungeon, boss = d2, b2
      end
    end
  end
  if not (boss and (dungeon == state.active or isCandidate(dungeon))) then return end

  local okD, dead = pcall(UnitIsDead, unit)
  if not okD then return end
  if plain(dead) == true then
    bossKilled(dungeon, boss)
  elseif plain(dead) == false then
    clearDead(dungeon, boss)
  end
end

local function encounterBoss(encounterID, name)
  local e = encounterID and DT.ENCOUNTERS[encounterID]
  if e then
    local d = DT.byKey[e[1]]
    local b = d and d._byName[lower(e[2])]
    if d and b then return d, b, e end
  end
  if type(name) == "string" and name ~= "" then
    local d, b = bossByNameAny(name)
    if d and b then return d, b end
  end
end

-- entering, staying in, leaving a dungeon ----------------------------------------
local INNER_EVENTS = {
  "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
  "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED",
  "PARTY_KILL", "UNIT_DIED",
  "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL",
  "CHAT_MSG_COMBAT_HOSTILE_DEATH", "CHAT_MSG_COMBAT_XP_GAIN",
}
local events = CreateFrame("Frame")
local innerOn = false

local function registerInner(on)
  if innerOn == on then return end
  innerOn = on
  for _, e in ipairs(INNER_EVENTS) do
    if on then
      pcall(events.RegisterEvent, events, e)
    else
      pcall(events.UnregisterEvent, events, e)
    end
  end
end

local check

local function leaveVisit()
  registerInner(false)
  state.visitKey, state.instID, state.active, state.candidates = nil, nil, nil, nil
  state.manual, state.pendingWing = nil, nil
  state.kills, state.wingScore, state.wingSeen = {}, {}, {}
  state.closed = false
  if DT.UI then DT.UI.Hide() end
end

check = function()
  DT.Init()
  if state.test then return end -- test mode keeps its own dungeon
  local cands, instanceID = findCandidates()
  if not cands then
    if state.visitKey then leaveVisit() end
    return
  end
  local _, _, name = getInstance()
  local visitKey = instanceID and ("inst:" .. instanceID) or ("name:" .. normalise(name))
  local thisWeek = time and weeklyResetStart(time()) or nil
  if state.visitKey ~= visitKey then
    state.visitKey = visitKey
    state.instID = instanceID
    state.kills, state.wingScore, state.wingSeen = loadProgress(), {}, {}
    state.weekStart = thisWeek
    state.manual, state.pendingWing, state.closed = nil, nil, false
    state.active = nil
    registerInner(true)
  elseif thisWeek and state.weekStart and thisWeek ~= state.weekStart then
    -- The weekly reset passed while the player stayed logged in inside the dungeon.
    state.weekStart = thisWeek
    state.kills = loadProgress()
    if state.active and not state.closed and DT.UI then DT.UI.Refresh() end
  end
  state.candidates = cands
  local d = pickCandidate(cands)
  if d and not (state.active and d ~= state.active and combat()) then
    -- during a fight the tiles and their secure buttons stay as they are
    state.active = d
  end
  if state.active and not state.closed and DT.UI then DT.UI.Show() end
end
DT.Check = check -- used by the test script

function DT.IsEnabled()
  return db().enabled ~= false
end

function DT.SetEnabled(value)
  local d = db()
  local on = value and true or false
  if (d.enabled ~= false) == on then return end
  d.enabled = on
  if not on then
    state.test = nil
    state.closed = false
    registerInner(false)
    if DT.UI and DT.UI.Hide then pcall(DT.UI.Hide) end
  elseif not combat() then
    check()
  end
end

local function onInnerEvent(event, a1, a2, a3, a4, a5)
  if event == "PLAYER_TARGET_CHANGED" then seeUnit("target"); return end
  if event == "UPDATE_MOUSEOVER_UNIT" then seeUnit("mouseover"); return end
  if event == "NAME_PLATE_UNIT_ADDED" then if plain(a1) then seeUnit(a1) end; return end
  if event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then check(); return end
  if not (state.active and state.visitKey) then return end

  if event == "PARTY_KILL" or event == "UNIT_DIED" then
    local npc = npcFromGuid(event == "PARTY_KILL" and a2 or a1)
    if npc then
      wingSign(npc, 2)
      local d, b = bossByNpcAny(npc)
      if b then bossKilled(d, b) end
    end
  elseif event == "ENCOUNTER_START" then
    local d, b = encounterBoss(tonumber(plain(a1) or ""), plain(a2))
    if d and b and d == state.active then clearDead(d, b) end
  elseif event == "ENCOUNTER_END" or event == "BOSS_KILL" then
    if event == "ENCOUNTER_END" and plain(a5) ~= 1 then return end
    local d, b, e = encounterBoss(tonumber(plain(a1) or ""), plain(a2))
    if d and b and (d == state.active or isCandidate(d)) then
      bossKilled(d, b)
      if e and e[3] then
        for _, other in ipairs(e[3]) do
          local ob = d._byName[lower(other)]
          if ob then bossKilled(d, ob) end
        end
      end
    end
  elseif event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
    local text = plain(a1)
    if type(text) ~= "string" then return end
    deathPat = deathPat or formatToPattern(UNITDIESOTHER or "%s dies.")
    local who = deathPat and text:match(deathPat)
    if who then
      local d, b = bossByNameAny(who)
      if b then bossKilled(d, b) end
    end
  elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then
    local text = plain(a1)
    if type(text) ~= "string" then return end
    if not xpPat then
      local p = formatToPattern(COMBATLOG_XPGAIN_FIRSTPERSON or "%s dies, you gain %d experience.")
      xpPat = p and (p:gsub("%$$", "")) or false
    end
    local who = xpPat and text:match(xpPat)
    if who then
      local d, b = bossByNameAny(who)
      if b then bossKilled(d, b) end
    end
  end
end

-- One event frame for WildTarget: the outer events stay registered, and the
-- visit events register only while the player is inside a dungeon or raid.
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  if event == "ADDON_LOADED" then
    if a1 == ADDON_NAME then DT.Init() end
    return
  end
  if event == "PLAYER_REGEN_ENABLED" then
    if not DT.IsEnabled() then
      if DT.UI and DT.UI.Sync then DT.UI.Sync() end
      return
    end
    applyPendingWing()
    if state.visitKey then check() end
    if DT.UI then DT.UI.Sync() end
    return
  end
  if not DT.IsEnabled() then return end
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    check()
    return
  end
  onInnerEvent(event, a1, a2, a3, a4, a5)
end)

-- test mode ----------------------------------------------------------------------
-- /ws target test shows the box outside a dungeon so you can look at it. Nothing is saved
-- and the boss buttons only work on real bosses.
local function findDungeon(query)
  local q = normalise(query or "")
  if q == "" then return nil end
  for _, d in ipairs(DT.DUNGEONS) do
    if normalise(d.name) == q or normalise(d.short or d.name) == q then return d end
  end
  for _, d in ipairs(DT.DUNGEONS) do
    local n = normalise(d.name)
    if n:find(q, 1, true) or q:find(n, 1, true) then return d end
  end
end

function DT.IsTest()
  return state.test and true or false
end

function DT.StartTest(query)
  DT.Init()
  local d = findDungeon(query)
  if not d then
    if type(query) == "string" and query ~= "" then
      msg("No dungeon found for \"" .. query .. "\".")
      return
    end
    d = DT.byKey.deadmines or DT.DUNGEONS[1]
  end
  state.test = d
  state.active = d
  state.candidates = { d }
  state.visitKey = "test"
  state.instID = nil
  state.kills, state.wingScore, state.wingSeen = {}, {}, {}
  state.manual, state.pendingWing, state.closed = nil, nil, false
  registerInner(false) -- real events must not change the test view
  if DT.UI then DT.UI.Show() end
  msg("Test mode: " .. d.name .. ". Use /ws target test off to stop.")
end

function DT.TestToggleDead()
  local d = state.test
  if not d then
    msg("Test mode is off. Use /ws target test first.")
    return
  end
  local kills, all = {}, true
  for _, b in ipairs(d.bosses) do
    if not (state.kills[d.key] and state.kills[d.key][b.name]) then all = false end
  end
  if not all then
    for _, b in ipairs(d.bosses) do kills[b.name] = true end
  end
  state.kills[d.key] = kills
  if DT.UI then DT.UI.Refresh() end
end

function DT.StopTest()
  if not state.test then
    msg("Test mode is off.")
    return
  end
  state.test = nil
  state.active, state.candidates, state.visitKey = nil, nil, nil
  state.kills = {}
  if DT.UI then DT.UI.Hide() end
  msg("Test mode off.")
  check()
end

-- reset buttons on the box -------------------------------------------------------
-- Clear every boss death mark of the dungeon or raid you are in, and of its wings.
function DT.ResetDungeon()
  local d = state.active
  if not d then
    msg("The box shows only in dungeons and raids.")
    return
  end
  local targets = { d }
  for _, c in ipairs(state.candidates or {}) do
    if c ~= d then targets[#targets + 1] = c end
  end
  for _, x in ipairs(targets) do
    state.kills[x.key] = nil
    clearSavedDungeon(x.key)
  end
  if DT.UI then DT.UI.Refresh() end
  msg("Boss marks reset for " .. (d.name or "this dungeon") .. ".")
end

-- Shift-click a boss tile: clear that boss's death mark.
function DT.ClearBoss(dungeon, boss)
  if not (dungeon and boss) then return end
  local kills = state.kills[dungeon.key]
  if kills then kills[boss.name] = nil end
  if not state.test then
    local mine = savedProgress(false)
    if type(mine) == "table" and type(mine[dungeon.key]) == "table" then
      mine[dungeon.key][boss.name] = nil
      if next(mine[dungeon.key]) == nil then mine[dungeon.key] = nil end
    end
  end
  if DT.UI then DT.UI.Refresh() end
  msg(boss.name .. ": death mark cleared.")
end

-- slash commands -----------------------------------------------------------------
-- WildSpark calls this from its own /ws command: /ws target ...
function DT.Command(input)
  DT.Init()
  if not DT.IsEnabled() then
    msg("WildTarget is disabled. Turn it on in WildSpark settings.")
    return
  end
  local cmd = lower(input or ""):match("^%s*(.-)%s*$")
  if cmd == "lock" then
    db().locked = true
    msg("Locked. Use /ws target unlock to move the box again.")
  elseif cmd == "unlock" then
    db().locked = false
    msg("Unlocked. Drag the box by its title bar.")
  elseif cmd == "reset" then
    db().pos = nil
    if DT.UI then DT.UI.ResetPosition() end
    msg("Position reset.")
  elseif cmd == "clear" then
    state.kills = {}
    if not state.test then
      local mine = savedProgress(false)
      if type(mine) == "table" then
        if state.active then mine[state.active.key] = nil else
          for k in pairs(mine) do mine[k] = nil end
        end
      end
    end
    if DT.UI then DT.UI.Refresh() end
    msg(state.active and ("Boss marks cleared for " .. state.active.name .. ".") or "Boss marks cleared.")
  elseif cmd == "help" then
    msg("/ws target - show or hide the box in this visit")
    msg("/ws target test - show a sample dungeon outside a dungeon")
    msg("/ws target test <name> - show that dungeon, for example /ws target test wailing")
    msg("/ws target test dead - switch every boss of the test between dead and alive")
    msg("/ws target test off - stop the test")
    msg("/ws target lock or /ws target unlock - stop or allow moving the box")
    msg("/ws target reset - put the box back at its default place")
    msg("/ws target clear - remove the boss marks here, or all saved marks outside a dungeon")
  elseif cmd == "test" or cmd:find("^test ") then
    local arg2 = cmd:match("^test%s+(.-)%s*$")
    if arg2 == "off" then
      DT.StopTest()
    elseif arg2 == "dead" then
      DT.TestToggleDead()
    else
      DT.StartTest(arg2)
    end
  else
    if not (state.active and state.visitKey) then
      msg("The box shows only in dungeons and raids.")
      return
    end
    local shown = (not state.closed) and DT.UI and DT.UI.IsShown()
    if shown then
      state.closed = true
      if DT.UI then DT.UI.Hide() end
    else
      state.closed = false
      if DT.UI then DT.UI.Show() end
    end
  end
end
