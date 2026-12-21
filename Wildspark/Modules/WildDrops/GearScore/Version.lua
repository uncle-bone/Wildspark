-- Version.lua - GearScore (Forever)
-- Alerte de nouvelle version. Un addon n'a pas accès à internet (CurseForge) :
-- la version est comparée à celle des autres joueurs qui ont l'addon.
-- « V:<version> » est envoyé à la guilde à la connexion et au groupe quand il
-- change. Entendre une version plus récente affiche une ligne dans le chat,
-- puis un rappel à chaque connexion tant que l'addon n'est pas mis à jour.
-- Un joueur qui a une version plus ancienne reçoit la nôtre en retour
-- (chuchotement d'addon, une fois) pour être prévenu à son tour.

local _, addonNS = ...
local NS = addonNS.WildInfoGearScore
local L = NS.L

local PREFIX = "GearscoreFEV"
local VERSION = NS.VERSION or "?"

local function Numbers(v)
  local t = {}
  for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
  return t
end

-- true si la version a est plus récente que b
function NS.IsNewerVersion(a, b)
  local x, y = Numbers(a), Numbers(b)
  if #x == 0 or #y == 0 then return false end
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q end
  end
  return false
end

local function Enabled() return not NS.DB().noVersionCheck end

local warned = false
local function Warn(v)
  if warned then return end
  warned = true
  NS.Print(L["a new version is available on CurseForge (v%s, you have v%s)."]:format(v, VERSION))
end

local lastSent, replied = {}, {}
local function SendVersion(channel, target)
  if not (Enabled() and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
  local key, now = channel .. (target or ""), GetTime()
  if lastSent[key] and now - lastSent[key] < 10 then return end
  lastSent[key] = now
  pcall(C_ChatInfo.SendAddonMessage, PREFIX, "V:" .. VERSION, channel, target)
end

local function Broadcast()
  if IsInGuild() then SendVersion("GUILD") end
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then SendVersion("INSTANCE_CHAT")
  elseif IsInRaid() then SendVersion("RAID")
  elseif IsInGroup() then SendVersion("PARTY") end
end

-- Version entendue d'un autre joueur (sender : tel que donné par l'événement,
-- pour le chuchotement en retour).
local function OnPeerVersion(v, sender)
  if not Enabled() or not v or v == "" or v == "?" then return end
  local db = NS.DB()
  if NS.IsNewerVersion(v, VERSION) then
    if not db.newestVersion or NS.IsNewerVersion(v, db.newestVersion) then
      db.newestVersion = v
    end
    Warn(v)
  elseif sender and NS.IsNewerVersion(VERSION, v) and not replied[sender] then
    replied[sender] = true
    C_Timer.After(1 + math.random() * 4, function() SendVersion("WHISPER", sender) end)
  end
end

local function IsMe(sender)
  local name = sender and sender:gsub("%-[^%-]*$", "")
  return name == UnitName("player")
end

-- /gs version [on|off]
function NS.VersionCommand(arg)
  if arg == "on" or arg == "off" then
    NS.DB().noVersionCheck = arg == "off" or nil
    if arg == "on" then Broadcast() end
  end
  NS.Print(L["version %s - new version alert: %s"]:format(VERSION,
    Enabled() and "|cff00ff00" .. L["enabled"] .. "|r" or "|cffff0000" .. L["disabled"] .. "|r"))
end

local function Init()
  -- mis à jour depuis la dernière alerte : on l'oublie ; sinon, rappel
  local db = NS.DB()
  -- « 1.7.0 » a circulé pendant les essais de la 1.6.1 sans jamais être publiée :
  -- à retirer quand une vraie 1.7.0 sortira
  if db.newestVersion == "1.7.0" then db.newestVersion = nil end
  local newest = db.newestVersion
  if newest and not NS.IsNewerVersion(newest, VERSION) then
    db.newestVersion = nil
  elseif newest and Enabled() then
    C_Timer.After(8, function() Warn(newest) end)
  end

  if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then return end
  C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  C_Timer.After(10, Broadcast) -- la liste de guilde n'est pas prête dès la connexion
end

-- Cadre d'événements propre : NS.RegisterEvents ne garde qu'une fonction par
-- événement.
local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "CHAT_MSG_ADDON", "GROUP_ROSTER_UPDATE" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, prefix, msg, _, sender)
  if not NS.Enabled() then return end
  if event == "PLAYER_LOGIN" then
    Init()
  elseif event == "GROUP_ROSTER_UPDATE" then
    C_Timer.After(2, Broadcast)
  elseif prefix == PREFIX and type(msg) == "string" then
    local v = msg:match("^V:(.+)$")
    if v and sender and not IsMe(sender) then OnPeerVersion(v, sender) end
  end
end)
