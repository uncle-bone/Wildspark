-- aotc.gg addon: the live Honorable Kills of a hovered player, read with
-- the game's inspect API (NotifyInspect, INSPECT_READY, RequestInspectHonorData,
-- INSPECT_HONOR_UPDATE), so the tooltip shows fresher values than the daily
-- data package. Aotc.lua asks for a unit (Inspect.request), reads the result
-- from the cache (Inspect.cached) and ranks it with the package's own table
-- (Lookup.hkCell). WildInfo's Gear Score now comes from the GearScore
-- submodule, so this file no longer reads item links.
--
-- The player's own character is never inspected: its lifetime kills are read
-- from GetPVPLifetimeStats, synchronously at every hover (Inspect.own), in
-- combat and with the inspect window open alike. It touches nothing of the
-- request in flight, the cooldown or the cache of the inspects of others.
--
-- It never throws into the tooltip: every handler runs under pcall, and a
-- failure ends the request with nothing cached, so the package's values
-- stay. Sets no global.

local _, addonNS = ...
local ns = addonNS.WildInfoRankings or {}
addonNS.WildInfoRankings = ns

local Inspect = {}

-- Live values are kept this long per GUID.
Inspect.CACHE_SECONDS = 600
-- At most one inspect request in this time, overall: the server limits them.
Inspect.COOLDOWN = 1.5
-- Without INSPECT_READY after this long, the request is dropped.
Inspect.TIMEOUT = 2
-- A slot occupied but not loaded yet (no link, or no item info): the whole
-- read is repeated this many more times, this far apart (about 2 s in all).
Inspect.ITEM_RETRIES = 6
Inspect.ITEM_RETRY_DELAY = 0.3
-- INSPECT_HONOR_UPDATE is awaited this long once the gear is read.
Inspect.HONOR_TIMEOUT = 1.5

-- Scorable inventory slots (GetInventoryItemLink ids) and the site's names
-- for the ones that weigh differently; the shirt (4) and the tabard (19) do
-- not count.
local SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local SLOT_NAMES = { [16] = "MAIN_HAND", [17] = "OFF_HAND", [18] = "RANGED" }

local cache = {} -- guid -> { gs, hk, at }
local pending -- the request in flight: { guid, unit, token, stage }
local lastRequestAt
local redrawing = false -- the tooltip is being redrawn after a read that found nothing
local lastReason = {} -- guid -> why the last request was or was not sent
local lastHonor = {} -- guid -> { event (stage seen in), has, returns, hk } of its last honor step
local lastStats = {} -- guid -> { occupied, links, scored } of its last gear read

local function now()
  return GetTime()
end

local function readable(value)
  if issecretvalue and issecretvalue(value) then
    return nil
  end
  return value
end

local function active()
  local core = addonNS.WildDropsCore
  return not (core and core.IsActive) or core.IsActive()
end

local function inspectFrameOpen()
  return InspectFrame ~= nil and InspectFrame.IsShown ~= nil and InspectFrame:IsShown() == true
end

-- A unit token that is the player `guid` right now: the one asked for, else
-- the target, the mouseover or the focus (the hover may have moved on).
local function tokenOf(guid, unit)
  for _, token in ipairs({ unit, "mouseover", "target", "focus" }) do
    if token and UnitExists(token) and readable(UnitGUID(token)) == guid then
      return token
    end
  end
  return nil
end

-- The live values of a GUID, or nil (never read, or older than the cache).
function Inspect.cached(guid)
  local entry = guid and cache[guid]
  if entry and now() - entry.at <= Inspect.CACHE_SECONDS then
    return entry
  end
  return nil
end

-- The honor step of a GUID, for /aotc debug (no value is a name).
function Inspect.honorLine(guid)
  local h = guid and lastHonor[guid]
  if not h then
    return "honor: not read"
  end
  return "honor: event "
    .. (h.event and ("yes (" .. h.event .. ")") or "no")
    .. ", has "
    .. tostring(h.has)
    .. ", returns "
    .. tostring(h.returns)
    .. (h.raw and (" " .. h.raw) or "")
    .. ", hk "
    .. tostring(h.hk)
