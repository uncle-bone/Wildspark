-- Players.lua - WildGS
-- Carnet des joueurs croisés (gardé d'une session à l'autre) et partage du
-- GearScore entre les joueurs qui ont l'addon.
--
-- db.players[guid] = { s = score, i = iLvl, n = nom complet, c = classe,
--   t = date (time()), h = 1 si reçu par partage (absent : inspecté),
--   tr = arbre de talents principal, pt = points par arbre « 0/48/3 » }
--
-- Messages (préfixe de Version.lua, les anciennes versions les ignorent) :
--   G:guid:score:ilvl:classe:arbre:points:nom   mon GearScore
--   Q                                           « quel est ton GearScore ? »
-- Un score reçu est déclaré par son joueur : il est toujours affiché comme
-- « partagé », et une inspection récente passe avant lui.

local _, addonNS = ...
local NS = addonNS.WildGS
local L = NS.L

local PREFIX = "WildGS"
local MAX_PLAYERS = 1500
local KEEP_DAYS = 90
local INSPECT_WINS = 86400  -- une inspection de moins d'un jour bat un score partagé
local MAX_SCORE, MAX_ILVL = 5000, 400 -- au-delà : message invalide
local GROUP_GAP = 30        -- secondes entre deux envois au groupe
local ASK_GAP, ASK_AGAIN = 1.5, 600

local byName = {} -- nom complet -> guid

-- =========================================================
-- 1. NOMS
-- =========================================================
-- Sur Forever un personnage s'appelle « Prénom Nom » ; selon la source il
-- arrive aussi en « Prénom-Nom ». Une seule forme : avec une espace.
function NS.NameKey(name)
  name = NS.Safe(name)
  if type(name) ~= "string" then return nil end
  name = name:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if name == "" then return nil end
  if not name:find(" ", 1, true) then
    local first, last = name:match("^([^%-]+)%-([^%-]+)$")
    if first then return first .. " " .. last end
  end
  return name
end

function NS.FullName(unit)
  local ok, first, last = pcall(UnitName, unit)
  if not ok then return nil end
  first, last = NS.Safe(first), NS.Safe(last)
  if not first then return nil end
  return NS.NameKey(last and last ~= "" and (first .. " " .. last) or first)
end

local function FirstName(name)
  return name and name:match("^[^ ]+")
end

-- =========================================================
-- 2. CARNET
-- =========================================================
local function Book()
  local db = NS.DB()
  if type(db.players) ~= "table" then db.players = {} end
  return db.players
end

local function Entry(p)
  return { score = p.s, ilvl = p.i, name = p.n, class = p.c, seen = p.t, shared = p.h == 1 }
end

-- Dernier score connu d'un joueur (inspecté, retenu ou partagé), ou nil.
function NS.GetKnown(guid)
  local p = guid and Book()[guid]
  if p then return Entry(p) end
  return guid and NS.cache[guid]
end

function NS.GetKnownByName(name, class)
  local key = NS.NameKey(name)
  if not key then return nil end
  if key == NS.FullName("player") then return NS.GetPlayerEntry() end
  local localEntry = NS.GetKnown(byName[key])
  local databaseEntry = NS.GetDatabaseEntry and NS.GetDatabaseEntry(key, class) or nil
  if databaseEntry and (not localEntry or (localEntry.seen or 0) < (databaseEntry.seen or 0)) then
    return databaseEntry
  end
  return localEntry or databaseEntry
end

-- Class token of a unit ("DRUID"), or nil when the client hides it.
function NS.UnitClassToken(unit)
  local ok, _, class = pcall(UnitClass, unit)
  return ok and NS.Safe(class) or nil
end

