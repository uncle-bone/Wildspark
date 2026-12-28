local addonName, ns = ...

---------------------------------------------------------------------------
-- Finding camps by hidden whisper (1.14).
--
-- An addon message sent as a whisper needs no chat channel, reaches a player
-- on any layer, and shows nothing to either side (a player without the kit
-- never knows). So looking for camps (CampLookup.lua, CampSearch.lua) asks
-- players directly:
--   * the kit users it already knows of in your zone (the book, below), two
--     a layer, when Find a camp opens and every couple of minutes after;
--   * on a click of Search, whoever a /who for your zone lists. The game
--     only lets a /who go out on a real click, and lists 50 at most. When a
--     zone has more, each click after the first takes the next level range.
-- A kit user answers with the camps on their layer, several to a message,
-- and with kit users they know of on layers you may not have reached, who
-- are asked in turn. The lookup channel is only used when all that finds
-- nothing (CampLookup.lua).
--
-- Messages (prefix PREFIX, whispers only; the rest of the kit's messages
-- keep theirs, so a search never eats into the game's allowance for those):
--   Q|1|zone|layer|spell,spell,...       what camps are there? No spells: any.
--   A|1|zone|layer|camp;camp;...         the camps on my layer (none: empty).
--        camp: cont,wx,wy,map,tier,spell.spell,endsAt,spot,contact,violet,source
--        contact empty: ask me. layer "-": I'm not in that zone any more.
--   N|1|zone|layer:name;layer:name;...   other kit users in that zone
--   J|1|layer|mx|my|spell                can you invite me? (CampJoin.lua)
--   R|1|code                             the answer to that
--
-- Only answers from players asked in the last ANSWER_WAIT seconds are read,
-- and nobody's word changes the camps on your own layer.
---------------------------------------------------------------------------

local Core = ns.Core
local U = Core.U

local W = {}
ns.CampWhisper = W

local PREFIX = "CampingKitW"
local VERSION = 1
local BURST = 8              -- whispers a second at most (the game holds back more)
local QUEUE_MAX = 150
local ANSWER_WAIT = 60       -- seconds an answer to your question is read
local ANSWER_AGAIN = 10      -- a player asking again this soon isn't answered again
local ANSWERS_A_MINUTE = 20  -- players answered in a minute, at most
local ANSWER_CAMPS = 12      -- camps in one answer, at most
local NAMES = 8              -- names passed on, and taken, in one answer
local NAMES_FRESH = 1800     -- passed on only if heard this lately
local PER_LAYER, ASK_KNOWN = 2, 8 -- known kit users asked in a round: a layer, in all
local BOOK_KEEP = 3 * 86400  -- seconds a kit user is remembered
local BOOK_MAX = 100
local NOT_A_USER = 300       -- a player who didn't answer isn't asked by Search again this soon
local WHO_WAIT = 6           -- seconds for the /who to come back
local WHO_GAP = 6            -- seconds between two
local WHO_FULL = 50          -- the most a /who lists
local GONE_FOR = 15          -- seconds "No player named" may follow a whisper of the kit's
local MAX_BYTES = 250
local MAX_SPELLS = 12
local BANDS = { { 1, 19 }, { 20, 29 }, { 30, 39 }, { 40, 49 }, { 50, 59 }, { 60, 60 } }

local function Net() return ns.CampNet end
local function Look() return ns.CampLookup end
local function Text(v) return type(v) == "string" and not U.Sealed(v) and v or nil end

-- A player's name without the realm: /who and addon messages don't write
-- the realm the same way. Only for telling whether two names are one player;
-- whispers go to the name as the game gave it.
local function Base(name) return (name:match("^([^%-]+)") or name):lower() end
W.Base = Base

local function Changed()
    if Look().onChange then pcall(Look().onChange) end
end

---------------------------------------------------------------------------
-- The outbox
---------------------------------------------------------------------------

local queue = {}
local sentTo = {}      -- [base] = GetTime() of the last whisper to them
local lastSent = -math.huge
W.refused = nil        -- the game's answer when it won't send hidden whispers at all
local failures = 0      -- ... which is after this many in a row it refused
local asked = {}       -- [base] = GetTime() your question to them went (or was queued)

local THROTTLED = { [3] = true, [8] = true }
local LOCKED, OFFLINE = 11, 12
do
    local E = Enum and Enum.SendAddonMessageResult
    if type(E) == "table" then
        if type(E.AddonMessageThrottle) == "number" then THROTTLED[E.AddonMessageThrottle] = true end
        if type(E.AddOnMessageLockdown) == "number" then LOCKED = E.AddOnMessageLockdown end
        if type(E.TargetOffline) == "number" then OFFLINE = E.TargetOffline end
    end
end

-- "ok", "later", "gone" or "no".
local function Whisper(to, msg)
    local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
    if not send then return "no" end
    local ok, res = pcall(send, PREFIX, msg, "WHISPER", to)
    if not ok then return "no", "error" end
    if U.Sealed(res) or res == nil or res == true or res == 0 then return "ok" end
    if res == LOCKED or THROTTLED[res] then return "later" end
    if res == OFFLINE then return "gone" end
    return "no", res
end

local book -- (below)

local function Pump()
    local n = 0
    while queue[1] and n < BURST do
        local m = queue[1]
        local res, why = Whisper(m.to, m.msg)
        if res == "later" then return end -- (kept, and tried again next second)
        table.remove(queue, 1)
        n = n + 1
        if res == "ok" then
            failures, W.refused = 0, nil
            lastSent = GetTime()
            sentTo[Base(m.to)] = lastSent
            if m.ask then asked[Base(m.to)] = lastSent end
        elseif res == "gone" then
            W.Gone(m.to)
        else
            failures = failures + 1
            if failures >= 5 then W.refused = tostring(why) wipe(queue) end
        end
    end
end

-- first: ahead of the questions waiting (answers, and asking to join).
local function Post(to, msg, first, ask)
    if #queue >= QUEUE_MAX then return false end
    local m = { to = to, msg = msg, ask = ask }
    if first then table.insert(queue, 1, m) else queue[#queue + 1] = m end
    return true
end
function W.Post(to, msg)
    local ok = Post(to, msg, true)
    Pump()
    return ok
end

-- Seconds since the last whisper went out, with none waiting.
function W.QuietFor(t)
    if #queue > 0 or W.Searching() then return 0 end
    return t - lastSent
end

---------------------------------------------------------------------------
-- The book: kit users who read hidden whispers, by name, with the zone and
-- layer they were last known in. Kept per character.
---------------------------------------------------------------------------

function book()
    local cdb = ns.kit and ns.kit.cdb
    if not cdb then return {} end
    if type(cdb.campBook) ~= "table" then cdb.campBook = {} end
    return cdb.campBook
end

local function Clock() return Net().Now() end

function W.Learn(name, zone, layer)
    if not (Text(name) and name ~= "" and #name <= 64 and zone and layer) then return end
    if Base(name) == Base(Net().FullName() or "") then return end
    local b, key = book(), Base(name)
    local e = b[key]
    if type(e) ~= "table" then e = {} b[key] = e end
    e.name, e.zone, e.layer, e.at = name, zone, layer, Clock()
end

-- Do they have a kit that reads these whispers?
function W.Knows(name) return Text(name) and book()[Base(name)] ~= nil or false end

function W.Gone(name)
    book()[Base(name)] = nil
end

local function PruneBook()
    local b, list = book(), {}
    local now = Clock()
    for key, e in pairs(b) do
        if type(e) ~= "table" or type(e.at) ~= "number" or not e.name or now - e.at > BOOK_KEEP or e.at > now + 60 then b[key] = nil
        else list[#list + 1] = key end
    end
    if #list > BOOK_MAX then
        table.sort(list, function(x, y) return b[x].at > b[y].at end)
        for i = BOOK_MAX + 1, #list do b[list[i]] = nil end
    end
end

---------------------------------------------------------------------------
-- Asking
---------------------------------------------------------------------------

local answers = {}    -- [layer] = GetTime() somebody there last answered you
local reached = 0     -- players asked by the last Search

local function Question()
    local list = Look().PickedList()
    return ("Q|%d|%d|%s|%s"):format(VERSION, Look().Zone(), Net().Layer() or "?",
        table.concat(list, ",", 1, math.min(#list, MAX_SPELLS)))
end

local function Ask(name)
    if Post(name, Question(), false, true) then
        asked[Base(name)] = GetTime()
        return true
    end
    return false
end

-- The kit users known in your zone, the ones heard from last first. How many were asked.
function W.AskKnown()
    if not (Net().Enabled() and Look().Zone()) then return 0 end
    PruneBook()
    local zone, mine, list = Look().Zone(), Net().Layer(), {}
    for _, e in pairs(book()) do
        if e.zone == zone and e.layer ~= mine then list[#list + 1] = e end
    end
    table.sort(list, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.name < b.name end)
    local per, n = {}, 0
    for _, e in ipairs(list) do
        if n >= ASK_KNOWN then break end
        if (per[e.layer] or 0) < PER_LAYER and Ask(e.name) then
            per[e.layer], n = (per[e.layer] or 0) + 1, n + 1
        end
    end
    Pump()
    return n
end

-- Layers that have answered lately, not counting yours.
function W.LayersHeard()
    local n, mine, t = 0, Net().Layer(), GetTime()
    for layer, at in pairs(answers) do
        if t - at < 300 and layer ~= mine then n = n + 1 end
    end
    return n
end
function W.Reached() return reached end

function W.Forget() -- (another zone)
    wipe(answers)
    reached = 0
end

---------------------------------------------------------------------------
-- Search: a /who for your zone, and a whisper to everyone on it
---------------------------------------------------------------------------

local who              -- { at, band } while waiting for the list
local whoAt = -math.huge
local bands = {}       -- [zone] = { queue of level ranges still to look through }
local muted = {}
W.lastSearch = nil     -- { at, listed, asked, failed } once the list is back

function W.Searching() return who ~= nil end

function W.CanSearch()
    if who then return false, "Looking for players…" end
    if not Net().Enabled() then return false, "Turn on Share camps with other WildFire users in the kit's settings first." end
    if not (Look().Zone() and Net().Layer()) then return false, "Waiting for your layer: look at or target any NPC." end
    local wait = whoAt + WHO_GAP - GetTime()
    if wait > 0 then return false, "Just searched. Try again in a few seconds." end
    return true
end

-- The game's own player list would open on the answer: its windows don't get
-- to hear of this one, unless one's open already.
local function Hush()
    for _, name in ipairs({ "FriendsFrame", "LFGWhoListFrame" }) do
        local f = _G[name]
        if type(f) == "table" and f.IsEventRegistered and not muted[name] and not f:IsVisible()
            and f:IsEventRegistered("WHO_LIST_UPDATE") then
            f:UnregisterEvent("WHO_LIST_UPDATE")
            muted[name] = f
        end
    end
end
local function Unhush()
    for name, f in pairs(muted) do
        f:RegisterEvent("WHO_LIST_UPDATE")
        muted[name] = nil
    end
    if C_FriendList.SetWhoToUi then pcall(C_FriendList.SetWhoToUi, false) end
end

local function Done(p)
    if who ~= p then return end
    who = nil
    -- (after the game has told everyone about this list)
    if C_Timer then C_Timer.After(0, function() if not who then Unhush() end end) else Unhush() end
    Changed()
end

-- From a click only.
function W.Search()
    if not W.CanSearch() then return false end
    if W.refused or not (C_FriendList and C_FriendList.SendWho and C_FriendList.GetNumWhoResults and C_FriendList.GetWhoInfo) then
        -- (nobody to whisper: CampLookup.lua goes on to the lookup channel)
        whoAt, W.lastSearch = GetTime(), { at = GetTime(), listed = 0, asked = 0, failed = true }
        return true
    end
    local zone = Look().Zone()
    local text = ("%s\"%s\""):format(Text(WHO_TAG_ZONE) or "z-", GetRealZoneText() or "")
    local band = bands[zone] and table.remove(bands[zone], 1)
    if band then text = ("%s %d-%d"):format(text, band[1], band[2]) end
    local p = { at = GetTime(), zone = zone, band = band }
    who, whoAt = p, p.at
    Hush()
    if C_FriendList.SetWhoToUi then pcall(C_FriendList.SetWhoToUi, true) end
    local origin = Enum and Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Social or 1
    if not pcall(C_FriendList.SendWho, text, origin) then
        W.lastSearch = { at = GetTime(), listed = 0, asked = 0, failed = true }
        Done(p)
        return false
    end
    Changed()
    return true
end

local function OnList()
    local p = who
    if not p then return end
    local n = C_FriendList.GetNumWhoResults()
    if U.Sealed(n) or type(n) ~= "number" then n = 0 end
    local t, count, levels = GetTime(), 0, {}
    local me = Base(Net().FullName() or "")
    for i = 1, n do
        local info = C_FriendList.GetWhoInfo(i)
        local name = type(info) == "table" and Text(info.fullName)
        if name and name ~= "" then
            local key = Base(name)
            local level = info.level
            if type(level) == "number" and not U.Sealed(level) then
                for b, r in ipairs(BANDS) do if level >= r[1] and level <= r[2] then levels[b] = (levels[b] or 0) + 1 end end
            end
            -- (kit users are worth asking again; the others, not so soon)
            if key ~= me and t - (asked[key] or -math.huge) >= (W.Knows(name) and ANSWER_AGAIN or NOT_A_USER) and Ask(name) then count = count + 1 end
        end
    end
    if not p.band and n >= WHO_FULL then
        -- More players than fit: the next clicks go through them by level,
        -- the ranges with the most on this list first.
        local list = {}
        for b, r in ipairs(BANDS) do list[b] = { r[1], r[2], n = levels[b] or 0 } end
        table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a[1] > b[1] end)
        bands[p.zone] = list
    elseif bands[p.zone] and #bands[p.zone] == 0 then
        bands[p.zone] = nil -- been through them all: from the top again
    end
    reached = count
    W.lastSearch = { at = t, listed = n, asked = count, more = bands[p.zone] ~= nil }
    Done(p)
    Pump()
end

---------------------------------------------------------------------------
-- Answering
---------------------------------------------------------------------------

local answered = {}  -- [base] = GetTime()
local recent = {}    -- when the last answers went

local function MayAnswer(from, t)
    if t - (answered[from] or -math.huge) < ANSWER_AGAIN then return false end
    while recent[1] and t - recent[1] >= 60 do table.remove(recent, 1) end
    if #recent >= ANSWERS_A_MINUTE then return false end
    answered[from], recent[#recent + 1] = t, t
    return true
end

local function EncodeCamp(f)
    local N = Net()
    local wx, wy = N.Shown(f)
    local left = N.Left(f)
    local spells = {}
    for i = 1, math.min(MAX_SPELLS, #(f.spells or {})) do spells[i] = f.spells[i] end
    -- Who to ask for an invite: a kit user at the camp, if they'd get the question.
    local contact = Look().Contact(f)
    if contact == N.FullName() or not W.Knows(contact) or contact:find("[,;|]") then contact = "" end
    return ("%d,%.0f,%.0f,%d,%d,%s,%d,%d,%s,%d,%s"):format(f.cont, wx, wy, f.map or 0, f.tier or 0, table.concat(spells, "."),
        left and math.floor(N.Now() + left) or 0, N.Known(f) and 1 or 0, contact, f.violet and 1 or 0, f.outside and "h" or "")
end

-- Pieces joined into as few messages as fit, each starting with head.
local function Pack(to, head, pieces, sendEmpty)
    local line = head
    for _, p in ipairs(pieces) do
        if #line > #head and #line + 1 + #p > MAX_BYTES then
            Post(to, line, false)
            line = head
        end
        if #head + #p <= MAX_BYTES then line = line .. (#line > #head and ";" or "") .. p end
    end
    if #line > #head or (sendEmpty and #pieces == 0) then Post(to, line, false) end
end

local function Spells(s)
    local want, n = {}, 0
    for id in (s or ""):gmatch("%d+") do
        if n >= MAX_SPELLS then break end
        want[tonumber(id)], n = true, n + 1
    end
    return want, n
end

local function OnQuestion(p, sender)
    if not Look().Helping() then return end
    local zone = tonumber(p[3])
    local N, t = Net(), GetTime()
    if not zone or not MayAnswer(Base(sender), t) then return end
    local layer = N.Layer()
    if Look().Zone() ~= zone then
        Post(sender, ("A|%d|%d|-|"):format(VERSION, zone))
        Pump()
        return
    end
    if not layer then return end
    W.Learn(sender, zone, p[4] and p[4]:match("^%d+$") or "?")
    local pieces = {}
    if p[4] ~= layer then -- (your own layer's camps are on your map already)
        local want, n = Spells(p[5])
        -- What they're looking for first, then the rest.
        local list = Look().Gather(n > 0 and want or nil)
        if n > 0 then
            local has = {}
            for _, f in ipairs(list) do has[f] = true end
            for _, f in ipairs(Look().Gather(nil)) do if not has[f] then list[#list + 1] = f end end
        end
        for i = 1, math.min(#list, ANSWER_CAMPS) do pieces[i] = EncodeCamp(list[i]) end
    end
    Pack(sender, ("A|%d|%d|%s|"):format(VERSION, zone, layer), pieces, true)
    -- Kit users on other layers than theirs and yours.
    local names, now = {}, N.Now()
    for _, e in pairs(book()) do
        if e.zone == zone and e.layer ~= layer and e.layer ~= p[4] and e.layer:find("^%d+$") and now - e.at <= NAMES_FRESH
            and not e.name:find("[:;|]") then
            names[#names + 1] = e
        end
    end
    table.sort(names, function(a, b) return a.at > b.at end)
    local out = {}
    for i = 1, math.min(#names, NAMES) do out[i] = names[i].layer .. ":" .. names[i].name end
    Pack(sender, ("N|%d|%d|"):format(VERSION, zone), out)
    Pump()
end

---------------------------------------------------------------------------
-- Answers
---------------------------------------------------------------------------

local function WasAsked(sender)
    local at = asked[Base(sender)]
    return at ~= nil and GetTime() - at <= ANSWER_WAIT
end

local function DecodeCamp(s, layer, sender)
    local c = { strsplit(",", s) }
    local r = {
        layer = layer, cont = tonumber(c[1]), wx = tonumber(c[2]), wy = tonumber(c[3]), map = tonumber(c[4]),
        tier = tonumber(c[5]) or 0, endsAt = tonumber(c[7]) or 0, spot = c[8] == "1",
        contact = c[9] ~= "" and c[9] or sender, violet = c[10] == "1" or nil, viaHC = c[11] == "h" or nil, spells = {},
    }
    if not (r.cont and r.wx and r.wy and r.map) then return nil end
    for id in (c[6] or ""):gmatch("%d+") do r.spells[#r.spells + 1] = tonumber(id) end
    if C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D then
        local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, r.cont, CreateVector2D(r.wx, r.wy), r.map)
        if ok and pos then r.mx, r.my = pos:GetXY() end
    end
    return r
end

local function OnAnswer(p, sender)
    if not WasAsked(sender) or tonumber(p[3]) ~= Look().Zone() then return end
    local layer = p[4]
    if layer == "-" then W.Gone(sender) return end
    if not (layer and layer:find("^%d+$")) then return end
    W.Learn(sender, tonumber(p[3]), layer)
    answers[layer] = GetTime()
    if layer ~= Net().Layer() then
        for s in (p[5] or ""):gmatch("[^;]+") do
            local r = DecodeCamp(s, layer, sender)
            if r then
                if r.contact ~= sender then W.Learn(r.contact, tonumber(p[3]), layer) end
                Look().Take(r, sender)
            end
        end
    end
    Changed()
    if ns.CampMap then ns.CampMap.Refresh() end
end

-- Names passed on: ask those on layers nobody has answered from.
local function OnNames(p, sender)
    local zone = tonumber(p[3])
    if not WasAsked(sender) or zone ~= Look().Zone() or not Look().Searching() then return end
    local per, n = {}, 0
    for layer, name in (p[4] or ""):gmatch("(%d+):([^;]+)") do
        n = n + 1
        if n > NAMES then break end
        if #name <= 64 and layer ~= Net().Layer() and not answers[layer] and (per[layer] or 0) < PER_LAYER
            and GetTime() - (asked[Base(name)] or -math.huge) > ANSWER_WAIT and Base(name) ~= Base(Net().FullName() or "") then
            per[layer] = (per[layer] or 0) + 1
            Ask(name)
        end
    end
    Pump()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local function OnMessage(prefix, msg, kind, sender)
    if U.Sealed(prefix) or prefix ~= PREFIX or U.Sealed(kind) or kind ~= "WHISPER" or not Net().Enabled() then return end
    msg, sender = Text(msg), Text(sender)
    if not (msg and sender) or sender == "" or Base(sender) == Base(Net().FullName() or "") then return end
    local p = { strsplit("|", msg) }
    if tonumber(p[2]) ~= VERSION then return end
    if p[1] == "Q" then OnQuestion(p, sender)
    elseif p[1] == "A" then OnAnswer(p, sender)
    elseif p[1] == "N" then OnNames(p, sender)
    elseif p[1] == "J" then ns.CampJoin.OnRequest(p, sender)
    elseif p[1] == "R" then ns.CampJoin.OnReply(p[3], sender) end
end

-- "No player named X is currently playing.", in the client's own words, about
-- someone the kit has just whispered: their name, or nil.
local gonePattern
local function NotPlaying(text)
    if not next(sentTo) or not Text(text) then return nil end
    if gonePattern == nil then
        local s = Text(ERR_CHAT_PLAYER_NOT_FOUND_S)
        gonePattern = s and ("^" .. s:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", "(.+)") .. "$") or false
    end
    local name = gonePattern and text:match(gonePattern)
    local at = name and sentTo[Base(name)]
    return at and GetTime() - at <= GONE_FOR and name or nil
end
W.NotPlaying = NotPlaying

local function AddFilter()
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if add then pcall(add, "CHAT_MSG_SYSTEM", function(_, _, text) return NotPlaying(text) ~= nil end) end
end

local ev = CreateFrame("Frame")
local function moduleEnabled()
    return not ns.kit or ns.kit.IsEnabled == nil or ns.kit:IsEnabled()
end
ev:SetScript("OnEvent", function(_, event, ...)
    if event ~= "PLAYER_LOGIN" and not moduleEnabled() then return end
    if event == "PLAYER_LOGIN" then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
        AddFilter()
        for _, e in ipairs({ "CHAT_MSG_ADDON", "CHAT_MSG_SYSTEM", "WHO_LIST_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end
    elseif event == "CHAT_MSG_ADDON" then
        OnMessage(...)
    elseif event == "WHO_LIST_UPDATE" then
        OnList()
    elseif event == "CHAT_MSG_SYSTEM" then
        local name = NotPlaying((...))
        if name then W.Gone(name) ns.CampJoin.OnReply("gone", name) end
    end
end)
ev:RegisterEvent("PLAYER_LOGIN")

-- Once a second (CampLookup.lua).
function W.Tick(t)
    if who and t - who.at > WHO_WAIT then
        W.lastSearch = { at = t, listed = 0, asked = 0, failed = true }
        Done(who)
    end
    Pump()
    for key, at in pairs(sentTo) do if t - at > GONE_FOR then sentTo[key] = nil end end
end

function W.Status()
    local n = 0
    for _ in pairs(book()) do n = n + 1 end
    local lines = { ("Hidden whispers: %s, %d waiting. %d kit users remembered."):format(
        W.refused and ("refused by the game (" .. W.refused .. ")") or "fine", #queue, n) }
    local s = W.lastSearch
    if s then
        lines[2] = s.failed and "  Last Search: the player list didn't come."
            or ("  Last Search: %d players listed, %d asked, %d other layers answered."):format(s.listed, s.asked, W.LayersHeard())
    end
    return lines
end
