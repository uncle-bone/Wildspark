-- LFGForever -- core/hiddenlistings.lua
--
-- Hidden listings: Hide this player / Hide this group, the last row of the
-- players list's right-click menu. This file owns who is hidden and until
-- when, the check the list asks for every search result
-- (LFGF.IsHiddenListing), the menu entry (LFGF.AddHideEntry), removing whoever's
-- time ran out, and showing everyone again (LFGF.ShowAllHiddenListings).
-- core/listpanel.lua leaves the listings out; core/settings.lua has the two
-- rows, Hide players for and Hidden players and groups.
-- .claude/rules/hide-listing.md

local addonName, root = ...
local LFGF = root.WildGroups
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L

-------------------------------------------------------
---------- How long a hide lasts
-------------------------------------------------------

--- What "Hide players for" offers, in its dropdown's order
--- (core/settings.lua). Each is SAVED BY NAME, so reordering the menu never
--- changes a player's choice; renaming one loses it.
LFGF.HIDE_DURATIONS = { "reload", "hour", "day", "week", "month" }

-- Seconds. "reload" has none: such a hide is never saved. A month is 30 days.
local SECONDS = {
	hour = 60 * 60,
	day = 24 * 60 * 60,
	week = 7 * 24 * 60 * 60,
	month = 30 * 24 * 60 * 60,
}

--- How many seconds the next hide lasts, or nil for "Until next reload".
--- Anything the dropdown does not offer (a hand edit, a name from a later
--- build) reads as the default.
local function HideSeconds()
	local duration = LFGF.SavedSetting("hideDuration")
	if duration == "reload" then
		return nil
	end
	return SECONDS[duration] or SECONDS[LFGF.SavedDefault("hideDuration")]
end

-------------------------------------------------------
---------- Who is hidden
-------------------------------------------------------

-- Two stores, named as their saved keys (core/db.lua): players by
-- LFGF.PlayerKey of their name, groups by partyGUID. A group is known by its
-- ID, which is NeverSecret (LFGListInfoDocumentation.lua:1013) and kept across
-- searches, so a new group with the same leader still shows. A player is known
-- by name: a search result carries no player GUID (LfgSearchResultPlayerInfo,
-- :1017-1030), and the name keeps them hidden when they list again.
--
-- SAVED: key -> the server time the hide ends (GetServerTime, whole seconds),
-- account-wide. The end, not the start, so changing "Hide players for" leaves
-- whoever is already hidden their own time.
--
-- UNTIL NEXT RELOAD: key -> true, here in memory only.
local PLAYERS, GROUPS = "hiddenPlayers", "hiddenGroups"
local STORES = { PLAYERS, GROUPS }
local untilReload = { [PLAYERS] = {}, [GROUPS] = {} }

--- A store's saved table, or nil: nothing saved, or no table on disk.
local function SavedStore(store)
	local saved = LFGF.SavedValue(store)
	if type(saved) == "table" then
		return saved
	end
	return nil
end

--- Whether a saved hide still holds. Anything on disk that is no time answers
--- false: the listing shows.
local function StillHidden(ends, now)
	return type(ends) == "number" and ends > now
end

local function IsHidden(store, key)
	if untilReload[store][key] then
		return true
	end
	local saved = SavedStore(store)
	return saved ~= nil and StillHidden(saved[key], GetServerTime())
end

--- Take whoever's time ran out off the saved file. Run at logout and on every
--- hide, never while loading, opening the window or searching: a hide that ran
--- out already reads as shown (StillHidden), so removing it is only tidying.
local function RemoveExpired()
	local now = GetServerTime()
	for _, store in ipairs(STORES) do
		local saved = SavedStore(store)
		if saved then
			for key, ends in pairs(saved) do
				if not StillHidden(ends, now) then
					saved[key] = nil                                         -- allowed while pairs runs
				end
			end
			if next(saved) == nil then
				LFGF.SaveValue(store, nil)
			end
		end
	end
end

--- Hide a key for as long as the setting says, and tell the list.
local function Hide(store, key)
	RemoveExpired()
	local seconds = HideSeconds()
	if seconds then
		local saved = SavedStore(store) or {}
		saved[key] = GetServerTime() + seconds
		LFGF.SaveValue(store, saved)
	else
		untilReload[store][key] = true
	end
	EventRegistry:TriggerEvent(LFGF.EVENT_HIDDEN_LISTINGS_CHANGED)
end

--- Show every hidden player and group again, saved or until reload, and tell
--- the list. Says nothing in chat: the settings page's Reset button does,
--- Blizzard's Defaults does not (core/settings.lua).
function LFGF.ShowAllHiddenListings()
	for _, store in ipairs(STORES) do
		untilReload[store] = {}
		LFGF.SaveValue(store, nil)
	end
	EventRegistry:TriggerEvent(LFGF.EVENT_HIDDEN_LISTINGS_CHANGED)
end

-- A /reload fires PLAYER_LOGOUT too, before the client writes the saved file.
local logoutFrame = CreateFrame("Frame")
logoutFrame:RegisterEvent("PLAYER_LOGOUT")
logoutFrame:SetScript("OnEvent", RemoveExpired)

-------------------------------------------------------
---------- The check and the menu entry
-------------------------------------------------------

--- Whether the player hid this listing: a solo one by its player's name, a
--- group by its partyGUID, the same split the boxes use (numMembers <= 1).
--- Never your own listing, even a group you hid and then joined. Anything
--- that cannot be read answers false: the listing shows (fails open).
function LFGF.IsHiddenListing(info)
	if LFGF.Readable(info.hasSelf, false) == true then
		return false
	end
	local numMembers = LFGF.Readable(info.numMembers, nil)
	if numMembers == nil then
		return false
	end
	if numMembers <= 1 then
		local key = LFGF.PlayerKey(info.leaderName)
		return key ~= nil and IsHidden(PLAYERS, key)
	end
	local partyGUID = LFGF.Readable(info.partyGUID, nil)
	return partyGUID ~= nil and IsHidden(GROUPS, partyGUID)
end

--- The menu's last row: Hide this player on a solo listing, Hide this group on
--- a group's. A click hides it (Hide, above) and the list rebuilds itself on
--- the event; nothing is printed, the row leaving is the feedback. Left out
--- for a player with no name yet, who is known by nothing else; a group is
--- offered by its partyGUID, named or not. Never reached with a hidden name
--- (ShowRowMenu's report-only menu).
function LFGF.AddHideEntry(rootDescription, info, leaderName)
	local numMembers = LFGF.Readable(info.numMembers, nil)
	if numMembers == nil then
		return
	end
	if numMembers <= 1 then
		local key = LFGF.PlayerKey(leaderName)
		if key == nil then
			return
		end
		rootDescription:CreateButton(L.HIDE_PLAYER, function()
			Hide(PLAYERS, key)
		end)
		return
	end
	local partyGUID = LFGF.Readable(info.partyGUID, nil)
	if partyGUID == nil then
		return
	end
	rootDescription:CreateButton(L.HIDE_GROUP, function()
		Hide(GROUPS, partyGUID)
	end)
end
