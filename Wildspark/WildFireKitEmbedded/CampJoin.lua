local addonName, ns = ...

---------------------------------------------------------------------------
-- "Join": getting to a camp on another layer (1.14).
--
-- Joining a player's group puts you on their layer. Join on a camp in Find a
-- camp sends its contact (a kit user at the camp, or on its layer) a hidden
-- whisper; their kit asks them, and one click invites you. Or, if they've
-- set it to, it invites by itself. Then the game's own invite comes up and
-- you accept it.
--
-- The asking window only comes up out of combat, for one player at a time,
-- and goes away by itself. A player turned down isn't asked about again for
-- a while.
--
-- Answers (R|1|code): "seen" (they're being asked), "yes" (invited), "no",
-- "busy" (in combat, or others are asking), "group" (in a group they can't
-- invite to), "full", "moved" (on another layer now), "off" (turned off).
---------------------------------------------------------------------------

local Core = ns.Core
local U = Core.U

local J = {}
ns.CampJoin = J

local VERSION = 1
local REPLY_WAIT = 8      -- seconds for the other kit to answer at all
local ANSWER_WAIT = 45    -- seconds the other player has to decide (their window closes then)
local STATE_KEEP = 90     -- seconds an outcome shows on the row
local ASK_AGAIN = 20      -- the same player asking again sooner is ignored
local TURNED_DOWN = 600   -- ... and this long after a No
local WAITING = 3         -- players who can wait their turn

local function W() return ns.CampWhisper end
local function Changed() if ns.CampLookup.onChange then pcall(ns.CampLookup.onChange) end end

---------------------------------------------------------------------------
-- Asking
---------------------------------------------------------------------------

local states = {} -- [base] = { code, at }

local TEXT = {
    sent = "Asking…", seen = "Asked", yes = "Invited",
}
local WHY = {
    no = "%s can't take you right now.",
    busy = "%s is busy right now.",
    group = "%s is in a group they can't invite to.",
    full = "%s's group is full.",
    moved = "%s isn't on that layer any more.",
    off = "%s doesn't take requests from the kit.",
    gone = "%s isn't online any more.",
    silent = "%s's kit didn't answer.",
}

-- nil, or how asking this player is going: code, the button's text while
-- it's under way (nil: it's over), and what to say about it.
function J.State(name)
    if not name then return nil end
    local key = W().Base(name)
    local s = states[key]
    if not s then return nil end
    local age = GetTime() - s.at
    if s.code == "sent" and age > REPLY_WAIT then s.code, s.at = "silent", GetTime()
    elseif s.code == "seen" and age > ANSWER_WAIT + 5 then s.code, s.at = "no", GetTime()
    elseif age > STATE_KEEP then states[key] = nil return nil end
    local who = Ambiguate and Ambiguate(name, "none") or name
    local say = s.code == "yes" and ("%s invited you. Accept to join their layer."):format(who)
        or s.code == "seen" and ("Asked %s to invite you."):format(who)
        or WHY[s.code] and WHY[s.code]:format(who) or nil
    return s.code, TEXT[s.code], say
end

function J.CanAsk(name)
    return name ~= nil and W().Knows(name) and not W().refused
end

function J.Ask(f)
    if not (f and J.CanAsk(f.contact)) then return false end
    local spell = 0
    for _, s in ipairs(f.spells or {}) do if ns.CampLookup.Picked(s) then spell = s break end end
    if spell == 0 then spell = f.spells and f.spells[1] or 0 end
    states[W().Base(f.contact)] = { code = "sent", at = GetTime() }
    W().Post(f.contact, ("J|%d|%s|%.3f|%.3f|%d"):format(VERSION, f.layer, f.mx or 0, f.my or 0, spell))
    Changed()
    return true
end

function J.OnReply(code, sender)
    local s = sender and states[W().Base(sender)]
    if not s or (code ~= "seen" and code ~= "yes" and not WHY[code]) then return end -- (not asked, or not a word it knows)
    if s.code ~= "sent" and s.code ~= "seen" then return end
    s.code, s.at = code, GetTime()
    Changed()
end

---------------------------------------------------------------------------
-- Being asked
---------------------------------------------------------------------------

local popup
local waiting = {}   -- { name, text, at }: the first is the one showing
local lastAsked, turnedDown = {}, {}

local function Reply(name, code) W().Post(name, ("R|%d|%s"):format(VERSION, code)) end

-- Why you can't invite right now, or nil.
local function CantInvite()
    if IsInInstance and IsInInstance() then return "busy" end
    if not (IsInGroup and IsInGroup()) then return nil end
    local lead = UnitIsGroupLeader and UnitIsGroupLeader("player") or (UnitIsGroupAssistant and UnitIsGroupAssistant("player"))
    if not lead then return "group" end
    local raid = IsInRaid and IsInRaid()
    if (GetNumGroupMembers and GetNumGroupMembers() or 0) >= (raid and 40 or 5) then return "full" end
    return nil
end