-- « partagé », « il y a 3 j » : d'où vient un score, "" s'il est tout frais.
function NS.EntryNote(entry)
  local parts = {}
  if entry.shared then parts[1] = L["shared"] end
  local age = entry.seen and time() - entry.seen or 0
  if age >= 86400 then
    parts[#parts + 1] = L["%dd ago"]:format(math.floor(age / 86400))
  elseif age >= 3600 then
    parts[#parts + 1] = L["%dh ago"]:format(math.floor(age / 3600))
  end
  return table.concat(parts, ", ")
end

-- Arbre et points retenus : repli quand les talents n'ont pas été relus.
function NS.GetSavedTalents(guid)
  local p = guid and Book()[guid]
  if not (p and p.tr and p.pt) then return nil end
  local tree = NS.GetTreeName(p.c, p.tr)
  if not tree then return nil end
  return tree, p.pt, p.c
end

-- Appelé par Talents.lua à chaque relecture des talents d'un joueur.
function NS.SaveTalents(guid, tree, points)
  local p = guid and Book()[guid]
  if p then p.tr, p.pt = tree, points end
end

NS.OnScoreUpdated(function(guid, entry)
  if entry.score <= 0 or entry.partial then return end
  local book = Book()
  local old = book[guid]
  local name = entry.name or (old and old.n)
  book[guid] = {
    s = entry.score, i = entry.ilvl, n = name, c = entry.class, t = time(),
    tr = old and old.tr, pt = old and old.pt,
  }
  local tree = NS.GetSpecByGUID(guid) -- talents lus avant le score
  if tree then NS.SaveTalents(guid, tree, select(2, NS.GetTalentSummary(guid))) end
  if name then byName[name] = guid end
  if NS.RefreshGroupFinder then NS.RefreshGroupFinder() end
end)

-- Au démarrage : oublie les joueurs trop anciens, puis les plus vieux en trop.
local function Prune()
  local book, list, limit = Book(), {}, time() - KEEP_DAYS * 86400
  for guid, p in pairs(book) do
    if type(p) ~= "table" or type(p.s) ~= "number" or type(p.i) ~= "number"
      or type(p.t) ~= "number" or p.t < limit then
      book[guid] = nil
    else
      list[#list + 1] = guid
    end
  end
  table.sort(list, function(a, b) return book[a].t > book[b].t end)
  for i = #list, MAX_PLAYERS + 1, -1 do
    book[list[i]] = nil
    list[i] = nil
  end
  wipe(byName)
  for i = #list, 1, -1 do -- du plus ancien au plus récent : le récent gagne
    local name = book[list[i]].n
    if name then byName[name] = list[i] end
  end
end

-- =========================================================
-- 3. ENVOI
-- =========================================================
local function Sharing() return NS.DB().shareScore end

local function Send(text, channel, target)
  if not NS.Enabled() then return end
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
  pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel, target)
end

local function GroupChannel()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  if IsInRaid() then return "RAID" end
  if IsInGroup() then return "PARTY" end
end
NS.GroupChannel = GroupChannel

-- Mon message, et mon score ; nil si l'équipement n'est pas encore chargé.
local function MyMessage()
  local score, ilvl, complete = NS.GetUnitScore("player")
  local guid, name = NS.GUID("player"), NS.FullName("player")
  if not complete or score <= 0 or not guid or not name then return nil end
  local class, tree = NS.GetPlayerSpec()
  if not class then return nil end
  local points = ""
  if tree and NS.GetTalentSummary then
    points = select(2, NS.GetTalentSummary(guid)) or ""
  end
  return ("G:%s:%d:%d:%s:%d:%s:%s"):format(guid, score, ilvl, class, tree or 0, points, name), score
end

local sentScore
local function Share(guild, group, attempt)
  if not NS.Enabled() then return end
  if not Sharing() then return end
  local text, score = MyMessage()
  if not text then -- équipement pas encore chargé
    attempt = (attempt or 0) + 1
    if attempt <= 5 then C_Timer.After(10, function() Share(guild, group, attempt) end) end
    return
  end
  sentScore = score
  if guild and IsInGuild() then Send(text, "GUILD") end
  local channel = group and GroupChannel()
  if channel then Send(text, channel) end
end

-- Groupe : seulement quand quelqu'un arrive, et jamais en rafale.
local members, groupTimer, lastGroup = {}, false, -GROUP_GAP
local function OnRoster()
  local now, newcomer = {}, false
  for _, unit in ipairs(NS.GroupUnits()) do
    local guid = NS.GUID(unit)
    if guid then
      now[guid] = true
      if not members[guid] then newcomer = true end
    end
  end
  members = now
  if not newcomer or groupTimer then return end
  groupTimer = true
  local delay = math.max(3 + math.random() * 4, GROUP_GAP - (GetTime() - lastGroup))
  C_Timer.After(delay, function()
    groupTimer = false
    lastGroup = GetTime()
    Share(false, true)
  end)
end

-- Équipement changé : une fois l'échange terminé, si le score a bougé.
local gearTimer = 0
local function OnGear()
  gearTimer = gearTimer + 1
  local mine = gearTimer
  C_Timer.After(15, function()
    if mine ~= gearTimer then return end
    local score, _, complete = NS.GetUnitScore("player")
    if complete and score ~= sentScore then Share(true, true) end
  end)
end

-- Demande son score à un joueur (recherche de groupe). Il ne répond que s'il
-- a l'addon ; un même joueur n'est pas redemandé avant 10 minutes.
local asked, lastAsk, lastAskName, askBlockedUntil = {}, -ASK_GAP, nil, 0
function NS.AskScore(name)
  local key = NS.NameKey(name)
  local now = GetTime()
  if now < askBlockedUntil or not key or not Sharing() or key == NS.FullName("player") then return end
  if now - lastAsk < ASK_GAP or (asked[key] and now - asked[key] < ASK_AGAIN) then return end
  asked[key], lastAsk, lastAskName = now, now, key
  Send("Q", "WHISPER", key)
end

-- =========================================================
-- 4. RÉCEPTION
-- =========================================================
local replied = {}
local function OnQuestion(sender)
  local now = GetTime()
  if not Sharing() or (replied[sender] and now - replied[sender] < 60) then return end
  replied[sender] = now
  local text = MyMessage()
  if text then Send(text, "WHISPER", sender) end
end

local function OnShared(text, sender)
  local guid, score, ilvl, class, tree, points, name =
    text:match("^G:(Player%-[^:]+):(%d+):(%d+):(%u+):(%d+):([%d/]*):(.+)$")
  if not guid or guid == NS.GUID("player") then return end
  score, ilvl, tree = tonumber(score), tonumber(ilvl), tonumber(tree)
  name = NS.NameKey(name)
  if not name or #name > 80 or name:find("[|\n]") then return end
  if score < 1 or score > MAX_SCORE or ilvl > MAX_ILVL then return end
  if not (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]) then return end

  -- on ne parle que pour soi : le nom annoncé doit être celui de l'expéditeur
  -- (donné avec ou sans nom de famille) et celui que le jeu associe au GUID
  local from = NS.NameKey(sender)
  if FirstName(from) ~= FirstName(name) then return end
  if from:find(" ", 1, true) and name:find(" ", 1, true) and from ~= name then return end
  if GetPlayerInfoByGUID then
    local ok, _, realClass, _, _, _, realName = pcall(GetPlayerInfoByGUID, guid)
    realClass, realName = NS.Safe(ok and realClass or nil), NS.NameKey(ok and realName or nil)
    if realClass and realClass ~= class then return end
    if realName and FirstName(realName) ~= FirstName(name) then return end
  end

  local book = Book()
  local old = book[guid]
  if old and old.h ~= 1 and time() - old.t < INSPECT_WINS then return end
  book[guid] = {
    s = score, i = ilvl, n = name, c = class, t = time(), h = 1,
    tr = tree > 0 and tree <= 3 and tree or nil, pt = points ~= "" and points or nil,
  }
  byName[name] = guid
  if NS.RefreshGroupFinder then NS.RefreshGroupFinder() end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "CHAT_MSG_ADDON", "CHAT_MSG_SYSTEM",
  "GROUP_ROSTER_UPDATE", "PLAYER_EQUIPMENT_CHANGED" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, prefix, text, _, sender)
  if not NS.Enabled() then return end
  if event == "CHAT_MSG_ADDON" then
    prefix, text, sender = NS.Safe(prefix), NS.Safe(text), NS.Safe(sender)
    if prefix ~= PREFIX or type(text) ~= "string" or not sender then return end
    if text == "Q" then OnQuestion(sender)
    elseif text:sub(1, 2) == "G:" then OnShared(text, sender) end
  elseif event == "CHAT_MSG_SYSTEM" then
    -- « Aucun joueur nommé... » juste après une demande (joueur déconnecté ou
    -- demandes refusées sur ce serveur) : on attend un peu avant de redemander
    local message = NS.Safe(prefix)
    if lastAskName and GetTime() - lastAsk < 2 and type(message) == "string"
      and ERR_CHAT_PLAYER_NOT_FOUND_S and message == ERR_CHAT_PLAYER_NOT_FOUND_S:format(lastAskName) then
      askBlockedUntil = GetTime() + ASK_AGAIN
    end
  elseif event == "GROUP_ROSTER_UPDATE" then
    OnRoster()
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    OnGear()
  else
    Prune()
    C_Timer.After(12 + math.random() * 6, function() Share(true, true) end)
  end
end)
