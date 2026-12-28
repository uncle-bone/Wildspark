local addonName, ns = ...

---------------------------------------------------------------------------
-- Sharing camps with other WildFire and Camping Kit users (same Camping Kit channels).
--
-- While you're at a camp, the kit tells other kit users where it is and
-- what's at it, over a hidden chat channel of its own (addon messages only,
-- nothing in your chat). Everyone keeps the camps they hear about until the
-- fire burns out, and shows them as tent pins on the world map and minimap
-- (CampMap.lua).
--
-- Layers: players on another layer can't see your fire, so every camp is
-- tagged with the layer it's on, and only camps on your own layer show. The
-- game has no "which layer" call; like other Forever layer addons, the kit
-- reads it from the GUIDs of NPCs you see (nameplates, target, mouseover).
-- Until it has seen one since you last changed zone or group, your layer is
-- unknown: nothing is shared and only camps you're at show.
--
-- Where a camp is: the fire itself, not where someone stood. Campfire Nearby
-- reaches about RANGE yards and the game says nothing about which fire it
-- comes from, so a camp's spot is worked out:
--   * You built it: exactly where you cast it.
--   * Otherwise: the average of where you stood while at it (people stand
--     and sit by the fire), counting spots you stood still at; your arrival
--     point, on the range's edge, only until there's better.
--   * Every kit user's estimate for a camp is averaged; a built one wins.
--   * The game says when you're next to a cooking fire (about 15 yards), so a
--     kit user at a camp who's that close knows the spot (Net.CheckCooking).
-- Only a spot someone actually knows gets a tent pin: built, found by cooking
-- range, announced, or reported by whoever lit the fire through Happy Camper
-- (Net.Known). The rest
-- show as a dashed ring, "somewhere around here", that keeps improving but only
-- moves when the estimate has really changed (Net.Shown), and your own camp
-- shows nothing until it's settled, so no pin ever trails you around.
-- The aura is sticky: you keep your first fire's until you walk out of its
-- range, then pick up the next one's a second later. A swap like that marks
-- the two as different fires, never shown as one pin.
---------------------------------------------------------------------------

local Core = ns.Core
local U = Core.U

local Net = {}
ns.CampNet = Net

local PREFIX = "CampingKit" -- kept for Camping Kit compatibility: shared channels and message prefix
-- The one channel every kit user shared up to 1.10. Left on login now:
-- with thousands of users it was full, and most of what it carried was
-- other zones' and layers' camps the map never shows.
local OLD_CHANNEL = "CampingKitNet"
local VERSION = 2
local FIRE_LIFE = 600     -- seconds a campfire burns
local STILL_THERE = 90    -- a camp someone's still at lives at least this long past their last word
local HEARTBEAT = 60      -- while at a camp, say so this often ...
local HEARTBEAT_JITTER = 15 -- ... give or take, so a camp's kit users don't all speak at once
local QUIET_AFTER = 2     -- heard this many others at your camp within a HEARTBEAT: your heartbeat isn't needed
local CHANGE_DELAY = 2    -- seconds before telling others what changed at your camp ...
local CHANGE_JITTER = 6   -- ... plus up to this; if someone else says it first, you don't
local RANGE = 100         -- yards Campfire Nearby reaches from its fire (about; measured on the beta)
local SAME_FIRE = 50      -- yards: camps whose fires are this close (same layer and continent) are one camp
local SAMPLE = 5          -- seconds between position samples while at a camp
local REJOIN = 60        -- seconds: back in range of the camp you just left this soon, it's the same camp
local SWAP = 3            -- seconds: losing one fire's aura and getting another's this fast is a swap

Net.fires = {}            -- every camp known: see Record below

---------------------------------------------------------------------------
-- Your layer
---------------------------------------------------------------------------

local layer, layerContinent, layerGUID

local function Continent()
    local _, _, _, instance = UnitPosition("player")
    if U.Sealed(instance) then return nil end
    return instance
end

-- A creature's GUID: Creature-0-server-instance-zoneUID-npcID-spawnUID. The
-- zoneUID part differs between layers of the same zone.
local function LayerFromGUID(guid)
    if not guid or U.Sealed(guid) or type(guid) ~= "string" then return nil end
    local kind, _, _, _, zone = strsplit("-", guid)
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    if not zone or zone == "" or zone == "0" then return nil end
    return zone
end

local function SeeUnit(unit)
    if not UnitExists(unit) or UnitIsPlayer(unit) then return end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok then return end
    local l = LayerFromGUID(guid)
    if not l then return end
    local cont = Continent()
    if l ~= layer or cont ~= layerContinent then
        layer, layerContinent, layerGUID = l, cont, guid
        if ns.CampMap then ns.CampMap.Refresh() end
        Net.CampChanged()
    end
end

local function ForgetLayer()
    if layer then
        layer, layerContinent, layerGUID = nil, nil, nil
        if ns.CampMap then ns.CampMap.Refresh() end
    end
end

function Net.Layer() return layer end

function Net.LayerInfo() return layer, layerContinent, layerGUID end

---------------------------------------------------------------------------
-- Where you are, in world yards (to compare camps) and on the map
---------------------------------------------------------------------------

function Net.Here()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition and C_Map.GetWorldPosFromMapPos) then return nil end
    local map = C_Map.GetBestMapForUnit("player")
    if not map or U.Sealed(map) then return nil end
    local pos = C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return nil end
    local ok, cont, world = pcall(C_Map.GetWorldPosFromMapPos, map, pos)
    if not ok or not cont or not world then return nil end
    local wx, wy = world:GetXY()
    local mx, my = pos:GetXY()
    return { cont = cont, wx = wx, wy = wy, map = map, mx = mx, my = my }
end

local function Dist(a, b)
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    return math.sqrt(dx * dx + dy * dy)
end

---------------------------------------------------------------------------
-- Camps: one record per fire
--   { layer, cont, wx, wy, map, mx, my, tier, full, spells = { spellID, ... },
--     wants = { spellID, ... } (what it's looking for), wantsAt,
--     started (server time or nil), first, last (server times), from, mine }
---------------------------------------------------------------------------

local function Now() return GetServerTime and GetServerTime() or time() end

function Net.Alive(f, now)
    now = now or Now()
    local deadline = (f.started or f.first) + FIRE_LIFE
    return now < deadline or now < f.last + STILL_THERE
end

-- Seconds of burn left, if it can be told.
function Net.Left(f)
    local left = (f.started or f.first) + FIRE_LIFE - Now()
    return left > 0 and left or nil
end

-- Two camps known to be different fires (your aura swapped between them, or
-- you built one while at the other): never merged, whatever the distance.
local function Distinct(a, b) return a.distinct[b] or b.distinct[a] end
local function MarkDistinct(a, b)
    if a and b and a ~= b then a.distinct[b], b.distinct[a] = true, true end
end
local function NewRecord(f)
    f.est = f.est or {}
    f.distinct = setmetatable({}, { __mode = "k" })
    f.spells, f.wants = f.spells or {}, f.wants or {}
    return f
end

-- The fire's spot from everyone's estimates: a built one's exact spot, else
-- an announced (pinned) spot, else the average weighted by how many samples
-- each took. The map spot follows.
local function SetCentre(f)
    local sx, sy, n, exact, cooked, pinned = 0, 0, 0, nil, nil, nil
    for _, e in pairs(f.est) do
        if e.exact then exact = e elseif e.cooked then cooked = e elseif e.pinned then pinned = e end
        local w = math.max(1, e.n or 1)
        sx, sy, n = sx + e.wx * w, sy + e.wy * w, n + w
    end
    local fixed = exact or cooked or pinned
    if fixed then f.wx, f.wy = fixed.wx, fixed.wy
    elseif n > 0 then f.wx, f.wy = sx / n, sy / n end
    f.exact, f.cooked = exact and true or false, (not exact and cooked) and true or false
    f.pinned, f.n = (not exact and not cooked and pinned) and true or false, n
    if C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D and f.map then
        local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, f.cont, CreateVector2D(f.wx, f.wy), f.map)
        if ok and pos then f.mx, f.my = pos:GetXY() end
    end
end