local function Invite(name)
    local why = CantInvite()
    if why then Reply(name, why) return false end
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    if not (invite and pcall(invite, name)) then Reply(name, "no") return false end
    Reply(name, "yes")
    return true
end

local Show

local function Answer(yes)
    local r = table.remove(waiting, 1)
    if not r then return end
    if yes then
        Invite(r.name)
    else
        turnedDown[W().Base(r.name)] = GetTime()
        Reply(r.name, "no")
    end
    Show()
end

local function MakePopup()
    popup = CreateFrame("Frame", "CampingKitJoinPopup", UIParent, "BackdropTemplate")
    popup:Hide()
    popup:SetSize(300, 96)
    popup:SetPoint("TOP", UIParent, "TOP", 0, -150)
    popup:SetFrameStrata("DIALOG")
    popup:SetClampedToScreen(true)
    popup:SetMovable(true)
    popup:EnableMouse(true)
    popup:RegisterForDrag("LeftButton")
    popup:SetScript("OnDragStart", popup.StartMoving)
    popup:SetScript("OnDragStop", popup.StopMovingOrSizing)
    ns.Camp.MenuSkin(popup)
    popup.text = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    popup.text:SetPoint("TOPLEFT", 14, -14)
    popup.text:SetPoint("TOPRIGHT", -14, -14)
    popup.text:SetJustifyH("CENTER")
    popup.yes = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
    popup.yes:SetSize(100, 22)
    popup.yes:SetPoint("BOTTOMRIGHT", popup, "BOTTOM", -4, 12)
    popup.yes:SetText("Invite")
    popup.yes:SetScript("OnClick", function() Answer(true) end)
    popup.no = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
    popup.no:SetSize(100, 22)
    popup.no:SetPoint("BOTTOMLEFT", popup, "BOTTOM", 4, 12)
    popup.no:SetText("Not now")
    popup.no:SetScript("OnClick", function() Answer(false) end)
    popup:SetScript("OnEvent", function(self) self:Hide() end) -- a fight: out of the way (Tick brings it back)
    pcall(popup.RegisterEvent, popup, "PLAYER_REGEN_DISABLED")
end

Show = function()
    local r = waiting[1]
    if not r then
        if popup then popup:Hide() end
        return
    end
    if InCombatLockdown and InCombatLockdown() then return end
    if not popup then MakePopup() end
    popup.text:SetText(r.text)
    popup:SetHeight(math.max(84, (popup.text:GetStringHeight() or 24) + 62))
    if not popup:IsShown() then
        popup:Show()
        if PlaySound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then pcall(PlaySound, SOUNDKIT.TELL_MESSAGE) end
    end
end

function J.OnRequest(p, sender)
    local key, t = W().Base(sender), GetTime()
    if t - (lastAsked[key] or -math.huge) < ASK_AGAIN then return end
    lastAsked[key] = t
    if C_FriendList and C_FriendList.IsIgnored and C_FriendList.IsIgnored(sender) then return end
    local mode = ns.kit and ns.kit.db and ns.kit.db.campJoin or "ask"
    if mode == "never" then Reply(sender, "off") return end
    if t - (turnedDown[key] or -math.huge) < TURNED_DOWN then Reply(sender, "no") return end
    if p[3] ~= ns.CampNet.Layer() then Reply(sender, "moved") return end
    local why = CantInvite()
    if why then Reply(sender, why) return end
    if mode == "auto" then
        if Invite(sender) and ns.kit then
            ns.kit:Print(("Invited %s, who asked to join a camp on your layer."):format(Ambiguate and Ambiguate(sender, "none") or sender))
        end
        return
    end
    if (InCombatLockdown and InCombatLockdown()) or #waiting >= WAITING then Reply(sender, "busy") return end
    -- Where they want to go: your camp, or one near a spot.
    local o = ns.Camp.ObjectBySpell(tonumber(p[6]) or 0)
    local what = o and (" (" .. ns.Camp.ObjName(o) .. ")") or ""
    local who = "|cffffd100" .. (Ambiguate and Ambiguate(sender, "none") or sender) .. "|r"
    local text
    local mx, my = tonumber(p[4]) or 0, tonumber(p[5]) or 0
    if ns.AtCamp() then
        text = ("%s would like to join your camp%s. Inviting them puts them on your layer."):format(who, what)
    else
        text = ("%s would like to use a camp on your layer%s, near %d, %d. Inviting them gets them there."):format(who, what,
            math.floor(mx * 100 + 0.5), math.floor(my * 100 + 0.5))
    end
    waiting[#waiting + 1] = { name = sender, text = text, at = t }
    Reply(sender, "seen")
    Show()
end

-- Once a second (CampLookup.lua).
function J.Tick(t)
    local n = #waiting
    for i = n, 1, -1 do
        if t - waiting[i].at > ANSWER_WAIT then
            Reply(waiting[i].name, "no")
            table.remove(waiting, i)
        end
    end
    if #waiting ~= n or (waiting[1] and not (popup and popup:IsShown())) then Show() end
end