end

-- The slots of a GUID's last gear read: { occupied, links, scored }, or nil.
function Inspect.lastStats(guid)
  return guid and lastStats[guid] or nil
end

-- Why the last request for a GUID was or was not sent, for /aotc debug.
function Inspect.lastReason(guid)
  return guid and lastReason[guid] or nil
end

-- Whether a request for this GUID is in flight right now (sent, not ended).
function Inspect.inFlight(guid)
  return guid ~= nil and pending ~= nil and pending.guid == guid
end

-- Whether an inspect of `unit` (its `guid`) can be sent now: true, or false
-- and the reason. Sends nothing.
function Inspect.eligible(unit, guid)
  if not active() then
    return false, "module disabled"
  end
  if ns.testBuild then
    return false, "test build"
  end
  if not guid then
    return false, "no readable GUID"
  end
  if not NotifyInspect or not GetInventoryItemLink or not (C_Timer and C_Timer.After) then
    return false, "no inspect API"
  end
  if UnitIsUnit(unit, "player") then
    return false, "the player"
  end
  if pending then
    return false, "an inspect is in flight"
  end
  if redrawing then
    -- The redraw after a failed read must not start the next attempt: that
    -- would redraw again, forever (a timeout is longer than the cooldown).
    return false, "redraw after a failed read"
  end
  if lastRequestAt and now() - lastRequestAt < Inspect.COOLDOWN then
    return false, "cooldown"
  end
  if InCombatLockdown() then
    return false, "in combat"
  end
  if inspectFrameOpen() then
    return false, "inspect window open"
  end
  local okCan, canInspect = pcall(CanInspect, unit)
  if not okCan or not canInspect then
    return false, "CanInspect refuses"
  end
  -- Index 1: the inspect distance (28 yards).
  local okRange, inRange = pcall(CheckInteractDistance, unit, 1)
  if not okRange or not inRange then
    return false, "out of inspect range"
  end
  return true, "ok"
end

-- Whether a slot of the inspected unit holds an item, even before its link
-- is loaded: GetInventoryItemID and GetInventoryItemTexture answer for an
-- occupied slot while GetInventoryItemLink is still nil (Classic Era has
-- both). Without either API, a link is the only sign.
local function occupied(token, id, link)
  if link then
    return true
  end
  if GetInventoryItemID and readable(GetInventoryItemID(token, id)) then
    return true
  end
  if GetInventoryItemTexture and readable(GetInventoryItemTexture(token, id)) then
    return true
  end
  return false
end

-- Equipped items of `token` as GearScore.calculate reads them, and whether
-- the read is complete: every occupied slot has a link and cached item
-- info. An occupied slot not loaded yet is not an empty one: the read is
-- then incomplete and its items must not be scored. Returns items, complete,
-- stats = { occupied, links, scored } (for /aotc debug).
local function readItems(token)
  local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
  local items = {}
  local stats = { occupied = 0, links = 0, scored = 0 }
  local complete = true
  for _, id in ipairs(SLOTS) do
    local link = readable(GetInventoryItemLink(token, id))
    if occupied(token, id, link) then
      stats.occupied = stats.occupied + 1
      if link then
        stats.links = stats.links + 1
        local name, _, quality, level, _, _, _, _, equipLoc = getInfo(link)
        if name then
          stats.scored = stats.scored + 1
          items[#items + 1] = {
            slot = SLOT_NAMES[id] or ("SLOT" .. id),
            inventoryType = type(equipLoc) == "string" and equipLoc:gsub("^INVTYPE_", "") or nil,
            quality = readable(quality),
            itemLevel = readable(level),
          }
        else
          complete = false
        end
      else
        complete = false
      end
    end
  end
  return items, complete, stats
end