-- The nearest camp whose fire is within SAME_FIRE of this one.
local function Find(r)
    local best, bd
    for _, f in ipairs(Net.fires) do
        if f ~= r and f.layer == r.layer and f.cont == r.cont and not (r.distinct and Distinct(f, r)) then
            local d = Dist(f, r)
            if d <= SAME_FIRE and (not bd or d < bd) then best, bd = f, d end
        end
    end
    return best
end

local function Remove(f)
    for i, g in ipairs(Net.fires) do
        if g == f then table.remove(Net.fires, i) return end
    end
end

-- Two records turned out to be one fire: keep one with what both knew.
local function Absorb(keep, gone)
    for who, e in pairs(gone.est) do
        if not keep.est[who] then keep.est[who] = e end
    end
    keep.tier = math.max(keep.tier or 0, gone.tier or 0)
    if not keep.mine and (gone.mine or #gone.spells > #keep.spells) then keep.spells, keep.full = gone.spells, gone.full end
    if (gone.wantsAt or 0) > (keep.wantsAt or 0) then keep.wants, keep.wantsAt = gone.wants, gone.wantsAt end
    if gone.started and (not keep.started or gone.started < keep.started) then keep.started = gone.started end
    keep.first = math.min(keep.first or gone.first, gone.first or keep.first)
    if (gone.last or 0) > (keep.last or 0) then keep.last, keep.from, keep.fromFull = gone.last, gone.from, gone.fromFull end
    keep.yours = keep.yours or gone.yours
    keep.violet = keep.violet or gone.violet
    for g in pairs(gone.distinct) do MarkDistinct(keep, g) end
    Remove(gone)
    SetCentre(keep)
end

-- A camp's spot moved: fold in any record now on the same fire. Your own
-- camp is always the one kept.
local function Fold(f)
    while true do
        local g = Find(f)
        if not g then return f end
        if g.mine then f, g = g, f end
        Absorb(f, g)
    end
end

-- A sender is at one camp at a time: their estimate leaves any other camp.
local function DropSender(who, except)
    for _, f in ipairs(Net.fires) do
        if f ~= except and f.est[who] then
            f.est[who] = nil
            if next(f.est) then SetCentre(f) end -- with nobody's estimate left, it keeps its spot
        end
    end
end

-- Someone else's report about a camp: new, or an update.
local function Merge(r)
    DropSender(r.from)
    local e = { wx = r.wx, wy = r.wy, n = r.n or 1, exact = r.exact or nil, cooked = r.cooked or nil, pinned = r.pinned or nil }
    local f = Find(r)
    if not f then
        f = NewRecord(r)
        f.est[r.from] = e
        f.first = r.first or Now()
        Net.fires[#Net.fires + 1] = f
        SetCentre(f)
        return f
    end
    -- Someone's there since you found no fire at its spot: its spot was off.
    if f.noFireAt and r.last > f.noFireAt + 30 then f.noFire, f.noFireAt = nil, nil end
    -- Newer word wins on what's there; the oldest times stay.
    if r.last >= (f.last or 0) then
        f.tier = math.max(f.tier or 0, r.tier or 0)
        f.full = r.full
        if #r.spells >= #f.spells and not f.mine then f.spells = r.spells end
        f.from, f.fromFull, f.last = r.from, r.fromFull, r.last
    end
    if r.started and (not f.started or r.started < f.started) then f.started = r.started end
    f.violet = f.violet or r.violet
    -- What it's looking for: the newest change wins, here and at the camp itself.
    if (r.wantsAt or 0) > (f.wantsAt or 0) then
        f.wants, f.wantsAt = r.wants, r.wantsAt
        if f.mine and ns.Camp.ApplyWants then ns.Camp.ApplyWants(r.wants, r.wantsAt) end
    end
    f.est[r.from] = e
    SetCentre(f)
    f = Fold(f)
    if f.mine then Net.HeardAtMine(f, r) end
    return f
end

local function Prune()
    local now, keep = Now(), {}
    for _, f in ipairs(Net.fires) do
        if Net.Alive(f, now) then keep[#keep + 1] = f end
    end
    Net.fires = keep
end

-- The camps to show: on your layer (and faction), or the one you're at.
function Net.Visible()
    Prune()
    local list, Others = {}, ns.CampOthers
    for _, f in ipairs(Net.fires) do
        if f.mine then
            if Net.Settled(f) then list[#list + 1] = f end
        elseif layer and f.layer == layer and not (Others and Others.NoFire(f)) then
            list[#list + 1] = f
        end
    end
    if Others then Others.AddVisible(list) end -- Happy Camper's and chat's (CampOthers.lua)
    if ns.CampLookup then ns.CampLookup.AddVisible(list) end -- other layers', while you search (CampLookup.lua)
    return list
end

-- Every camp the kit knows of its own (not Happy Camper's or chat's), alive.
function Net.Camps()
    Prune()
    return Net.fires
end

---------------------------------------------------------------------------
-- The channel
---------------------------------------------------------------------------

local function Enabled()
    local kit = ns.kit
    return kit and kit.db and kit.db.campShare ~= false
end

-- Hidden addon channels the kit looks after: the zone channels here, and
-- HappyCamper (CampOthers.lua) when Happy Camper itself isn't installed.
--
-- Busy custom channels turn players away (the join is answered with
-- NOT_ALLOWED_IN_CHANNEL) and the game says nothing in chat. Up to 1.10 the
-- kit never noticed: it tried once at login and stayed off the network all
-- session. Now each channel has a state, a refused join is retried after
-- REFUSED_WAIT, and /ck net shows it all.
--
-- Manners: join late (the channel list has held still STABLE seconds and
-- the game's own channels are in, so General and Trade have their numbers
-- first), never in an instance (no camps there), hidden from every chat
-- window, and kept last in the channel list (see "Last in the channel
-- list" below).

local STABLE = 5           -- seconds the channel list must hold still before joining
local JOIN_CHECK = 5       -- seconds after a join to see whether it took
local REFUSED_WAIT = 600   -- seconds before trying again after being turned away
local WORLD_WAIT = 60      -- seconds to wait for the game's own channels before joining anyway
local REFUSALS = { NOT_ALLOWED_IN_CHANNEL = true, WRONG_PASSWORD = true, BANNED = true }

-- Pacing (1.11.2). The server limits how fast you can join and leave
-- channels; asking faster gets "You are doing this too quickly" in chat for
-- each request turned down. 1.11.1 could ask for several at once (a pile of
-- strays after a /reload) and asked again every 5 seconds for any leave that
-- hadn't taken, which kept a throttled player throttled. Now: one join or
-- leave every OP_GAP seconds at most; a leave that didn't take is asked again
-- after LEAVE_FIRST seconds, doubling up to LEAVE_MAX; a channel that drops
-- out from under the kit is rejoined after DROP_WAIT, doubling.
local OP_GAP = 3
local LEAVE_FIRST = 10
local LEAVE_MAX = 300
local DROP_WAIT = 30
local STRAY_WAIT = 60      -- seconds after loading before strays are left while your zone's channel isn't known

local chans = {}           -- [name] = channel state (Net.ManageChannel)
local current              -- this zone's channel name (zone channels, below)
local previous = {}        -- [name] = GetTime() to leave it: the zone you just left
local listSig, listSince   -- the channel list, and since when it's held still
local worldWaitFrom        -- when the kit started waiting for the game's own channels

local function ChannelNumber(name)
    local id = GetChannelName and GetChannelName(name) or 0
    if U.Sealed(id) then return nil end
    return (id and id ~= 0) and id or nil
end

Net.Enabled, Net.ChannelNumber, Net.Now = Enabled, ChannelNumber, Now

-- A hidden channel's state (Net.ManageChannel), or nil if the kit isn't looking after it.
function Net.Channel(name) return chans[name] end


-- Whether a chat window shows a channel: true, false, or nil if it can't tell.
local function Listed(cf, name)
    local list = cf.channelList
    if type(list) ~= "table" then return nil end
    local up = name:upper()
    for _, v in pairs(list) do
        if type(v) == "string" and not U.Sealed(v) and v:upper() == up then return true end
    end
    return false
end

-- 12.x moved chat onto the chat frame's own methods and ChatFrameUtil; the
-- old ChatFrame_* globals are only aliases that load with the
-- loadDeprecationFallbacks CVar, so without it this used to do nothing.
-- onlyIfListed: skip windows that don't show it (or can't tell), so the
-- CHANNEL_UI_UPDATE check doesn't remove the same channel over and over.
local function HideFromChat(name, onlyIfListed)
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        local listed = cf and Listed(cf, name)
        if cf and (listed or (listed == nil and not onlyIfListed)) then
            if cf.RemoveChannel then
                pcall(cf.RemoveChannel, cf, name)
            elseif ChatFrame_RemoveChannel then
                pcall(ChatFrame_RemoveChannel, cf, name)
            end
        end
    end
end

local function InInstance()
    local inside = IsInInstance and IsInInstance()
    return inside and true or false
end

-- The channel list: how many you're in, the numbers taken, and a signature
-- to tell when it changes.
local function ChannelList()
    local taken, names = {}, {}
    if GetChannelList then
        local list = { GetChannelList() }
        for i = 1, #list, 3 do
            if type(list[i]) == "number" then taken[list[i]] = true end
            names[#names + 1] = tostring(list[i]) .. tostring(list[i + 1])
        end
    end
    return #names, taken, table.concat(names, ",")
end

-- Highest number held by a built-in world/zone channel (General, Trade,
-- LocalDefense...), 0 if none are joined yet, nil if we can't tell. Found by
-- category, never by name, so this works in every game language.
local function LastWorldSlot()
    if not (GetNumDisplayChannels and GetChannelDisplayInfo) then return nil end
    local last = 0
    for i = 1, GetNumDisplayChannels() or 0 do
        local ok, _, header, _, number, _, _, category = pcall(GetChannelDisplayInfo, i)
        if ok and not header and number and category == "CHANNEL_CATEGORY_WORLD" then
            last = math.max(last, number)
        end
    end
    return last
end

-- False while none of the game's own channels are in yet.
function Net.WorldChannelsIn()
    return LastWorldSlot() ~= 0
end

-- Why a join can't happen yet, or nil if it can.
local function NotYet(t)
    if InInstance() then return "in an instance" end
    if not listSince or t - listSince < STABLE then return "waiting for the channel list to settle" end
    local count, taken = ChannelList()
    if count >= (MAX_WOW_CHAT_CHANNELS or 20) then return "no free chat channels" end
    if LastWorldSlot() == 0 then
        worldWaitFrom = worldWaitFrom or t
        -- Some places never join them; after a while the kit joins anyway.
        if t - worldWaitFrom < WORLD_WAIT then return "waiting for General and Trade" end
    else
        worldWaitFrom = nil
    end
    return nil
end

local lastOp = -math.huge  -- when the kit last asked to join or leave a channel
local function TakeTurn(t)
    if t - lastOp < OP_GAP then return false end
    lastOp = t
    return true
end

-- Channels to leave, by name; LeaveStrays does it, one at a time.
local toLeave = {}
local KeepUntilMoved -- (name) true while a kit channel should be moved to the back before it's left (below)
function Net.LeaveSoon(name)
    if type(name) == "string" then toLeave[name] = true end
end

local function TickChannel(c, t)
    local id = ChannelNumber(c.name)
    if not c.want() then
        if id and c.ours then toLeave[c.name] = true end
        c.ours, c.joinAt, c.state = nil, nil, "off"
        return
    end
    if id then
        if c.joinAt or not c.ours then HideFromChat(c.name) end
        c.ours, c.joinAt = true, nil
        if c.state ~= "in" then c.state, c.since = "in", t end
        return
    end
    if c.ours and c.state == "in" then
        -- Gone without the kit leaving it (a /leave, another addon, a loading
        -- screen): don't ask to join again straight away.
        c.drops = c.drops + 1
        c.state, c.refusedUntil = "dropped", t + math.min(REFUSED_WAIT, DROP_WAIT * 2 ^ (c.drops - 1))
        return
    end
    if c.joinAt then
        if t - c.joinAt < JOIN_CHECK then return end
        -- The join didn't take: turned away (or a notice we didn't recognise).
        c.joinAt, c.refusedUntil, c.refusals = nil, t + REFUSED_WAIT, c.refusals + 1
        c.state = "turned away"
        return
    end
    if t < c.refusedUntil then return end
    local why = NotYet(t)
    if why then
        c.state = why
        return
    end
    if JoinTemporaryChannel then
        if not TakeTurn(t) then
            c.state = "waiting its turn"
            return
        end
        pcall(JoinTemporaryChannel, c.name)
        c.joinAt, c.state = t, "joining"
    end
end

-- Look after a hidden channel: want() says whether it should be joined.
function Net.ManageChannel(name, want)
    chans[name] = { name = name, want = want, state = "off", refusedUntil = 0, refusals = 0, drops = 0, sent = 0, heard = 0 }
    return chans[name]
end

-- A setting changed: try again now rather than waiting out a refusal.
function Net.RetryChannel(name)
    local c = chans[name]
    if c then c.refusedUntil = 0 end
end

-- Kit zone channels you're in that the kit no longer wants: left over from
-- a /reload (temporary channels survive it, the kit's list of them doesn't),
-- or a join that came through after the kit had already moved on (it never
-- saw the channel as its own, so never left it). Found by name, so they're
-- left whatever happened. (1.11.1)
-- Every leave goes through here (1.11.2), paced (see TakeTurn) and backing off.
local ZONE_CHANNEL = "^CK[AH]%d+L.+Z%d+$"
-- A zone's lookup channel for finding camps on other layers (CampLookup.lua),
-- e.g. CKH1D1411: no layer in it, and never mistaken for a zone channel.
local LOOKUP_CHANNEL = "^CK[AH]%d+D%d+$"
Net.LOOKUP_CHANNEL = LOOKUP_CHANNEL
local leaving = {}         -- [name] = { at = when to ask again, wait = seconds it waited last }
local loadedAt = GetTime()

local function Wanted(name)
    local c = chans[name]
    return c and c.want() or false
end

local function Stray(name)
    if not (name:find(ZONE_CHANNEL) or name:find(LOOKUP_CHANNEL)) then return false end
    return not Wanted(name)
end

local function LeaveStrays(t)
    if not (GetChannelList and LeaveChannelByName) then return end
    -- Just after a /reload the kit doesn't know your zone's channel yet (it
    -- needs your layer), so the one you're in looks like a stray: it was
    -- left, then joined again moments later. Wait until it's known, or a minute.
    local strays = current or t - loadedAt >= STRAY_WAIT
    local list, there = { GetChannelList() }, {}
    for i = 2, #list, 3 do
        local name = list[i]
        if type(name) == "string" and not U.Sealed(name) then
            there[name] = true
            local go = false
            if toLeave[name] then
                if Wanted(name) then toLeave[name] = nil else go = true end -- wanted again (back over the border)
            end
            if not go and strays and Stray(name) then go = true end
            -- Leaving from in front of General would leave /1 empty for good
            -- (the game never moves General back into it), and the next kit
            -- channel would take it. Moved to the back first, then left.
            if go and KeepUntilMoved(name) then go = false end
            local l = leaving[name]
            if go and (not l or t >= l.at) and TakeTurn(t) then
                local wait = l and math.min(LEAVE_MAX, l.wait * 2) or LEAVE_FIRST
                leaving[name] = { at = t + wait, wait = wait }
                pcall(LeaveChannelByName, name)
            end
        end
    end
    -- Left (or never there): forget them.
    for name in pairs(leaving) do if not there[name] then leaving[name] = nil end end
    for name in pairs(toLeave) do if not there[name] then toLeave[name] = nil end end
end

-- Keeping the kit's channels out of chat (1.11.2). Zone channels are joined
-- and left as you travel, and the game prints "Joined Channel" / "Left
-- Channel" for each, before the kit can take the channel out of the chat
-- windows. A chat filter drops every notice (and "X joined / left" line) for
-- a channel the kit looks after: its zone channels, 1.10's CampingKitNet, and
-- any name passed to Net.QuietChannel (Happy Camper's, when the kit leaves it
-- for a player without Happy Camper). Matched by name only, so General,
-- Trade and every other channel are untouched. A notice the game hands over
-- sealed (secret) is let through: it can't be read.
local NOTICE_EVENTS = { "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER",
    "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE" }
local quiet = { [OLD_CHANNEL:upper()] = true }
local chatFiltered = false

function Net.QuietChannel(name)
    if type(name) == "string" then quiet[name:upper()] = true end
end

local function KitChannel(name)
    if not name or U.Sealed(name) or type(name) ~= "string" or name == "" then return false end
    name = name:gsub("^%d+%.%s*", ""):upper() -- "6. CKH1L618Z1411" -> "CKH1L618Z1411"
    return quiet[name] == true or name:find(ZONE_CHANNEL) ~= nil or name:find(LOOKUP_CHANNEL) ~= nil
end

-- (chatFrame, event, text, player, language, channel string, ..., base name)
local function NoticeFilter(_, _, _, _, _, channel, _, _, _, _, base)
    return KitChannel(base) or KitChannel(channel)
end

local function AddChatFilter()
    if chatFiltered then return end
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if not add then return end
    local ok = false
    for _, e in ipairs(NOTICE_EVENTS) do
        if pcall(add, e, NoticeFilter) then ok = true end
    end
    chatFiltered = ok
end
AddChatFilter() -- Blizzard's chat code is loaded before addons; tried again at login if not

---------------------------------------------------------------------------
-- Last in the channel list (1.12.1)
--
-- The game gives a new channel the lowest free number. Joining late isn't
-- enough on its own: after a login or a loading screen the kit can still
-- get in before General, and a kit channel left from the front of the list
-- leaves a gap the next one fills. Once the kit had /1, every zone change
-- handed /1 to the next zone's channel and General stayed on /2.
--
-- So the kit keeps its channels behind every other channel. A kit channel
-- with someone else's channel right after it swaps places with that one,
-- one step at a time, so everyone else keeps their order and General gets
-- /1 back. C_ChatInfo.SwapChatChannelsByChannelIndex takes channel numbers
-- (as Shuklock's Chat's Up and Down buttons use it). 1.10.1 stopped using it
-- for fear it could taint the chat window, but Forever's API docs (1.60.1)
-- put no restriction on it beyond secret arguments (the kit never passes
-- one), and the call runs none of Blizzard's Lua, so there's nothing for
-- the kit to taint.
--
-- Only the kit's own channels move. Never in combat or chat lockdown. One
-- swap at a time, the next once the last shows in the channel list. Sends
-- wait while a swap is under way, so nothing goes out on the number the kit
-- just gave away. A kit channel is left only from the back of the list.
-- If swaps change nothing (SWAP_FAILS in a row), or the kit swaps on and
-- on (SWAP_LIMIT in SWAP_WINDOW; getting from /1 to the back takes one per
-- channel passed), another addon is likely moving channels too: the kit
-- lets it be for MOVE_PAUSE, and leaves its channels as before meanwhile.
---------------------------------------------------------------------------

local MOVE_SETTLE = 2      -- seconds the channel list must hold still before a swap
local SWAP_TAKE = 5        -- seconds for a swap to show in the channel list
local SEND_HOLD = 1        -- seconds sends still wait once a swap has shown
local SWAP_LIMIT, SWAP_WINDOW = 30, 300 -- more swaps than this in that many seconds: another addon's at it
local MOVE_PAUSE = 600     -- seconds the kit then lets it be
local SWAP_FAILS = 3       -- swaps in a row that changed nothing before pausing

-- swaps: when each swap was made (SWAP_WINDOW); swap: { name, sig, at } while one is under way
local order = { swaps = {}, fails = 0 }

-- Every channel you're in, in number order, each marked as the kit's or
-- not; nil if the list can't be read (a sealed value in it).
local function Lineup()
    if not GetChannelList then return nil end
    local list, out = { GetChannelList() }, {}
    for i = 1, #list, 3 do
        local n, name = list[i], list[i + 1]
        if U.Sealed(n) or U.Sealed(name) or type(n) ~= "number" then return nil end
        out[#out + 1] = { n = n, name = name, kit = KitChannel(name) }
    end
    table.sort(out, function(a, b) return a.n < b.n end)
    return out
end

local function SwapFn()
    return C_ChatInfo and C_ChatInfo.SwapChatChannelsByChannelIndex
end

-- Why the kit can't move a channel right now, or nil if it can.
local function CantMove(t)
    if order.gaveUp then return order.gaveUp end
    if not SwapFn() then return "this game version can't reorder channels" end
    if order.pausedUntil and t < order.pausedUntil then return "paused" end
    if InCombatLockdown and InCombatLockdown() then return "in combat" end
    local lock = C_ChatInfo.InChatMessagingLockdown
    if lock then
        local ok, on = pcall(lock)
        if ok and (U.Sealed(on) or on) then return "chat lockdown" end
    end
    return nil
end

-- The first kit channel with someone else's channel right after it, and that one.
local function OutOfPlace(lineup)
    for i = 1, #lineup - 1 do
        local a, b = lineup[i], lineup[i + 1]
        if a.kit and not b.kit then return a, b end
    end
end

-- Hold a kit channel that's about to be left until it's at the back, while
-- the kit can move it (out of combat it will). Never while moving is off.
KeepUntilMoved = function(name)
    local t = GetTime()
    if order.gaveUp or not SwapFn() or (order.pausedUntil and t < order.pausedUntil) then return false end
    local n = ChannelNumber(name)
    local lineup = n and Lineup()
    if not lineup then return false end
    for _, e in ipairs(lineup) do
        if e.n > n and not e.kit then return true end
    end
    return false
end

-- True while a swap is under way: sends wait.
function Net.Moving()
    return order.holdUntil ~= nil and GetTime() < order.holdUntil
end

-- Once a second, after the joins and leaves.
local function TickOrder(t)
    local s = order.swap
    if s then
        if listSig ~= s.sig then -- it shows (or something else changed: look again)
            order.swap, order.fails, order.holdUntil = nil, 0, t + SEND_HOLD
        elseif t - s.at >= SWAP_TAKE then -- nothing changed
            order.swap, order.holdUntil = nil, nil
            order.fails = order.fails + 1
            if order.fails >= SWAP_FAILS then order.fails, order.pausedUntil = 0, t + MOVE_PAUSE end
        else
            return
        end
    end
    local lineup = Lineup()
    local a, b
    if lineup then a, b = OutOfPlace(lineup) end
    if not a then
        order.state = lineup and "last" or "can't read the channel list"
        return
    end
    local why = CantMove(t)
    if why then
        order.state = why
        return
    end
    if not listSince or t - listSince < MOVE_SETTLE then
        order.state = "waiting for the channel list to settle"
        return
    end
    -- Swapping on and on: another addon wants the back too.
    for i = #order.swaps, 1, -1 do
        if t - order.swaps[i] > SWAP_WINDOW then table.remove(order.swaps, i) end
    end
    if #order.swaps >= SWAP_LIMIT then
        order.pausedUntil, order.state = t + MOVE_PAUSE, "paused"
        wipe(order.swaps)
        return
    end
    order.swaps[#order.swaps + 1] = t
    local _, _, sig = ChannelList() -- as it is now, after this second's joins and leaves
    order.swap, order.holdUntil, order.state = { name = a.name, sig = sig, at = t }, t + SWAP_TAKE + SEND_HOLD, "moving"
    if not pcall(SwapFn(), a.n, b.n) then
        order.swap, order.holdUntil, order.gaveUp = nil, nil, "the swap failed"
    end
end

-- For /ck net.
local function OrderStatus(t)
    local st = order.state
    if order.gaveUp or not SwapFn() then
        return ("The kit can't move its channels in your channel list: %s."):format(order.gaveUp or "this game version can't reorder channels")
    elseif st == nil then
        return nil
    elseif st == "last" then
        return "The kit's channels are last in your channel list."
    elseif st == "can't read the channel list" then
        return "Can't read your channel list right now."
    elseif st == "moving" or st == "waiting for the channel list to settle" then
        return "Moving the kit's channel behind your other channels…"
    elseif st == "paused" then
        return ("Couldn't keep the kit's channels behind your other channels; trying again in %d min."):format(
            math.max(1, math.ceil(((order.pausedUntil or t) - t) / 60)))
    end
    return ("A kit channel is in front of your other channels; it moves back once it can (%s)."):format(st)
end

-- Once a second.
local function TickChannels()
    local t = GetTime()
    local _, _, sig = ChannelList()
    if sig ~= listSig then listSig, listSince = sig, t end
    LeaveStrays(t)
    for name, c in pairs(chans) do
        TickChannel(c, t)
        -- A zone channel you've moved on from, left: forget it.
        if c.zone and c.state == "off" and not ChannelNumber(name) then chans[name] = nil end
    end
    TickOrder(t)
end

-- A channel notice: a refusal of one of ours means wait before trying again.
local function OnNotice(text, channel, base)
    if U.Sealed(text) or U.Sealed(channel) or U.Sealed(base) or not REFUSALS[text] then return end
    for name, c in pairs(chans) do
        if base == name or (type(channel) == "string" and channel:find(name, 1, true)) then
            c.joinAt, c.refusedUntil, c.refusals = nil, GetTime() + REFUSED_WAIT, c.refusals + 1
            c.state = "turned away (" .. text .. ")"
        end
    end
end

-- Messages sent and heard per minute on each channel (for /ck net).
local function Roll(c)
    local minute = math.floor(GetTime() / 60)
    if c.minute ~= minute then
        local prev = c.minute == minute - 1
        c.lastSent, c.lastHeard = prev and c.sent or 0, prev and c.heard or 0
        c.minute, c.sent, c.heard = minute, 0, 0
    end
end

function Net.CountTraffic(name, sent)
    local c = chans[name]
    if not c then return end
    Roll(c)
    if sent then c.sent = c.sent + 1 else c.heard = c.heard + 1 end
end

function Net.ChannelStatus()
    local lines, t, names = {}, GetTime(), {}
    if not Enabled() then
        lines[#lines + 1] = "Camp sharing is off."
    elseif not current then
        lines[#lines + 1] = layer and "No zone channel here (an instance, or no zone)."
            or "No zone channel yet: your layer isn't known (look at or target any NPC)."
    else
        lines[#lines + 1] = "This zone's channel: " .. current
    end
    if not chatFiltered then
        lines[#lines + 1] = "Couldn't add the chat filter: Joined / Left Channel lines for the kit's channels may show."
    end
    local place = OrderStatus(t)
    if place then lines[#lines + 1] = place end
    for name in pairs(chans) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local c = chans[name]
        local state = c.state
        if state ~= "in" and c.refusedUntil > t then -- turned away, or dropped
            state = ("%s, trying again in %d min"):format(state, math.max(1, math.ceil((c.refusedUntil - t) / 60)))
        end
        local role = c.lookup and " (finding camps on other layers)"
            or (c.zone and (name == current and " (this zone)" or " (zone you left)")) or ""
        lines[#lines + 1] = ("%s%s: %s%s"):format(name, role, state,
            c.refusals > 0 and (" (turned away %d times this session)"):format(c.refusals) or "")
        Roll(c)
        lines[#lines + 1] = ("  last minute: %d sent, %d heard"):format(c.lastSent or 0, c.lastHeard or 0)
    end
    local gone = {}
    for name in pairs(leaving) do gone[#gone + 1] = name end
    table.sort(gone)
    for _, name in ipairs(gone) do
        lines[#lines + 1] = ("Leaving %s: still there, asking again in %d s"):format(name, math.max(0, math.ceil(leaving[name].at - t)))
    end
    if ns.CampLookup then
        for _, line in ipairs(ns.CampLookup.Status()) do lines[#lines + 1] = line end
    end
    return lines
end

---------------------------------------------------------------------------
-- Zone channels (1.11)
--
-- One channel per faction, continent, layer and zone, e.g. CKH1L618Z1411 for
-- Horde, Kalimdor, layer 618, Durotar. The map only ever shows camps in your
-- zone, on your layer, for your faction, so that's all a channel needs to
-- carry: a few dozen kit users instead of thousands, and nothing to forward
-- between channels.
--
-- Moving on (new zone, new layer) joins the new channel and keeps the old
-- one ZONE_GRACE longer, for camps just over a border and for bouncing
-- between zones; at most two kit channels at once. No channel while your
-- layer isn't known (the kit doesn't send then either).
---------------------------------------------------------------------------

local ZONE_GRACE = 120  -- seconds an old zone's channel is kept
local ZONE_SETTLE = 10  -- seconds in a new zone (off a flight path) before switching
local pending, pendingSince

local function ZoneOf(map)
    return map and ns.CampMap and ns.CampMap.ZoneOf and ns.CampMap.ZoneOf(map) or map
end
Net.ZoneOf = ZoneOf

local function ZoneChannelName()
    if not Enabled() or not layer then return nil end
    local here = Net.Here()
    if not here or here.cont ~= layerContinent then return nil end
    local zone = ZoneOf(here.map)
    local side = UnitFactionGroup and UnitFactionGroup("player")
    side = side == "Horde" and "H" or (side == "Alliance" and "A" or nil)
    if not (zone and side) then return nil end
    return ("CK%s%dL%sZ%d"):format(side, here.cont, layer, zone)
end

local function AddZoneChannel(name)
    if chans[name] then return end
    local c = Net.ManageChannel(name, function()
        return Enabled() and (name == current or (previous[name] or 0) > GetTime())
    end)
    c.zone = true
end

-- Once a second, before the channels tick.
local function TickZone()
    local want = ZoneChannelName()
    if want == current then
        pending = nil
        return
    end
    -- Don't join every zone a flight passes over, or one you clip for a moment.
    if current and want then
        if UnitOnTaxi and UnitOnTaxi("player") then return end
        if want ~= pending then pending, pendingSince = want, GetTime() end
        if GetTime() - pendingSince < ZONE_SETTLE then return end
    end
    pending = nil
    wipe(previous) -- only the zone you just left stays
    if current then previous[current] = GetTime() + ZONE_GRACE end
    current = want
    if want then
        previous[want] = nil
        AddZoneChannel(want)
    end
end

-- Where to send: this zone's channel, or the one you just left while the new
-- one is still joining.
local function SendChannel()
    local id = current and ChannelNumber(current)
    if id then return id, current end
    local best, bestUntil
    for name, untilT in pairs(previous) do
        if untilT > GetTime() and ChannelNumber(name) and (not bestUntil or untilT > bestUntil) then best, bestUntil = name, untilT end
    end
    if best then return ChannelNumber(best), best end
end

-- 1.10's shared channel: leave it once if it's still joined (e.g. a /reload
-- straight after updating).
local leftOld = false
local function LeaveOldChannel()
    if leftOld then return end
    leftOld = true
    if ChannelNumber(OLD_CHANNEL) then Net.LeaveSoon(OLD_CHANNEL) end
end

function Net.ZoneChannel() return current end
local function Faction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return f == "Horde" and "H" or (f == "Alliance" and "A" or "N")
end

local function SendTo(id, name, msg)
    if not id then return false end
    -- Mid-swap the number may already be someone else's (General's): wait.
    if Net.Moving() then return false end
    local send = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    if not send then return false end
    pcall(send, PREFIX, msg, "CHANNEL", id)
    Net.CountTraffic(name, true)
    return true
end

local function Send(msg)
    local id, name = SendChannel()
    SendTo(id, name, msg)
end

-- Send on one of the kit's channels by name (the lookup channel, or a zone
-- channel you're still in). False if you're not in it.
function Net.SendOn(name, msg)
    if not (name and Enabled()) then return false end
    return SendTo(ChannelNumber(name), name, msg)
end

-- F|version|faction|layer|continent|wx|wy|map|mx|my|tier|full|started|spell,spell,...|want,want,...|wantsAt|exact|samples|violet|1 (this kit reads hidden whispers: CampWhisper.lua)
-- wx, wy (and mx, my) are the fire's spot as the sender works it out; exact = they built it.
local function Encode(f, est)
    est = est or f
    return ("F|%d|%s|%s|%d|%.1f|%.1f|%d|%.4f|%.4f|%d|%d|%d|%s|%s|%d|%d|%d|%d|1"):format(VERSION, Faction(), f.layer, f.cont,
        est.wx, est.wy, f.map, f.mx, f.my, f.tier or 0, f.full and 1 or 0, f.started or 0, table.concat(f.spells, ","),
        -- exact: 1 built here, 2 pinned by an announce, 3 found by cooking range (older kits read 2 and 3 as plain estimates)
        table.concat(f.wants or {}, ","), f.wantsAt or 0, est.exact and 1 or (est.cooked and 3 or (est.pinned and 2 or 0)),
        math.min(999, est.n or 1), f.violet and 1 or 0) -- (older kits ignore the last fields)
end

local function Decode(msg, sender)
    local parts = { strsplit("|", msg) }
    if parts[1] ~= "F" or tonumber(parts[2]) ~= VERSION then return nil end
    if parts[3] ~= Faction() then return nil end
    local r = {
        layer = parts[4], cont = tonumber(parts[5]), wx = tonumber(parts[6]), wy = tonumber(parts[7]),
        map = tonumber(parts[8]), mx = tonumber(parts[9]), my = tonumber(parts[10]),
        tier = tonumber(parts[11]) or 0, full = parts[12] == "1", started = tonumber(parts[13]),
        spells = {}, wants = {}, wantsAt = tonumber(parts[16]) or 0, from = sender, last = Now(),
    }
    if not (r.layer and r.layer ~= "" and r.cont and r.wx and r.wy and r.map and r.mx and r.my) then return nil end
    if r.tier < 0 or r.tier > 3 then return nil end
    if r.started == 0 then r.started = nil end
    -- A start time from the future, or older than a fire lasts, isn't believed.
    if r.started and (r.started > r.last + 30 or r.started < r.last - FIRE_LIFE) then r.started = nil end
    for id in (parts[14] or ""):gmatch("%d+") do
        if #r.spells >= 12 then break end
        local spell = tonumber(id)
        if ns.Camp.ObjectBySpell(spell) then r.spells[#r.spells + 1] = spell end
    end
    for id in (parts[15] or ""):gmatch("%d+") do
        if #r.wants >= 11 then break end
        local spell = tonumber(id)
        if ns.Camp.ObjectBySpell(spell) then r.wants[#r.wants + 1] = spell end
    end
    if r.wantsAt > r.last + 30 then r.wantsAt = r.last end -- not from the future
    r.exact = parts[17] == "1"
    r.pinned = parts[17] == "2"
    r.cooked = parts[17] == "3"
    r.n = math.max(1, math.min(999, tonumber(parts[18]) or 1))
    r.violet = parts[19] == "1" or nil
    r.whispers = parts[20] == "1" or nil
    return r
end

local me
local function IsMe(sender)
    if not me then
        local name, realm = UnitFullName("player")
        me = name and (name .. "-" .. (realm or (GetNormalizedRealmName and GetNormalizedRealmName()) or "")) or nil
    end
    return sender == me or (Ambiguate and Ambiguate(sender or "", "none") == UnitName("player"))
end

-- A player's name with their realm, as addon messages give senders
-- ("Name-Realm"): the same for every kit user, so it can be compared and sorted.
function Net.FullName(name)
    if name == nil then
        IsMe("")
        return me
    end
    if type(name) ~= "string" or U.Sealed(name) or name == "" then return nil end
    if not name:find("-", 1, true) then
        local realm = GetNormalizedRealmName and GetNormalizedRealmName()
        if realm and realm ~= "" then name = name .. "-" .. realm end
    end
    return name
end

-- (prefix, text, "CHANNEL", sender, target, zoneChannelID, channel number, channel name, ...)
local function OnMessage(prefix, msg, _, sender, target, _, number, channelName)
    if prefix ~= PREFIX or not Enabled() or IsMe(sender) then return end
    if U.Sealed(msg) or type(msg) ~= "string" then return end
    -- The kit channel it came over, if it can be told.
    local on
    for _, n in ipairs({ target, channelName }) do
        if type(n) == "string" and not U.Sealed(n) and chans[n] then on = n end
    end
    if not on and type(number) == "number" and not U.Sealed(number) then
        for name in pairs(chans) do
            if ChannelNumber(name) == number then on = name break end
        end
    end
    local heardOn = on or current
    if heardOn then Net.CountTraffic(heardOn, false) end
    -- Happy Camper fires passed on by kit users who have it (CampOthers.lua).
    if msg:find("^H|") then
        if ns.CampOthers and ns.CampOthers.OnRelay and type(sender) == "string" and not U.Sealed(sender) then
            ns.CampOthers.OnRelay(msg, sender)
        end
        return
    end
    -- Finding camps on other layers: S (in zone channels), Q and A (in lookup channels).
    local kind = msg:match("^([SQA])|")
    if kind then
        if ns.CampLookup and type(sender) == "string" and not U.Sealed(sender) then
            ns.CampLookup.OnMessage(kind, msg, sender, on)
        end
        return
    end
    local r = Decode(msg, Ambiguate and Ambiguate(sender, "short") or sender)
    if not r or not r.from then return end
    r.fromFull = Net.FullName(sender)
    if r.whispers and ns.CampWhisper then ns.CampWhisper.Learn(r.fromFull, ZoneOf(r.map), r.layer) end
    Merge(r)
    if ns.CampMap then ns.CampMap.Refresh() end
end

---------------------------------------------------------------------------
-- Your camp: tagged with your layer and where you stood when you got there
---------------------------------------------------------------------------

local mine         -- this camp's record, while you're at it
local sentAt = 0
local sendQueued = false
local lastLeft     -- { f = the camp you just left, at = GetTime() }: a quick new one is a swap
local castAt       -- { pos = Here(), at = GetTime() }: your last campfire cast, for the camp it makes
local lastPos      -- the last position sample, to tell standing still from walking
local ME = "\0me" -- your own estimate's key in est (never a player name)

-- Good enough to share: you built it, or you've stood around a while.
local function Settled(f)
    return f.cast ~= nil or f.cook ~= nil or f.pin ~= nil or (f.still or 0) >= 2 or (f.walked or 0) >= 6
end

Net.Settled = Settled

-- Whether a camp's exact spot is known, not worked out.
function Net.Known(f)
    if f.outside then return f.owned and not f.rough end
    return (f.exact or f.cooked or f.pinned or f.cast or f.cook or f.pin or f.litSpot) and true or false
end

-- Where a camp shows, in world yards. A known spot as it is (Happy Camper's,
-- when it's the only one who knows); an estimate only once it has moved
-- ESTIMATE_MOVE yards from where it shows.
local ESTIMATE_MOVE = 15
function Net.Shown(f)
    if not (f.exact or f.cooked or f.pinned or f.cast or f.cook or f.pin) and f.litSpot then return f.litSpot.wx, f.litSpot.wy end
    if Net.Known(f) then return f.wx, f.wy end
    if not f.shownX or math.sqrt((f.wx - f.shownX) ^ 2 + (f.wy - f.shownY) ^ 2) >= ESTIMATE_MOVE then
        f.shownX, f.shownY = f.wx, f.wy
    end
    return f.shownX, f.shownY
end

-- Your own estimate of where your camp's fire is.
local function MyEstimate(f)
    if f.cast then return { wx = f.cast.wx, wy = f.cast.wy, n = 20, exact = true } end
    if f.cook then return { wx = f.cook.sx / f.cook.n, wy = f.cook.sy / f.cook.n, n = 20, cooked = true } end
    if f.pin then return { wx = f.pin.wx, wy = f.pin.wy, n = 20, pinned = true } end
    if (f.still or 0) > 0 then return { wx = f.sx / f.still, wy = f.sy / f.still, n = f.still } end
    return { wx = f.ax / f.walked, wy = f.ay / f.walked, n = 1 }
end

-- Keeping the channel quiet: busy channels turn players away. Everyone at a
-- camp used to speak every minute and after every change, so a camp of 30
-- kit users sent 30 messages a minute, and 30 more each time an object went
-- down. Now:
--   * a change is told after a random few seconds, and not at all if someone
--     else at the camp has already said the same (Net.HeardAtMine);
--   * the heartbeat is skipped when QUIET_AFTER others at the camp have
--     spoken within a heartbeat, unless your word is the one fixing its spot;
--   * a new spot you know (built, cooking range, announced) always goes out.
-- Estimates others sent stay with the camp until they report another, so a
-- quiet kit user's earlier estimate still counts.

local changeAt = 0  -- GetTime() of the last change at your camp still to tell

-- Others at your camp who've spoken lately, and whether they said everything
-- you'd say about what's there.
local function SameSpells(a, b)
    if #a ~= #b then return false end
    local seen = {}
    for _, s in ipairs(a) do seen[s] = true end
    for _, s in ipairs(b) do if not seen[s] then return false end end
    return true
end

function Net.HeardAtMine(f, r)
    local t = GetTime()
    f.heard = f.heard or {}
    f.heard[r.from] = t
    if (r.tier or 0) >= (f.tier or 0) and SameSpells(r.spells, f.spells) and (r.wantsAt or 0) >= (f.wantsAt or 0)
        and (r.violet or not f.violet) then
        f.echoAt = t
    end
end

local function OthersHeard(f)
    local n, t = 0, GetTime()
    for _, at in pairs(f.heard or {}) do
        if t - at <= HEARTBEAT then n = n + 1 end
    end
    return n
end

-- Your word is the one fixing the camp's spot.
local function MySpotCounts(f)
    local e = f.est[ME]
    return e and (e.exact or e.cooked or e.pinned) and true or false
end

local nextBeat = HEARTBEAT + math.random(0, HEARTBEAT_JITTER)

-- why: "spot" (always), "change", "settled" or "heartbeat".
local function SendMine(why)
    if why == "change" then sendQueued = false end
    if not (mine and Enabled() and layer and Settled(mine)) then return end
    if why == "change" and (mine.echoAt or 0) >= changeAt then return end -- someone else said it
    if why == "heartbeat" or why == "settled" then
        nextBeat = HEARTBEAT + math.random(0, HEARTBEAT_JITTER)
        if OthersHeard(mine) >= QUIET_AFTER and not MySpotCounts(mine) then
            sentAt = GetTime()
            return
        end
    end
    sentAt = GetTime()
    Send(Encode(mine, mine.est[ME]))
end
local function SendSpot() SendMine("spot") end

-- A position sample while you're at your camp.
local function Sample(here)
    if not (mine and here and here.cont == mine.cont) then return end
    mine.ax, mine.ay, mine.walked = mine.ax + here.wx, mine.ay + here.wy, mine.walked + 1
    if lastPos and Dist(here, lastPos) < 1.5 then
        mine.sx, mine.sy, mine.still = mine.sx + here.wx, mine.sy + here.wy, mine.still + 1
    end
    lastPos = here
    mine.est[ME] = MyEstimate(mine)
    SetCentre(mine)
    if Settled(mine) then Fold(mine) end
end

---------------------------------------------------------------------------
-- Finding the fire by cooking range
---------------------------------------------------------------------------

local COOK_SPREAD = 35 -- yards: readings further apart than this are two cooking sources (range is about 15)
local COOK_SOURCE = 20 -- yards: a remembered cooking source covers this far
local COOK_FORGET = 30 -- yards: a fire known this close accounts for the reading
local otherCooking = {} -- this session: spots with a cooking source but no Campfire Nearby (town fires and so on)

-- A recipe that needs a cooking fire: its requirement reads true in range of
-- one. (IsNearProfessionSpellFocus reads false at a camp's fire on Forever.)
local FIRE_RECIPE = 20626
local function NearCooking()
    local check = C_TradeSkillUI and C_TradeSkillUI.GetRecipeRequirements
    if not check then return false end
    local ok, reqs = pcall(check, FIRE_RECIPE)
    local req = ok and type(reqs) == "table" and reqs[1]
    return req and not U.Sealed(req.met) and req.met == true or false
end

-- Once a second, out of combat. Next to a cooking source: with Campfire Nearby
-- it's taken to be your camp's fire, unless it's a source already known or
-- another fire's; without it, it's a source to ignore from now on.
function Net.CheckCooking()
    if InCombatLockdown and InCombatLockdown() then return end
    if not NearCooking() then return end
    local here = Net.Here()
    if not here then return end
    if not (ns.AtCamp and ns.AtCamp()) then
        for _, s in ipairs(otherCooking) do
            if s.cont == here.cont and Dist(s, here) <= COOK_SOURCE then return end
        end
        if #otherCooking < 50 then otherCooking[#otherCooking + 1] = here end
        return
    end
    if not mine or mine.cast or mine.cookMixed then return end
    for _, s in ipairs(otherCooking) do
        if s.cont == here.cont and Dist(s, here) <= COOK_SOURCE then return end
    end
    for _, f in ipairs(Net.fires) do
        if f ~= mine and f.cont == here.cont and (f.exact or f.cooked) and Dist(f, here) <= COOK_FORGET then return end
    end
    local cook = mine.cook
    if cook and math.sqrt((here.wx - cook.sx / cook.n) ^ 2 + (here.wy - cook.sy / cook.n) ^ 2) > COOK_SPREAD then
        -- Two sources here: this can't tell which is the fire, so it's a ring again.
        mine.cook, mine.cookMixed = nil, true
    elseif cook then
        cook.sx, cook.sy, cook.n = cook.sx + here.wx, cook.sy + here.wy, cook.n + 1
    else
        mine.cook = { sx = here.wx, sy = here.wy, n = 1 }
    end
    local first = cook == nil or mine.cook == nil
    mine.est[ME] = MyEstimate(mine)
    SetCentre(mine)
    Fold(mine)
    if first then
        if C_Timer then C_Timer.After(0, SendSpot) else SendSpot() end
        if ns.CampMap then ns.CampMap.Refresh() end
    end
end

-- You got to a camp: a record of your own (merged with others' once its spot settles).
local function Arrive()
    local here = Net.Here()
    if not here then return end
    -- Back in range of the camp you just left: the same camp, not a new one.
    -- (Campfire Nearby comes and goes on the edge of its range. It's a new
    -- aura each time, so only where you are can tell. Another fire's aura
    -- would start further than its range from a spot you stood at.)
    local left = lastLeft
    if left and not (castAt and GetTime() - castAt.at <= 20) and GetTime() - left.at <= REJOIN
        and left.f.cont == here.cont and Net.Alive(left.f) and Dist(here, left.f) <= RANGE then
        for _, f in ipairs(Net.fires) do
            if f == left.f then
                mine = f
                mine.mine, mine.yours = true, nil
                lastLeft, lastPos = nil, nil
                Sample(here)
                return
            end
        end
    end
    mine = NewRecord({ layer = layer or "?", cont = here.cont, map = here.map, wx = here.wx, wy = here.wy,
        mx = here.mx, my = here.my, first = Now(), last = Now(), mine = true, wantsAt = 0,
        ax = 0, ay = 0, walked = 0, sx = 0, sy = 0, still = 0 })
    if castAt and GetTime() - castAt.at <= 20 and Dist(castAt.pos, here) <= RANGE + 10 then
        mine.cast = castAt.pos
    end
    castAt, lastPos = nil, nil
    Net.fires[#Net.fires + 1] = mine
    -- Left one fire's range and got another's at once: two different fires.
    if lastLeft and GetTime() - lastLeft.at <= SWAP then MarkDistinct(mine, lastLeft.f) end
    lastLeft = nil
    Sample(here)
end

-- Whether your camp's fire is known to be purple (Camp.IsViolet).
function Net.MineViolet() return mine and mine.violet end

-- You left your camp (or walked out of its fire's range into another's).
-- It stays on the map until it burns out, still marked as yours (so it never
-- glows at you for what it's asking for).
function Net.Leave()
    if mine then
        mine.mine, mine.yours = nil, true
        lastLeft = { f = mine, at = GetTime() }
        mine = nil
    end
    if ns.CampMap then ns.CampMap.Refresh() end
end

-- You built a campfire. Returns false if it's a different fire from the one
-- you're at (you keep the first fire's aura while inside its range), so the
-- camp you're at isn't changed by it.
function Net.FireBuilt(tier)
    local here = Net.Here()
    if not here then return true end
    if mine and Settled(mine) and here.cont == mine.cont and Dist(here, mine) > SAME_FIRE then
        local f = NewRecord({ layer = mine.layer, cont = here.cont, map = here.map, wx = here.wx, wy = here.wy,
            mx = here.mx, my = here.my, tier = tier, started = Now(), first = Now(), last = Now(), yours = true,
            wantsAt = 0 })
        f.est[ME] = { wx = here.wx, wy = here.wy, n = 20, exact = true }
        Net.fires[#Net.fires + 1] = f
        MarkDistinct(f, mine)
        SetCentre(f)
        if Enabled() and layer and f.layer ~= "?" then Send(Encode(f, f.est[ME])) end
        if ns.CampMap then ns.CampMap.Refresh() end
        return false
    end
    if mine then
        mine.cast = here
        Sample(here)
    else
        castAt = { pos = here, at = GetTime() }
    end
    return true
end

-- You're standing clearly nearer another fire than the one whose buff you
-- hold (it sticks until you leave its range): a camp object you mouse over
-- is more likely that fire's, so don't credit it to yours. Near your own
-- fire everything counts, even with another fire close by. Until your
-- fire's spot is known (built, or you've stood still at it), nothing is held back.
local CLEARLY_NEARER = 15 -- yards
function Net.Ambiguous()
    if not (mine and (mine.cast or mine.cook or mine.pin or (mine.still or 0) > 0)) then return false end
    local here = Net.Here()
    if not here then return false end
    local dMine = Dist(here, mine)
    for _, f in ipairs(Net.fires) do
        if f ~= mine and f.cont == here.cont and (f.yours or f.layer == mine.layer) and Net.Alive(f) then
            local d = Dist(here, f)
            if d <= RANGE and d + CLEARLY_NEARER < dMine then return true end
        end
    end
    return false
end

-- Something about your camp changed (or you got there, or left).
function Net.CampChanged()
    local Camp = ns.Camp
    if not (Camp and ns.AtCamp) then return end
    if not ns.AtCamp() then
        if mine then Net.Leave() end
        return
    end
    if not mine then Arrive() end
    if not mine then return end
    if layer and mine.layer == "?" then
        mine.layer = layer
        Fold(mine)
    end
    local s = Camp.Snapshot()
    mine.tier, mine.full, mine.spells, mine.last = s.tier, s.full, s.spells, Now()
    mine.violet = mine.violet or s.violet
    if (s.wantsAt or 0) >= (mine.wantsAt or 0) then mine.wants, mine.wantsAt = s.wants, s.wantsAt end
    if s.started and (not mine.started or s.started < mine.started) then mine.started = s.started end
    mine.from = UnitName("player")
    if ns.CampMap then ns.CampMap.Refresh() end
    -- Tell the others shortly (a few changes in a row go as one message),
    -- unless someone else at the camp says it first.
    changeAt = GetTime()
    if not sendQueued and C_Timer then
        sendQueued = true
        C_Timer.After(CHANGE_DELAY + math.random() * CHANGE_JITTER, function() SendMine("change") end)
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local ev = CreateFrame("Frame")
local heartbeat, cookTick = 0, 0

local function moduleEnabled()
    return not ns.kit or ns.kit.IsEnabled == nil or ns.kit:IsEnabled()
end

ev:SetScript("OnEvent", function(_, event, ...)
    if event ~= "PLAYER_LOGIN" and not moduleEnabled() then return end
    if event == "PLAYER_LOGIN" then
        AddChatFilter()
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
        for _, e in ipairs({ "CHAT_MSG_ADDON", "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED",
            "UPDATE_MOUSEOVER_UNIT", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_JOINED",
            "GROUP_LEFT", "CHANNEL_UI_UPDATE", "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER" }) do
            pcall(ev.RegisterEvent, ev, e)
        end
        -- Channels are joined from OnUpdate (TickChannels), once it's safe.
    elseif event == "CHAT_MSG_ADDON" then
        OnMessage(...)
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        SeeUnit((...))
    elseif event == "PLAYER_TARGET_CHANGED" then
        SeeUnit("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        SeeUnit("mouseover")
    elseif event == "CHANNEL_UI_UPDATE" then
        for name, c in pairs(chans) do
            if c.ours and ChannelNumber(name) then HideFromChat(name, true) end
        end
    elseif event == "CHAT_MSG_CHANNEL_NOTICE" or event == "CHAT_MSG_CHANNEL_NOTICE_USER" then
        -- text, ..., channel string (4th), ..., channel base name (9th)
        local text, _, _, channel, _, _, _, _, base = ...
        OnNotice(text, channel, base)
    elseif event == "PLAYER_ENTERING_WORLD" or event == "GROUP_JOINED" or event == "GROUP_LEFT" then
        -- A loading screen or a group change can put you on another layer.
        ForgetLayer()
        -- After a loading screen, wait for General and Trade afresh: a wait
        -- left over from earlier must not let a join in ahead of them.
        if event == "PLAYER_ENTERING_WORLD" then worldWaitFrom = nil end
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        if Continent() ~= layerContinent then ForgetLayer() end
    end
end)
ev:RegisterEvent("PLAYER_LOGIN")

-- While you're at a camp, say so now and then (so others joining the layer
-- see it, and know it's still burning).
ev:SetScript("OnUpdate", function(_, elapsed)
    if not moduleEnabled() then return end
    cookTick = cookTick + elapsed
    if cookTick >= 1 then
        cookTick = 0
        LeaveOldChannel()
        TickZone()
        if ns.CampLookup then ns.CampLookup.Tick() end -- before the channels: it decides whether its channel is wanted
        TickChannels()
        Net.CheckCooking()
    end
    heartbeat = heartbeat + elapsed
    if heartbeat < SAMPLE then return end
    heartbeat = 0
    if not mine then return end
    local wasSettled = Settled(mine)
    Sample(Net.Here())
    if ns.CampMap then ns.CampMap.Refresh() end
    -- Just settled: say so now. Otherwise now and then.
    if Settled(mine) and not wasSettled then
        mine.last = Now()
        SendMine("settled")
    elseif GetTime() - sentAt >= nextBeat then
        mine.last = Now()
        SendMine("heartbeat")
    end
end)

-- Announcing pins the camp: the announce's map pin becomes THE spot for the
-- fire, for you and every kit user, and the tent pin stops following people
-- around it. A spot already fixed (built, or someone's earlier announce) is
-- kept, so everyone's link points at the same place; otherwise it's where
-- you're standing. Returns the map and spot for the chat link, or nil.
function Net.PinSpot()
    if not mine then return nil end
    if not (mine.cast or mine.cook or mine.pin or mine.exact or mine.cooked or mine.pinned) then
        local here = Net.Here()
        if not (here and here.cont == mine.cont) then return nil end
        mine.pin = { wx = here.wx, wy = here.wy }
        mine.map = here.map -- the map you're on now, for the link
        mine.est[ME] = MyEstimate(mine)
        SetCentre(mine)
        Fold(mine)
        if C_Timer then C_Timer.After(0, SendSpot) else SendSpot() end
        if ns.CampMap then ns.CampMap.Refresh() end
    end
    if not (mine.map and mine.mx and mine.my) then return nil end
    return mine.map, mine.mx, mine.my
end

-- General chat's number, found without its (localized) name and wherever the
-- player has moved it: the built-in channel with zone channel ID 1, else the
-- lowest-numbered built-in world channel, else /1. Never the kit's own channel.
function Net.GeneralChannel()
    local own = SendChannel()
    local lowest
    if GetNumDisplayChannels and GetChannelDisplayInfo then
        for i = 1, GetNumDisplayChannels() or 0 do
            local ok, name, header, _, number, _, _, category = pcall(GetChannelDisplayInfo, i)
            if ok and not header and number and number ~= own and category == "CHANNEL_CATEGORY_WORLD" then
                local info = C_ChatInfo and C_ChatInfo.GetChannelInfoFromIdentifier
                    and select(2, pcall(C_ChatInfo.GetChannelInfoFromIdentifier, name))
                if type(info) == "table" and info.zoneChannelID == 1 then return number end
                if not lowest or number < lowest then lowest = number end
            end
        end
    end
    if lowest then return lowest end
    local id = GetChannelName and GetChannelName(1)
    if id and id ~= 0 and id ~= own then return 1 end
    return nil
end

-- The share setting changed.
function Net.Apply()
    if current then Net.RetryChannel(current) end
    TickZone()
    TickChannels()
    if ns.CampMap then ns.CampMap.Refresh() end
end
