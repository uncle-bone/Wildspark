local addonName, ns = ...

---------------------------------------------------------------------------
-- Finding camps on other layers (1.12).
--
-- Since 1.14 this asks by hidden whisper first (CampWhisper.lua), which needs
-- no channel. The lookup channel below is the backup: a searcher joins it
-- only when a Search has found nothing that way. Its speakers stay in it as
-- before, for those times and for searchers on older kits.
--
-- A zone channel (CampNet.lua) only carries its own layer's camps, so a camp
-- with a Loom on another layer can't be seen. Putting every layer back on
-- one channel would crowd it the way CampingKitNet was crowded. Instead each
-- zone has a small lookup channel, e.g. CKH1D1411 (Horde, Kalimdor, Durotar,
-- with no layer), and only two kinds of player are in it:
--   * speakers: at most MAX_SPEAKERS kit users per layer of the zone. They
--     already know their layer's camps from its zone channel, and answer
--     for them;
--   * searchers: whoever is looking for a camp with some object right now
--     (CampSearch.lua), from when they start until shortly after they stop.
-- Nothing goes over it unless someone is looking. A search is one question
--   Q|1|layer|spell,spell,...
-- and one answer per matching camp, from a speaker on that camp's layer:
--   A|1|layer|continent|wx|wy|map|mx|my|tier|spell,...|endsAt|spot|contact|violet|source
-- (spot 1: the fire's exact spot is known; contact: who to whisper for an
-- invite, a kit user at the camp or the speaker; source h: a Happy Camper
-- fire, which reached the speaker through a kit user who has Happy Camper). A layer's speakers answer
-- in turn by name, a second and a half apart, and the second stays quiet
-- about a camp the first has already answered for.
-- Speakers on the searcher's own layer don't answer: those camps are on the
-- searcher's map already.
--
-- Choosing speakers, in the layer's zone channel:
--   * a speaker says S|1|1 every SPEAK_BEAT seconds or so;
--   * a kit user who has been in the zone channel SETTLE seconds (long
--     enough to have heard every speaker's beat) and hears fewer than
--     MAX_SPEAKERS waits a random CLAIM_MIN to CLAIM_MAX seconds; if there
--     are still too few, it says S|1|1 and joins the lookup channel;
--   * more than MAX_SPEAKERS at once: the ones with the lowest names stay.
--     The server stamps every sender's name, so nobody can push in with a
--     made-up time. The others say S|1|0 and leave;
--   * a speaker keeps the job until it leaves the zone or the layer, turns
--     the setting off, or the lookup channel turns it away, and says S|1|0.
-- A /reload doesn't hand the job on: a speaker still in the lookup channel
-- afterwards just carries on.
-- Kits before 1.12 read only F messages and ignore S, Q and A.
---------------------------------------------------------------------------

local Core = ns.Core
local U = Core.U

local L = {}
ns.CampLookup = L

local VERSION = 1
local MAX_SPEAKERS = 2
local SPEAK_BEAT = 120        -- seconds between a speaker's S|1|1 ...
local SPEAK_JITTER = 15       -- ... give or take
local SPEAKER_GONE = 180      -- a speaker not heard this long has gone
local SETTLE = 150            -- seconds in a zone channel before claiming: every speaker's beat heard by then
local CLAIM_MIN, CLAIM_MAX = 5, 40
local ANSWER_MIN, ANSWER_MAX = 0.5, 4 -- seconds before answering: the first speaker by name ...
local ANSWER_STEP = 1.5       -- ... then each next one this much later ...
local ANSWER_SPREAD = 1       -- ... plus up to this
local ANSWER_AGAIN = 10       -- seconds: a searcher asking again this soon isn't answered again
local ANSWER_CAMPS = 6        -- most camps one speaker answers with, per question
local ECHO = 30               -- seconds an answer heard from another speaker is remembered
local REFUSED_PAUSE = 600     -- seconds without claiming after the lookup channel turned you away
local JOIN_WAIT = 60          -- a speaker not in the lookup channel this long after claiming steps down
local SAME_FIRE = 50          -- yards (as CampNet.lua)
local MAX_SPELLS = 12
local FIRE_LIFE = 600

-- Searching
local ASK_EVERY = 120         -- while searching, ask again this often (camps come and go)
local ASK_SOON = 2            -- after the picks change, ask this soon (a few clicks go as one question)
local ASK_GAP = 10            -- never ask more often than this
local IDLE_STOP = 600         -- a search left alone this long stops
local AFTER_CLOSE = 120       -- seconds a search keeps going after its window closes
local QUIET_AFTER_ASK = 6     -- seconds after asking with nothing heard: "nothing found"
local BACKUP_AFTER = 8        -- seconds after a Search's last whisper with nothing found: try the lookup channel

L.MAX_SPEAKERS = MAX_SPEAKERS

local function Net() return ns.CampNet end

local function Settings()
    local kit = ns.kit
    return kit and kit.db or {}
end

local function Helping() return Settings().campLookupHelp ~= false end
L.Helping = Helping

local function Now() return Net().Now() end

local function Dist(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return math.sqrt(dx * dx + dy * dy)
end

local function Changed()
    if L.onChange then pcall(L.onChange) end
    if ns.CampMap then ns.CampMap.Refresh() end
end

---------------------------------------------------------------------------
-- The lookup channel: this zone's, from your zone channel's name
---------------------------------------------------------------------------

local zoneChan      -- the zone channel all this is for (your zone, layer and faction)
local lookupName    -- its zone's lookup channel
local lookupZone    -- that zone's map ID

-- "CKH1L618Z1411" -> "CKH1D1411", 1411
local function LookupFor(name)
    if type(name) ~= "string" then return nil end
    local side, cont, zone = name:match("^CK([AH])(%d+)L.-Z(%d+)$")
    if not side then return nil end
    return ("CK%s%sD%s"):format(side, cont, zone), tonumber(zone)
end
L.LookupFor = LookupFor

function L.Channel() return lookupName end

-- The zone the lookup is for (your zone, once your layer is known).
function L.Zone()
    if lookupZone then return lookupZone end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not map or U.Sealed(map) then return nil end
    return Net().ZoneOf(map)
end

---------------------------------------------------------------------------
-- Speakers
---------------------------------------------------------------------------

local speakers = {}       -- [Name-Realm] = GetTime() their last S|1|1 in your zone channel
local speaking = false
local beatAt, claimAt
local noClaimUntil = 0
local resumeChecked = false
local resumeUntil = 0     -- after a /reload: how long a speaker waits for its zone channel to count as joined
local speakSince = 0      -- GetTime() you started speaking
local RESUME_WAIT = 20

function L.Speaking() return speaking end

local function Me() return Net().FullName() end

-- Speakers heard lately (not counting you), and their names.
local function Heard(t)
    local names = {}
    for who, at in pairs(speakers) do
        if t - at <= SPEAKER_GONE then names[#names + 1] = who else speakers[who] = nil end
    end
    return #names, names
end

local function NextBeat(t)
    beatAt = t + SPEAK_BEAT + math.random(0, SPEAK_JITTER)
end

local function StartSpeaking(t)
    speaking, claimAt, speakSince = true, nil, t
    Net().SendOn(zoneChan, ("S|%d|1|1"):format(VERSION)) -- (the last 1: reads hidden whispers)
    NextBeat(t)
    Changed()
end

-- on: the zone channel to say so in (the one you're leaving, if you moved).
local function StopSpeaking(on)
    if not speaking then return end
    speaking, beatAt, claimAt = false, nil, nil
    if on then Net().SendOn(on, ("S|%d|0"):format(VERSION)) end
    Changed()
end

-- Could be a speaker right now.
local function CanSpeak(t)
    local N = Net()
    if not (N.Enabled() and Helping() and zoneChan and lookupName) then return false end
    if t < noClaimUntil then return false end
    local c = N.Channel(zoneChan)
    return c and c.state == "in" or false
end

-- Keep only the lowest names when too many are speaking. True if you stay.
local function StillOne(t)
    local n, names = Heard(t)
    if n + 1 <= MAX_SPEAKERS then return true end
    local me = Me()
    if not me then return true end
    names[#names + 1] = me
    table.sort(names)
    for i = 1, MAX_SPEAKERS do
        if names[i] == me then return true end
    end
    return false
end

local function TickSpeaker(t)
    local N = Net()
    -- The lookup channel turned you away, or you can't get in (no free chat
    -- channels, say): let someone else do it.
    local lc = lookupName and N.Channel(lookupName)
    if speaking and (not lc or lc.state ~= "in") and ((lc and lc.refusedUntil > t) or t - speakSince >= JOIN_WAIT) then
        StopSpeaking(zoneChan)
        noClaimUntil = t + REFUSED_PAUSE
        return
    end
    if speaking then
        local can = CanSpeak(t)
        if not can and t < resumeUntil and N.Enabled() and Helping() then
            return -- just reloaded: the zone channel's state is still being worked out
        end
        if not can or not StillOne(t) then
            StopSpeaking(zoneChan)
        elseif t >= beatAt then
            N.SendOn(zoneChan, ("S|%d|1|1"):format(VERSION))
            NextBeat(t)
        end
        return
    end
    local c = zoneChan and N.Channel(zoneChan)
    if not (CanSpeak(t) and c.since and t - c.since >= SETTLE and Heard(t) < MAX_SPEAKERS) then
        claimAt = nil
        return
    end
    if not claimAt then
        claimAt = t + CLAIM_MIN + math.random() * (CLAIM_MAX - CLAIM_MIN)
    elseif t >= claimAt then
        StartSpeaking(t)
    end
end

---------------------------------------------------------------------------
-- Answering (speakers)
---------------------------------------------------------------------------

local answered = {}  -- [searcher] = GetTime() you last answered them
local echoes = {}    -- answers heard from other speakers: { layer, cont, wx, wy, at }

local function Echoed(f, since)
    for _, e in ipairs(echoes) do
        if e.at >= since and e.layer == f.layer and e.cont == f.cont and Dist(e.wx, e.wy, f.wx, f.wy) <= SAME_FIRE then
            return true
        end
    end
    return false
end

-- want nil: any camp.
local function Matches(spells, want)
    if not want then return true end
    for _, s in ipairs(spells or {}) do
        if want[s] then return true end
    end
    return false
end

-- Who a searcher should whisper for an invite: you, at your own camp or one
-- you were at; else a kit user at the camp heard from lately; else you.
local CONTACT_FRESH = 90
local function Contact(f)
    local me = Me() or ""
    if f.mine or f.yours then return me end
    if f.fromFull and f.last and Now() - f.last <= CONTACT_FRESH then return f.fromFull end
    return me
end
L.Contact = Contact

-- The camps on your layer in this zone to answer with (want nil: all of
-- them): kit users' own, then Happy Camper's fires (heard first-hand, or
-- passed on by a kit user who has Happy Camper) unless a kit camp is the
-- same fire. Not chat posts: their layer isn't known.
function L.Gather(want)
    local N, Others, list = Net(), ns.CampOthers, {}
    local layer = N.Layer()
    if not layer then return list end
    local function Fits(f)
        return f.layer == layer and f.cont and f.wx and N.ZoneOf(f.map) == lookupZone and Matches(f.spells, want)
            and not (Others and Others.NoFire(f))
    end
    local kit = N.Camps()
    for _, f in ipairs(kit) do
        if (not f.mine or N.Settled(f)) and Fits(f) then list[#list + 1] = f end
    end
    if Others and Others.camps and Settings().campOthers ~= false then
        for _, f in pairs(Others.camps) do
            if not f.chat and N.Alive(f) and Fits(f) then
                local dup = false
                for _, k in ipairs(kit) do
                    if k.cont == f.cont and k.wx and Dist(k.wx, k.wy, f.wx, f.wy) <= SAME_FIRE then dup = true break end
                end
                if not dup then list[#list + 1] = f end
            end
        end
    end
    return list
end

local function EncodeAnswer(f)
    local N = Net()
    local wx, wy = N.Shown(f)
    local left = N.Left(f)
    local spells = {}
    for i = 1, math.min(MAX_SPELLS, #(f.spells or {})) do spells[i] = f.spells[i] end
    return ("A|%d|%s|%d|%.1f|%.1f|%d|%.4f|%.4f|%d|%s|%d|%d|%s|%d|%s"):format(VERSION, f.layer, f.cont, wx, wy,
        f.map or 0, f.mx or 0, f.my or 0, f.tier or 0, table.concat(spells, ","),
        left and math.floor(Now() + left) or 0, N.Known(f) and 1 or 0, Contact(f), f.violet and 1 or 0,
        f.outside and "h" or "")
end

local function Answer(want, since)
    if not (speaking and lookupName) then return end
    local sent = 0
    for _, f in ipairs(L.Gather(want)) do
        if sent >= ANSWER_CAMPS then break end
        if not Echoed(f, since) and Net().SendOn(lookupName, EncodeAnswer(f)) then sent = sent + 1 end
    end
end

local function OnQuestion(msg, sender)
    if not speaking then return end
    local parts = { strsplit("|", msg) }
    if tonumber(parts[2]) ~= VERSION then return end
    local layer = Net().Layer()
    if not layer or parts[3] == layer then return end -- their own layer's camps are on their map
    local want, n = {}, 0
    for id in (parts[4] or ""):gmatch("%d+") do
        if n >= MAX_SPELLS then break end
        want[tonumber(id)], n = true, n + 1
    end
    if n == 0 then want = nil end -- any camp (1.14; older speakers don't answer this)
    local t = GetTime()
    if answered[sender] and t - answered[sender] < ANSWER_AGAIN then return end
    answered[sender] = t
    -- The layer's speakers take turns by name, a second and a half apart, so
    -- the second hears the first's answers before it would say the same.
    local _, names = Heard(t)
    local me, rank = Me(), 0
    for _, who in ipairs(names) do
        if me and who < me then rank = rank + 1 end
    end
    local wait = math.min(ANSWER_MAX, ANSWER_MIN + rank * ANSWER_STEP + math.random() * ANSWER_SPREAD)
    if C_Timer and C_Timer.After then
        C_Timer.After(wait, function() Answer(want, t) end)
    else
        Answer(want, t)
    end
end

---------------------------------------------------------------------------
-- Searching
---------------------------------------------------------------------------

local picked = {}    -- [spell] = true: what you're looking for (kept between searches this session)
local search         -- { touched, askAt, askedAt, closedAt, stopped, backup, channelAt } while looking
L.results = {}       -- every camp on other layers heard of while you're looking (L.Found: the ones you want)

local function AnyPicked() return next(picked) ~= nil end

function L.Searching() return search ~= nil and not search.stopped end

-- Is this camp one you're looking for? With nothing picked, they all are.
function L.Wanted(f) return not AnyPicked() or Matches(f.spells, picked) end

-- The camps on other layers with something you're looking for.
function L.Found()
    local list = {}
    for _, f in ipairs(L.results) do if L.Wanted(f) then list[#list + 1] = f end end
    return list
end

function L.Picked(spell) return picked[spell] == true end

function L.PickedList()
    local list = {}
    for spell in pairs(picked) do list[#list + 1] = spell end
    table.sort(list)
    return list
end

-- ask: something new to look for, so ask soon (taking something off the
-- list only narrows what's already been heard).
local function Touch(ask)
    local t = GetTime()
    local was = search and not search.stopped
    search = search or {}
    search.touched, search.stopped, search.closedAt = t, nil, nil
    if ask or not was or not search.askAt then
        search.askAt = math.max(t + ASK_SOON, (search.askedAt or -math.huge) + ASK_GAP)
    end
end

function L.SetPicked(spell, on)
    if not spell then return end
    picked[spell] = on and true or nil
    Touch(on)
    Changed()
end

function L.ClearPicked()
    wipe(picked)
    Touch()
    Changed()
end

-- Search clicked: everyone in the zone (CampWhisper.lua).
function L.Search()
    Touch()
    if not ns.CampWhisper.Search() then return false end
    search.clicked, search.askAt = GetTime(), GetTime() + ASK_EVERY
    ns.CampWhisper.AskKnown()
    search.askedAt = GetTime()
    Changed()
    return true
end

-- The search window opened (or something was picked): look, or keep looking.
function L.Opened()
    Touch()
    Changed()
end

-- The search window closed: keep looking AFTER_CLOSE longer, so its pins
-- stay on the map while you check them or whisper someone.
function L.Closed()
    if search and not search.stopped then search.closedAt = GetTime() end
end

function L.Stop()
    if search then search.stopped, search.backup, search.clicked = true, nil, nil end
    wipe(L.results)
    Changed()
end

-- When you last asked, and whether the search stopped by itself.
function L.SearchInfo()
    if not search then return nil end
    return { askedAt = search.askedAt, stopped = search.stopped, idle = search.idle, closedAt = search.closedAt,
        clicked = search.clicked, backup = search.backup, channelAt = search.channelAt }
end

-- On the lookup channel (the backup).
local function Ask(t)
    local N = Net()
    local list = L.PickedList()
    local msg = ("Q|%d|%s|%s"):format(VERSION, N.Layer() or "?", table.concat(list, ",", 1, math.min(#list, MAX_SPELLS)))
    if N.SendOn(lookupName, msg) then
        search.askedAt, search.channelAt = t, t
        Changed()
    end
end

-- Nothing heard yet since the last question, and it's been a few seconds.
function L.NothingFound()
    return search and search.askedAt and GetTime() - search.askedAt >= QUIET_AFTER_ASK and #L.Found() == 0 or false
end

local PruneResults

local function TickSearch(t)
    if not search or search.stopped then return end
    if search.closedAt and t - search.closedAt >= AFTER_CLOSE then
        L.Stop()
        return
    end
    if t - search.touched >= IDLE_STOP then
        L.Stop()
        search.idle = true
        return
    end
    local before = #L.results
    PruneResults()
    if #L.results ~= before then Changed() end
    if not lookupName then return end
    if t >= search.askAt then
        search.askAt = t + ASK_EVERY
        search.channelAt = nil -- (and on the lookup channel, if you're in it)
        if ns.CampWhisper.AskKnown() > 0 then
            search.askedAt = t
            Changed()
        end
    end
    -- A Search that found nothing: the lookup channel, until you stop looking.
    if search.clicked and not search.backup and t - search.clicked >= BACKUP_AFTER
        and ns.CampWhisper.QuietFor(t) >= BACKUP_AFTER and #L.Found() == 0 then
        search.backup = true
        Changed()
    end
    local c = search.backup and Net().Channel(lookupName)
    if c and c.state == "in" and not search.channelAt then Ask(t) end
end

local function DecodeAnswer(msg, sender)
    local p = { strsplit("|", msg) }
    if tonumber(p[2]) ~= VERSION then return nil end
    local r = {
        layer = p[3], cont = tonumber(p[4]), wx = tonumber(p[5]), wy = tonumber(p[6]),
        map = tonumber(p[7]), mx = tonumber(p[8]), my = tonumber(p[9]), tier = tonumber(p[10]) or 0,
        spells = {}, endsAt = tonumber(p[12]) or 0, spot = p[13] == "1", contact = p[14],
        violet = p[15] == "1" or nil, viaHC = p[16] == "h" or nil,
    }
    for id in (p[11] or ""):gmatch("%d+") do r.spells[#r.spells + 1] = tonumber(id) end
    return r
end

-- A camp someone answered with, checked before it's believed. nil if it can't be right.
local function Checked(r, sender)
    if not (r.layer and r.layer ~= "" and r.layer ~= "?" and r.cont and r.wx and r.wy and r.map) then return nil end
    if r.tier < 0 or r.tier > 3 then return nil end
    if Net().ZoneOf(r.map) ~= lookupZone then return nil end
    local spells = {}
    for _, spell in ipairs(r.spells) do
        if #spells >= MAX_SPELLS then break end
        if ns.Camp.ObjectBySpell(spell) then spells[#spells + 1] = spell end
    end
    r.spells = spells
    -- Who to whisper: a plain name, else whoever answered.
    if type(r.contact) ~= "string" or r.contact == "" or #r.contact > 64 or r.contact:find("[%c|,;]") then -- (names can hold a space here)
        r.contact = sender
    end
    local now = Now()
    if r.endsAt ~= 0 then
        if r.endsAt < now then return nil end                 -- burnt out
        if r.endsAt > now + FIRE_LIFE + 30 then r.endsAt = 0 end -- not believed
    end
    return r
end

-- A camp on another layer answered: add it, or update the one already there.
local function AddResult(r)
    local now = Now()
    local short = Ambiguate and Ambiguate(r.contact, "none") or r.contact
    for _, f in ipairs(L.results) do
        if f.layer == r.layer and f.cont == r.cont and Dist(f.wx, f.wy, r.wx, r.wy) <= SAME_FIRE then
            if #r.spells >= #f.spells then f.spells = r.spells end
            f.tier = math.max(f.tier or 0, r.tier)
            f.contact, f.from, f.last = r.contact, short, now
            f.violet = f.violet or r.violet
            f.viaHC = r.viaHC
            if r.spot or not f.exact then
                f.wx, f.wy, f.map, f.mx, f.my, f.exact = r.wx, r.wy, r.map, r.mx, r.my, r.spot or nil
                f.shownX, f.shownY = nil, nil
            end
            if r.endsAt ~= 0 then f.started, f.noLeft = r.endsAt - FIRE_LIFE, nil end
            return f
        end
    end
    local f = {
        lookup = true, layer = r.layer, cont = r.cont, wx = r.wx, wy = r.wy, map = r.map, mx = r.mx, my = r.my,
        tier = r.tier, spells = r.spells, wants = {}, first = now, last = now, from = short, contact = r.contact,
        exact = r.spot or nil, violet = r.violet, viaHC = r.viaHC,
        started = r.endsAt ~= 0 and r.endsAt - FIRE_LIFE or nil, noLeft = r.endsAt == 0 or nil,
    }
    L.results[#L.results + 1] = f
    return f
end

-- A camp from a hidden whisper (CampWhisper.lua).
function L.Take(r, sender)
    r = Checked(r, sender)
    if r and L.Searching() and r.layer ~= Net().Layer() then AddResult(r) end
end

local function OnAnswer(msg, sender)
    local r = DecodeAnswer(msg, sender)
    r = r and Checked(r, sender)
    if not r then return end
    -- Speakers: another one has answered for this camp.
    if speaking then
        local t = GetTime()
        for i = #echoes, 1, -1 do
            if t - echoes[i].at > ECHO then table.remove(echoes, i) end
        end
        echoes[#echoes + 1] = { layer = r.layer, cont = r.cont, wx = r.wx, wy = r.wy, at = t }
    end
    -- Searchers: what you're looking for (others' questions get answers you hear too).
    if L.Searching() and r.layer ~= Net().Layer() then
        AddResult(r)
        Changed()
    end
end

-- Results that have burnt out, or are on your layer now and on your map.
function PruneResults()
    local N = Net()
    local layer = N.Layer()
    local now = Now()
    for i = #L.results, 1, -1 do
        local f = L.results[i]
        local gone = not N.Alive(f, now)
        if not gone and layer and f.layer == layer then
            -- You've moved to its layer: once the zone channel has it, the
            -- kit's own pin takes over.
            for _, k in ipairs(N.Camps()) do
                if k.layer == layer and k.cont == f.cont and k.wx and Dist(k.wx, k.wy, f.wx, f.wy) <= SAME_FIRE then
                    gone = true
                    break
                end
            end
        end
        if gone then table.remove(L.results, i) end
    end
end

-- Adds the results to the camps the maps show, while you're looking (faded:
-- on another layer).
function L.AddVisible(list)
    if not L.Searching() then return end
    PruneResults()
    local layer = Net().Layer()
    for _, f in ipairs(L.Found()) do
        f.hereNow = (layer and f.layer == layer) or nil
        f.faded = not f.hereNow or nil
        list[#list + 1] = f
    end
end

-- Camps you can already see (your layer) with something you're looking for (any, with nothing picked).
function L.OnYourLayer()
    local N = Net()
    local layer = N.Layer()
    local list = {}
    if not layer then return list end
    for _, f in ipairs(N.Visible()) do
        if not f.lookup and not f.mine and f.layer == layer and L.Wanted(f)
            and N.ZoneOf(f.map) == lookupZone then
            list[#list + 1] = f
        end
    end
    return list
end

---------------------------------------------------------------------------
-- Messages (CampNet.lua hands these over)
---------------------------------------------------------------------------

-- kind: "S", "Q" or "A"; on: the kit channel it came over, if known.
function L.OnMessage(kind, msg, sender, on)
    local full = Net().FullName(sender)
    if not full then return end
    if kind == "S" then
        if on and on ~= zoneChan then return end -- another zone's (one you just left)
        local v, flag = msg:match("^S|(%d+)|([01])")
        if tonumber(v) ~= VERSION then return end
        speakers[full] = flag == "1" and GetTime() or nil
        if msg:find("^S|%d+|1|1") and Net().Layer() then ns.CampWhisper.Learn(full, lookupZone, Net().Layer()) end
        return
    end
    if on and on ~= lookupName then return end
    if kind == "Q" then
        OnQuestion(msg, full)
    elseif kind == "A" then
        OnAnswer(msg, full)
    end
end

---------------------------------------------------------------------------
-- Once a second (CampNet.lua), after the zone channel is settled and before
-- the channels are joined or left.
---------------------------------------------------------------------------

local function Want(name)
    return function()
        return Net().Enabled() and name == lookupName and (speaking or (L.Searching() and search.backup) or false)
    end
end

function L.Tick()
    local N = Net()
    local t = GetTime()
    local zc = N.ZoneChannel()
    if zc ~= zoneChan then
        -- A new zone or layer: any job you had was for the old one.
        StopSpeaking(zoneChan)
        local oldLookup = lookupName
        zoneChan = zc
        wipe(speakers)
        claimAt = nil
        lookupName, lookupZone = LookupFor(zc)
        if lookupName ~= oldLookup then
            wipe(echoes)
            wipe(answered)
            -- Another zone: the results were for the old one. Ask again on the new one.
            wipe(L.results)
            ns.CampWhisper.Forget()
            if search and not search.stopped then search.askAt, search.clicked, search.backup, search.channelAt = t + ASK_SOON, nil, nil, nil end
            Changed()
        end
    end
    -- After a /reload: still in the lookup channel means you were a speaker (or
    -- looking). Carry on speaking rather than leave and leave the layer short.
    if not resumeChecked and lookupName then
        resumeChecked = true
        if N.ChannelNumber(lookupName) and N.Enabled() and Helping() then
            speaking, claimAt, speakSince = true, nil, t
            beatAt = t -- say so as soon as the zone channel counts as joined
            resumeUntil = t + RESUME_WAIT
        end
    end
    if lookupName and (speaking or (L.Searching() and search.backup)) and not N.Channel(lookupName) then
        local c = N.ManageChannel(lookupName, Want(lookupName))
        c.zone, c.lookup = true, true -- forgotten once left (CampNet.lua)
    end
    TickSpeaker(t)
    TickSearch(t)
    ns.CampWhisper.Tick(t)
    ns.CampJoin.Tick(t)
end

---------------------------------------------------------------------------
-- /ck net
---------------------------------------------------------------------------

function L.Status()
    local lines, t = ns.CampWhisper.Status(), GetTime()
    local N = Net()
    if not lookupName then
        lines[#lines + 1] = "Other layers: no lookup channel until your zone's channel is known."
        return lines
    end
    local c = N.Channel(lookupName)
    lines[#lines + 1] = ("Other layers: lookup channel %s, %s"):format(lookupName,
        c and c.state or "not joined (not speaking or looking)")
    local n, names = Heard(t)
    table.sort(names)
    if speaking then
        lines[#lines + 1] = ("  You're one of this layer's speakers%s."):format(n > 0 and (" with " .. table.concat(names, ", ")) or "")
    elseif not Helping() then
        lines[#lines + 1] = "  You don't speak for this layer (turned off in settings)."
    elseif t < noClaimUntil then
        lines[#lines + 1] = ("  Not speaking: the lookup channel turned you away; trying again in %d min."):format(math.ceil((noClaimUntil - t) / 60))
    else
        lines[#lines + 1] = ("  Speakers for this layer: %s%s"):format(n > 0 and table.concat(names, ", ") or "none heard",
            claimAt and (" (you'll offer in %d s)"):format(math.max(0, math.ceil(claimAt - t))) or "")
    end
    if L.Searching() then
        lines[#lines + 1] = ("  Looking for %d object(s), %d camp(s) found on other layers%s."):format(#L.PickedList(), #L.Found(),
            search.backup and " (the lookup channel too: whispers found nothing)" or "")
    end
    return lines
end