-- The lifetime Honorable Kills from GetInspectHonorData's returns: the 10th
-- of the 12 in Classic Era's InspectPVPFrame (sessionHK, sessionDK,
-- yesterdayHK, yesterdayHonor, thisweekHK, thisweekHonor, lastweekHK,
-- lastweekHonor, lastweekStanding, lifetimeHK, lifetimeDK, lifetimeRank),
-- the 5th of the 6 the wiki documents (todayHK, todayHonor, yesterdayHK,
-- yesterdayHonor, lifetimeHK, lifetimeRank), and the 5th of the 9 the Forever
-- client returns (measured in game: the 5th, 2368, matched the lifetime kills
-- of the inspect honor panel). Any other count is not guessed: nil. Also
-- returns the count of values and the raw values.
local SHORT_TYPES = { string = "str", boolean = "bool", table = "table", ["function"] = "fn" }

-- The returns as /aotc debug shows them: a number as is, anything else by
-- its type ("str", "nil", "bool", "secret"), never its content.
local function rawReturns(count, ...)
  local parts = {}
  for i = 1, count do
    local value = select(i, ...)
    if issecretvalue and issecretvalue(value) then
      parts[i] = "secret"
    elseif type(value) == "number" then
      parts[i] = tostring(value)
    else
      parts[i] = SHORT_TYPES[type(value)] or type(value)
    end
  end
  return "[" .. table.concat(parts, ",") .. "]"
end

local function lifetimeKills(...)
  local count = select("#", ...)
  local value
  if count == 12 then
    value = select(10, ...)
  elseif count == 6 or count == 9 then
    value = select(5, ...)
  end
  value = readable(value)
  return type(value) == "number" and value > 0 and value or nil, count, rawReturns(count, ...)
end
Inspect.lifetimeKills = lifetimeKills

-- The own lifetime Honorable Kills (the first return of GetPVPLifetimeStats,
-- Classic's API; not verified on every client): a readable number above 0,
-- else nil. Also the returns as rawReturns shows them, "n.a." without the
-- function, "error" when it throws.
local function ownKills()
  if type(GetPVPLifetimeStats) ~= "function" then
    return nil, "n.a."
  end
  local function digest(ok, ...)
    if not ok then
      return nil, "error"
    end
    local value = readable((...))
    return type(value) == "number" and value > 0 and value or nil, rawReturns(select("#", ...), ...)
  end
  return digest(pcall(GetPVPLifetimeStats))
end

-- The live values of the player's own character, read now from the client
-- with no inspect: { hk = ..., at = ... }, or nil when not known (the
-- package's stay). Never throws and touches no request or cache of others.
function Inspect.own(guid, classId, request)
  if not active() or ns.testBuild or not guid then
    return nil
  end
  local ok, hk = pcall(ownKills)
  if not ok then
    Inspect.errors = (Inspect.errors or 0) + 1
    return nil
  end
  if hk then
    return { hk = hk, at = now() }
  end
  return nil
end

local function finish(request, gs, hk)
  if pending ~= request then
    return
  end
  pending = nil
  lastReason[request.guid] = request.reason or ((gs or hk) and "read" or "nothing read")
  if gs or hk then
    cache[request.guid] = { gs = gs, hk = hk, at = now() }
  end
  -- Ours to clear, unless the user opened the inspect window meanwhile.
  if ClearInspectPlayer and not inspectFrameOpen() then
    pcall(ClearInspectPlayer)
  end
  -- Also when nothing was read: the tooltip shows "Scanning…" while the
  -- request is in flight and must go back to its no-data line.
  if Inspect.onResult then
    local failed = not (gs or hk)
    redrawing = failed
    pcall(Inspect.onResult, request.unit, request.guid)
    redrawing = false
  end
end

local function safe(request, fn)
  local ok = pcall(fn)
  if not ok then
    Inspect.errors = (Inspect.errors or 0) + 1
    finish(request, nil, nil)
  end
end

-- Reads the lifetime HKs now, finishes the request with them and keeps what
-- was seen for /aotc debug.
local function finishWithHonor(request, has)
  local hk, count, raw = lifetimeKills(GetInspectHonorData())
  lastHonor[request.guid] = { event = request.honorEvent, has = has, returns = count, raw = raw, hk = hk }
  finish(request, request.gs, hk)
end

-- HasInspectHonorData as a word: "yes", "no", or "n.a." without the function.
local function hasHonorData()
  if not HasInspectHonorData then
    return "n.a."
  end
  return readable(HasInspectHonorData()) and "yes" or "no"
end

-- The honor step: the data may already be there (the event came while the
-- gear was read, or the game has it), else it is asked for and the event
-- awaited; at the timeout one more read is tried when the game says it has
-- the data (or cannot say).
local function readHonor(request, gs)
  request.gs = gs
  request.stage = "honor"
  if not GetInspectHonorData then
    lastHonor[request.guid] = { has = "n.a.", returns = "n.a." }
    finish(request, gs, nil)
    return
  end
  local has = hasHonorData()
  if request.honorEvent or has == "yes" or not RequestInspectHonorData then
    finishWithHonor(request, has)
    return
  end
  RequestInspectHonorData()
  C_Timer.After(Inspect.HONOR_TIMEOUT, function()
    if pending == request and request.stage == "honor" then
      safe(request, function()
        local later = hasHonorData()
        if later == "no" then
          lastHonor[request.guid] = { event = request.honorEvent, has = later, returns = "n.a." }
          finish(request, gs, nil)
        else
          finishWithHonor(request, later)
        end
      end)
    end
  end)
end

local function readGear(request)
  safe(request, function()
    if pending ~= request then
      return
    end
    -- Gear Score is handled by GearScoreForever; read only Honorable Kills.
    readHonor(request, nil)
  end)
end

local function onEvent(_, event, arg1)
  if not active() then
    pending = nil
    return
  end
  local request = pending
  if not request then
    return
  end
  if event == "INSPECT_READY" and request.stage == "ready" and readable(arg1) == request.guid then
    request.stage = "gear"
    readGear(request)
  elseif event == "INSPECT_HONOR_UPDATE" then
    -- Kept in any stage: it may fire on its own, before the honor step.
    request.honorEvent = request.honorEvent or request.stage
    if request.stage == "honor" then
      safe(request, function()
        finishWithHonor(request, hasHonorData())
      end)
    end
  end
end

-- Sends the inspect of `unit` if it can be sent now; true, or false and the
-- reason (kept for /aotc debug). The result lands in the cache and calls
-- Inspect.onResult(unit, guid), with or without a result.
function Inspect.request(unit, guid, classId)
  local ok, reason = Inspect.eligible(unit, guid)
  if not ok then
    if reason ~= "cooldown" and reason ~= "an inspect is in flight" then
      lastReason[guid or "?"] = reason
    end
    return false, reason
  end
  local request = { guid = guid, unit = unit, classId = classId, stage = "ready" }
  local sent = pcall(NotifyInspect, unit)
  if not sent then
    lastReason[guid] = "NotifyInspect failed"
    return false, "NotifyInspect failed"
  end
  pending = request
  lastRequestAt = now()
  lastReason[guid] = "requested"
  C_Timer.After(Inspect.TIMEOUT, function()
    if pending == request and request.stage == "ready" then
      lastReason[guid] = "timeout"
      finish(request, nil, nil)
      lastReason[guid] = "timeout"
    end
  end)
  return true, "requested"
end

-- Starts listening for the inspect events (once, at login).
function Inspect.start()
  if Inspect.frame then
    return
  end
  local frame = CreateFrame("Frame")
  frame:RegisterEvent("INSPECT_READY")
  frame:RegisterEvent("INSPECT_HONOR_UPDATE")
  frame:SetScript("OnEvent", onEvent)
  Inspect.frame = frame
end

-- Test hook: forgets every cache and request.
function Inspect.reset()
  redrawing = false
  cache, pending, lastRequestAt, lastReason, lastStats, lastHonor = {}, nil, nil, {}, {}, {}
end

if type(ns) == "table" then
  ns.Inspect = Inspect
end

return Inspect
