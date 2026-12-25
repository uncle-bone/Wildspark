-- LFGForever -- core/whispertext.lua
--
-- The text of the two whispers the players list sends: Ask to Join
-- (LFGF.AskToJoinMessage) and the + button's Invite (LFGF.InviteWhisperMessage,
-- LFGF.InviteWhispers), with every placeholder filled in and the text the
-- Filters tab adds to the end. Text only: LFGF.Whisper (core/main.lua) sends
-- it. Which word %talents% becomes is core/talents.lua's.
-- .claude/rules/whisper-text.md
local addonName, root = ...
local LFGF = root.WildGroups

-------------------------------------------------------
---------- The words %class% and %role% become
-------------------------------------------------------
-- THE ASK TO JOIN WHISPER. Its text is a setting (core/settings.lua), saved
-- per character as askToJoinMessage; its default and the placeholder rules
-- are with the key in core/db.lua.

-- THE WORD %class% BECOMES, per class: fixed, lower-case English, NEVER
-- translated, by the author's decision -- the leader reads the same word
-- whatever language the player's client is in, and it matches %talents%'s words
-- (core/talents.lua). Keyed by UnitClass's English token (its second return,
-- classFilename). The nine classes are the ones Blizzard's camelot talent UI
-- knows (Blizzard_PlayerSpells/Camelot/ClassTalents/Blizzard_ClassTalentUtil.lua
-- :1-11).
LFGF.ASK_TO_JOIN_CLASS_NAMES = {
	WARRIOR = "warrior",
	PALADIN = "paladin",
	HUNTER = "hunter",
	ROGUE = "rogue",
	PRIEST = "priest",
	SHAMAN = "shaman",
	MAGE = "mage",
	WARLOCK = "warlock",
	DRUID = "druid",
}

--- What %class_client% becomes: the class's name in the GAME CLIENT's
--- language, as the character sheet shows it. `className` and `classFilename`
--- are UnitClass("player")'s first two returns; the sheet draws the first one
--- (Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua:494-512), so a male or
--- female form is the client's choice. className is ConditionalSecret
--- (UnitDocumentation.lua:924): one this code may not read, or an empty one,
--- becomes the client's own class list's name, then %class%'s English word.
---
--- Never the locale table's class names: a language pack replaces those, and
--- the pack is the language the player reads, not the client's.
--- .claude/rules/client-placeholders.md
local function ClientClassName(className, classFilename)
	local name = LFGF.Readable(className, "")
	if name == "" then
		name = LOCALIZED_CLASS_NAMES_MALE[classFilename] or LFGF.ASK_TO_JOIN_CLASS_NAMES[classFilename]
	end
	return name
end

--- "A", "A or B", "A, B or C"; "" for no names at all (nil or an empty list).
--- Fixed English, never translated, like the words %class% and %talents%
--- become.
local function JoinNames(names)
	if names == nil or #names == 0 then
		return ""
	end
	if #names == 1 then
		return names[1]
	end
	return table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
end

--- `tank`, `healer` and `dps`, each only when that role is ticked in Blizzard's
--- Group Finder, as a list in that order; empty with nothing ticked, or when
--- the client answers nothing. Every class, with no class check, by the
--- author's decision.
---
--- C_LFGListRoles.GetRoles holds the three role checkboxes of Blizzard's
--- Listing tab, which writes them on every click and reads them back
--- (Blizzard_LFGVanilla_Listing.lua:561-574). It is engine API, so it needs no
--- Group Finder loaded, and it carries no secret predicate and no restriction
--- (LFGListRolesDocumentation.lua:11-19); MayReturnNothing. Read when asked,
--- always the checkboxes, solo or grouped, by the author's decision; what is
--- ticked is sent as ticked, even a role the class is not suited to.
local function TickedRoleWords(tank, healer, dps)
	local roles = C_LFGListRoles.GetRoles()
	local words = {}
	if roles == nil then
		return words
	end
	if roles.tank then table.insert(words, tank) end
	if roles.healer then table.insert(words, healer) end
	if roles.dps then table.insert(words, dps) end
	return words
end

--- What %role% becomes: the ticked roles in the author's English words,
--- joined like %dungeon% ("tank or dps").
local function RoleWords()
	return JoinNames(TickedRoleWords("tank", "heal", "dps"))
end

--- What %role_client% becomes: the ticked roles in the GAME CLIENT's words
--- (GlobalStrings TANK, HEALER, DAMAGER), joined with a slash
--- ("Tank/Damage"), which needs no translation: the client has no lower-case
--- "or" of its own. Never the locale table's role names, which a language
--- pack replaces.
--- .claude/rules/client-placeholders.md
local function ClientRoleWords()
	return table.concat(TickedRoleWords(TANK, HEALER, DAMAGER), "/")
end

-------------------------------------------------------
---------- Text added to the end of each whisper
-------------------------------------------------------
-- The Filters tab's two Add to whispers boxes (core/filterpanel_miscellaneous.lua):
-- text the player adds for now, such as "Already have cape", to the end of
-- one whisper each, the Ask to Join box's to the Ask to Join whisper and the
-- Invite box's to the + button's (.claude/rules/whisper-addition.md). Held in
-- this file-scope table only, by the author's decision: never saved, so
-- /reload and logout empty both, and Reset filters and Blizzard's Defaults
-- empty both through the boxes. My filters never hold them. Added to a
-- whisper only while Enable advanced messaging is on, read on every whisper;
-- turning it off also empties both boxes.
local whisperAdditions = { askToJoin = nil, invite = nil }

--- The whispers that take an added text: "askToJoin" and "invite".
local WHISPER_ADDITION_KINDS = { askToJoin = true, invite = true }

local function CheckWhisperKind(whisper)
	if not WHISPER_ADDITION_KINDS[whisper] then
		error("LFGForever: no Add to whispers box for the whisper " .. tostring(whisper), 3)
	end
end

--- The text held for `whisper` ("askToJoin" or "invite"), as typed, or nil.
--- Any other `whisper` is an error, so a misspelt one fails at once.
function LFGF.WhisperAddition(whisper)
	CheckWhisperKind(whisper)
	return whisperAdditions[whisper]
end

--- Hold `text` to add to the end of `whisper` ("askToJoin" or "invite");
--- nil, or anything but a string, holds nothing. Any other `whisper` is an
--- error.
function LFGF.SetWhisperAddition(whisper, text)
	CheckWhisperKind(whisper)
	whisperAdditions[whisper] = type(text) == "string" and text or nil
end

--- What goes between `message` and `text` when one is added to the other,
--- looking past the message's trailing spaces and the text's leading ones:
--- ". " between a message that ends in a letter or a digit and a text that
--- does not start with punctuation, else " ". Only A-Z, a-z and 0-9 count as
--- an end, because Lua 5.1 cannot tell a letter from punctuation past English
--- (the Chinese full stop is three bytes), and a missing full stop reads
--- better than a wrong one; any byte past 127 counts as a start, so "Écrivez"
--- takes one. Reads nothing but its two strings. Published for the boxes'
--- tooltip examples (core/filterpanel_miscellaneous.lua), so they are joined
--- exactly as a whisper is.
function LFGF.WhisperAdditionSeparator(message, text)
	if message:find("[A-Za-z0-9]%s*$") and text:find("^%s*[A-Za-z0-9\128-\255]") then
		return ". "
	end
	return " "
end

--- `message` with `text` added at its end: the message's trailing spaces
--- dropped, then LFGF.WhisperAdditionSeparator, then the text trimmed at both
--- ends. A blank text, or one that is not a string, adds nothing, and so does
--- a message of nothing but spaces: the text is never sent on its own (the
--- author's decision A4). Plain text: no pattern reads it.
local function JoinWhisperAddition(message, text)
	local addition = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
	if addition == "" then
		return message
	end
	local trimmed = message:match("^(.-)%s*$")
	if trimmed == "" then
		return message
	end
	return trimmed .. LFGF.WhisperAdditionSeparator(trimmed, addition) .. addition
end

--- `message` with the text held for `whisper` added at its end, or `message`
--- alone while Enable advanced messaging is off. Called after the
--- placeholders are filled in, so a % in the text is never read as one.
local function AddWhisperAddition(whisper, message)
	if LFGF.AdvancedMessaging() ~= true then
		return message
	end
	return JoinWhisperAddition(message, whisperAdditions[whisper])
end

-------------------------------------------------------
---------- The names %dungeon% and %dungeon_en% become
-------------------------------------------------------
-- Shared by both whispers: Ask to Join names the group's activities, Invite
-- the player's own listing or the activity dropdown. One set of rules, so the
-- two name an activity the same way and in the same order
-- (.claude/rules/ask-to-join-dungeon.md, invite-whisper.md,
-- dungeon-en-placeholder.md).

-- Where the activity dropdown's selection comes from: a function answering
-- the ticked activity IDs, or nil. core/window.lua hands it over when it
-- builds the two columns (BuildContentPanels), the filter panel's
-- SelectedActivityIDs, so neither panel learns of the other -- the list
-- panel's buttons only ever ask LFGF.AskToJoinMessage and
-- LFGF.InviteWhisperMessage. Before the window is built there is no source,
-- and nothing counts as ticked.
local activityFilterSource

--- Hand over the activity dropdown's selection for both whispers. `source` is
--- a function answering a list of activity IDs (or nil).
function LFGF.SetActivityFilterSource(source)
	activityFilterSource = source
end

--- The activity IDs ticked in the activity dropdown right now, or nil when
--- there is no source or it answers no list. The source hands out a copy
--- (the filter panel's SelectedActivityIDs), and nothing here changes it.
--- Read by both whispers and by the Dungeon distance filter
--- (core/dungeondistance.lua), when it is built.
function LFGF.TickedActivityIDs()
	local activityIDs = activityFilterSource and activityFilterSource()
	if type(activityIDs) ~= "table" then
		return nil
	end
	return activityIDs
end

-- Quests & Zones: a local of Blizzard's (Mainline/LFGVanilla_Constants.lua:12),
-- so copied. Its listings are the one kind with no activity to pick:
-- Blizzard's Create Listing ticks every zone it offers for the category
-- (Blizzard_LFGVanilla_Listing.lua:373-374, :453-457), so their activities do
-- not say what the group is doing.
LFGF.QUESTS_CATEGORY_ID = 116

--- Is the game in English? GetLocale names the client's language, one string
--- that is never nil or secret (LocaleDocumentation.lua). Blizzard's own
--- localization tables list "enGB" beside "enUS" (Blizzard_SharedXMLGame/
--- Shared/Localization.lua), so both count.
local function ClientIsEnglish()
	local locale = GetLocale()
	return locale == "enUS" or locale == "enGB"
end

--- The names of these activities, in Blizzard's order, or nil; and second,
--- the same names for %dungeon_en%, one for one.
---
--- THE ORDER IS BLIZZARD'S, the one its Listing tab draws a listing in
--- (Blizzard_LFGVanilla_Listing.lua:1219-1222): groups by their orderIndex,
--- then name; activities within a group the same way
--- (Blizzard_LFGVanilla_ParentFrame.lua:175-244). Those helpers live in the
--- LoadOnDemand Group Finder; a players-list row cannot exist without it, so
--- their absence is a belt, answered with nil.
---
--- THE NAME IS THE ONE THE LIST SHOWS: LFGUtil_GetActivityInfoName, the short
--- name when there is one (:270-273), as core/listpanel.lua's rows do. Left
--- out of both lists: an activity the client has no info for
--- (GetActivityInfoTable MayReturnNothing, LFGListInfoDocumentation.lua:184-198;
--- Blizzard's organiser skips it too, ParentFrame.lua:231), and every Quests &
--- Zones zone (LFGF.QUESTS_CATEGORY_ID), by the author's decision.
---
--- THE ENGLISH NAME, by the author's rules: on an English client, the client's
--- own name, so a dungeon Blizzard renames is sent as it is now; on any other,
--- the name LFGF.ENGLISH_ACTIVITY_NAMES (core/activitynames.lua) holds for that
--- activity, and the client's name for one it has none for. The ORDER stays the
--- client's: both lists name the same activities in the same order.
local function ActivityNames(activityIDs)
	if type(LFGUtil_OrganizeActivitiesByActivityGroup) ~= "function"
		or type(LFGUtil_SortActivityGroupIDs) ~= "function" then
		return nil
	end

	local organized = LFGUtil_OrganizeActivitiesByActivityGroup(activityIDs)
	local groupIDs = {}
	for groupID in pairs(organized) do
		table.insert(groupIDs, groupID)
	end
	LFGUtil_SortActivityGroupIDs(groupIDs)

	local english = not ClientIsEnglish() and LFGF.ENGLISH_ACTIVITY_NAMES or {}
	local names, englishNames = {}, {}
	for _, groupID in ipairs(groupIDs) do
		for _, activityID in ipairs(organized[groupID]) do
			local activityInfo = C_LFGList.GetActivityInfoTable(activityID)
			if activityInfo and activityInfo.categoryID ~= LFGF.QUESTS_CATEGORY_ID then
				local name = LFGUtil_GetActivityInfoName(activityInfo)
				if type(name) == "string" and name ~= "" then
					table.insert(names, name)
					table.insert(englishNames, english[activityID] or name)
				end
			end
		end
	end
	if #names == 0 then
		return nil
	end
	return names, englishNames
end

--- `message` with %dungeon% and %dungeon_en% filled in: the names joined
--- (JoinNames), "" when there are none. Replaced as plain text: the patterns
--- are the literal tokens, and the replacement goes through a function so
--- nothing in a name is read as a capture reference. %dungeon% first, then
--- %dungeon_en% in what is left; activity names hold no "%dungeon_en%" for
--- the second pass to find.
local function FillDungeons(message, names, englishNames)
	local dungeon = JoinNames(names)
	local dungeonEnglish = JoinNames(englishNames)
	message = message:gsub("%%dungeon%%", function() return dungeon end)
	return (message:gsub("%%dungeon_en%%", function() return dungeonEnglish end))
end

-- How many names Ask to Join's %dungeon% takes at most, by the author's
-- decision: the first ones in Blizzard's order.
local ASK_TO_JOIN_MAX_DUNGEONS = 3

--- The names Ask to Join's %dungeon% becomes for a group listed for these
--- activities, and their English names for %dungeon_en%; nil when there is
--- nothing to name. The author's rules:
---   * the group's activities that are also ticked in the activity dropdown,
---     read now; with nothing ticked, or none of the group's ticked, all of
---     the group's;
---   * named as ActivityNames names them: Blizzard's order, the name the list
---     shows, an activity with no info and every Quests & Zones zone left out;
---   * then the first ASK_TO_JOIN_MAX_DUNGEONS of those NAMES, so an activity
---     left out does not take a place.
--- `groupActivityIDs` is the readable list the players list drew the row with
--- (core/listpanel.lua reads it through LFGF.Readable), or nil. Neither it nor
--- the ticks are changed.
local function GroupActivityNames(groupActivityIDs)
	if groupActivityIDs == nil then
		return nil
	end

	local chosen = {}
	local ticked = LFGF.TickedActivityIDs()
	if ticked ~= nil then
		local isTicked = {}
		for _, activityID in ipairs(ticked) do
			isTicked[activityID] = true
		end
		for _, activityID in ipairs(groupActivityIDs) do
			if isTicked[activityID] then
				table.insert(chosen, activityID)
			end
		end
	end
	if #chosen == 0 then
		chosen = groupActivityIDs
	end

	local names, englishNames = ActivityNames(chosen)
	if names == nil then
		return nil
	end
	for index = #names, ASK_TO_JOIN_MAX_DUNGEONS + 1, -1 do
		names[index] = nil
		englishNames[index] = nil
	end
	return names, englishNames
end

--- The words the player's own placeholders become, keyed as
--- FillPlayerWords reads them, and the class's English token; nil for a class
--- without a word. `trees` is what LFGF.ReadTalentPoints answers, or nil. A
--- role or talent word is "" when there is nothing to go on.
local function PlayerWords(trees)
	local clientClassName, classFilename = UnitClass("player")
	local className = classFilename and LFGF.ASK_TO_JOIN_CLASS_NAMES[classFilename]
	local level = UnitLevel("player")
	if className == nil or type(level) ~= "number" then
		return nil
	end
	return {
		class = className,
		classClient = ClientClassName(clientClassName, classFilename),
		level = tostring(level),
		talents = LFGF.TalentRole(classFilename, trees),
		talentsClient = LFGF.TalentTreeName(trees),
		role = RoleWords(),
		roleClient = ClientRoleWords(),
	}, classFilename
end

--- `template` with the player's own placeholders filled in from `words`
--- (PlayerWords), as plain text (LFGF.AskToJoinMessage, below).
local function FillPlayerWords(template, words)
	local message = template:gsub("%%class%%", function() return words.class end)
	message = message:gsub("%%class_client%%", function() return words.classClient end)
	message = message:gsub("%%level%%", function() return words.level end)
	message = message:gsub("%%talents%%", function() return words.talents end)
	message = message:gsub("%%talents_client%%", function() return words.talentsClient end)
	message = message:gsub("%%role%%", function() return words.role end)
	return (message:gsub("%%role_client%%", function() return words.roleClient end))
end

--- The whisper Ask to Join sends, or nil when it should open a whisper box
--- for the player to type in instead.
---
--- Nil when the "Auto-whisper on Ask to Join" checkbox is off, and when the
--- character's message is empty or blank -- the player asked for both to
--- behave the same. The checkbox is account-wide and ON unless saved off.
---
--- THE MESSAGE IS READ FROM THIS CHARACTER'S TABLE ONLY, with no default of
--- its own, by the author's decision: core/settings.lua always leaves one in
--- LFGForeverCharDB on ADDON_LOADED (the default, for a character that has
--- none), long before anyone can click Ask to Join. Before that there is
--- nothing, so nil -- a whisper box -- rather than an error.
---
--- BOTH VALUES ARE READABLE BY CONSTRUCTION: UnitClass's classFilename carries
--- no ConditionalSecret (UnitDocumentation.lua:925, unlike className at
--- :924), and UnitLevel carries no secret predicate at all (:2474-2487). The
--- class WORD comes from LFGF.ASK_TO_JOIN_CLASS_NAMES by that filename: fixed
--- English, never translated. A class without a word sends nothing (nil), as a
--- missing name always did.
---
--- %talents% IS THE MAIN TALENT TREE'S WORD (LFGF.TalentRole, core/talents.lua),
--- from the points read when the window last OPENED (LFGF.talentPoints) --
--- nothing is read here. It becomes "" when there is nothing to go on, and
--- the rest of the message is still sent (the default then reads "a  warrior",
--- with two spaces, as the author accepted).
---
--- %role% IS THE ROLES TICKED IN BLIZZARD'S GROUP FINDER (RoleWords above),
--- read now, not when the window opened. "" in the same way, leaving the same
--- double space where the player typed it.
---
--- %class_client%, %talents_client% AND %role_client% ARE THE SAME THREE
--- ANSWERS IN THE GAME CLIENT'S WORDS (ClientClassName and ClientRoleWords
--- above, LFGF.TalentTreeName in core/talents.lua), spelled and capitalised
--- as the client does. "" when their English twin is.
---
--- %dungeon% AND %dungeon_en% ARE THE GROUP'S ACTIVITIES (GroupActivityNames
--- above): `groupActivityIDs`, the readable list the players list drew the
--- group's row with, or nil. With nothing to name -- a Quests & Zones group,
--- an activity the game does not describe, no list -- both become "" and the
--- rest is sent, as for %talents% and %role%, by the author's decision. No
--- leadership is asked: anyone may ask to join a group.
---
--- REPLACED AS PLAIN TEXT: the patterns are the literal tokens, and the
--- replacement goes through a function so nothing in it is read as a capture
--- reference -- any other % the player typed is left exactly as it is. The
--- dungeons go in LAST, so a dungeon's name is never searched for another
--- placeholder.
---
--- THE ASK TO JOIN BOX'S TEXT ENDS IT (AddWhisperAddition above), after every
--- placeholder, and only when there is a message to send: with the checkbox
--- off or a blank message it is still nil, a whisper box.
function LFGF.AskToJoinMessage(groupActivityIDs)
	if not LFGF.SavedSetting("askToJoinAutoWhisper") then
		return nil
	end

	local template = LFGF.SavedValue("askToJoinMessage")
	if type(template) ~= "string" or not template:find("%S") then
		return nil
	end

	local words = PlayerWords(LFGF.talentPoints)
	if words == nil then
		return nil
	end
	local message = FillPlayerWords(template, words)
	local names, englishNames = GroupActivityNames(groupActivityIDs)
	return AddWhisperAddition("askToJoin", FillDungeons(message, names, englishNames))
end

-- THE INVITE WHISPER (.claude/rules/invite-whisper.md). The players list's
-- invite button invites a solo player and then whispers them this, with
-- %dungeon% filled in from the player's OWN listing -- or, with no listing,
-- from the activities ticked in the filter panel's activity dropdown (all of
-- them, as for a listing). %dungeon_en% is the same with English dungeon and
-- raid names (.claude/rules/dungeon-en-placeholder.md). Saved per character as
-- inviteMessage, the checkbox account-wide as inviteAutoWhisper; the default
-- is with the key in core/db.lua.

--- Does the player's listing count for %dungeon%? Only a listing the player
--- LEADS: their own, while in no group, or their group's, as its leader. Not
--- an assistant's, by the author's decision, although an assistant can invite.
--- The same gate decides whose activity dropdown counts when there is no
--- listing, by the author's decision: solo or leader only.
---
--- BOTH ANSWERS ARE GUARDED, and an unreadable one counts as NO. IsInGroup is
--- undocumented; UnitIsGroupLeader is SecretWhenUnitIdentityRestricted
--- (UnitDocumentation.lua:2039), which is not a combat predicate, and testing
--- a secret boolean from addon code errors. Role Check fails the other way
--- (core/filterpanel.lua, CanStartRoleCheck), because there the worst case is
--- the server's own refusal; here it is a whisper to a stranger.
---
--- PUBLISHED for the players list's Delist x (core/listpanel.lua), which
--- Blizzard shows by the same rule (Browse.lua:916). Failing closed costs that
--- x little: a leader the client will not answer about delists on Blizzard's
--- own tab.
local function LeadsOwnListing()
	local inGroup = IsInGroup()
	if not canaccessvalue(inGroup) then
		return false
	end
	if not inGroup then
		return true
	end
	local leader = UnitIsGroupLeader("player")
	return canaccessvalue(leader) and leader == true
end
LFGF.LeadsOwnListing = LeadsOwnListing

--- The names of the listing's activities, or nil; and their English names
--- (ActivityNames).
---
--- GetActiveEntryInfo is SecretInChatMessagingLockdown and MayReturnNothing
--- (LFGListInfoDocumentation.lua:139-148), but its activityIDs field is
--- NeverSecret (:938), and that is the only field read. A listing holds up to
--- GROUP_FINDER_MAX_ACTIVITY_CAPACITY (16) activities (LuaEnum.lua:9729), and
--- every one is named.
local function ListingActivityNames(entry)
	if type(entry.activityIDs) ~= "table" then
		return nil
	end
	return ActivityNames(entry.activityIDs)
end

--- The names of the activities ticked in the activity dropdown, or nil when
--- none is ticked or none of them has a name; and their English names
--- (ActivityNames).
---
--- EVERY TICKED ACTIVITY IS NAMED, the same as a listing's: no limit of its
--- own, by the author's decision, and no length cap on the whisper either (see
--- InviteWhisperMessage). Every ticked ID came from the menu,
--- which lists only what LFGF.Activities offers; an activity with no info is
--- left out of the names, as for a listing.
---
--- Read at click time, from whatever is ticked now -- a Search is not needed.
--- Nothing read is secret: the IDs are the addon's own, and
--- GetActivityInfoTable's returns carry no secret flag.
local function DropdownActivityNames()
	local activityIDs = LFGF.TickedActivityIDs()
	-- Nothing ticked needs no check of its own: ActivityNames answers nil for
	-- an empty list.
	if activityIDs == nil then
		return nil
	end
	return ActivityNames(activityIDs)
end

--- The whisper the players list's invite button sends after inviting, or nil
--- for "invite only". Every rule is the author's:
---
---   * nil when the checkbox is off, or this character's message is empty or
---     blank. No whisper box either: unlike Ask to Join, an invite says
---     something on its own;
---   * nil when the player does not lead (LeadsOwnListing): solo, or the
---     leader of their group. An assistant or member is only ever invited;
---   * with a listing (GetActiveEntryInfo answers an entry), its activities,
---     every one of them; nil when none has a name. The dropdown is not asked:
---     never a dungeon the player is not listed for;
---   * with no listing, the activities ticked in the activity dropdown, every one of them
---     (DropdownActivityNames); nil when nothing is ticked;
---   * nil, whatever the message says, %dungeon% or not, when neither names
---     a dungeon. A Quests & Zones zone is never named (ActivityNames), so a
---     Quests & Zones listing, or ticked zones alone, only invites;
---   * %dungeon% becomes the names, all of them, joined, and %dungeon_en% the
---     same names in English (ActivityNames).
---     The only two placeholders, filled in by FillDungeons, as Ask to Join's
---     are;
---   * the Invite box's text ends it (AddWhisperAddition), only when there
---     is a message: with any nil above, nothing is whispered, the text
---     included;
---   * NO LENGTH CAP here, by the author's decision, like Ask to
---     Join. The + button sends LFGF.InviteWhispers (below), which leaves out
---     a message the client would refuse: over 255 bytes it raises a Lua error
---     and sends nothing.
---
--- READ AT CLICK TIME: the listing and the ticked activities are whatever
--- they are when the button is clicked. Nothing here is secret: the activity
--- names come from GetActivityInfoTable, whose returns carry no secret flag.
---
--- FilledInviteMessage answers all of it but the Invite box's text, which
--- LFGF.InviteWhisperMessage adds; LFGF.InviteWhispers adds it only while the
--- Raid manager is OFF.
local function FilledInviteMessage()
	if not LFGF.SavedSetting("inviteAutoWhisper") then
		return nil
	end

	local template = LFGF.SavedValue("inviteMessage")
	if type(template) ~= "string" or not template:find("%S") then
		return nil
	end

	if not LeadsOwnListing() then
		return nil
	end
	local entry = C_LFGList.GetActiveEntryInfo()
	local names, englishNames
	if entry then
		names, englishNames = ListingActivityNames(entry)
	else
		names, englishNames = DropdownActivityNames()
	end
	if names == nil then
		return nil
	end
	return FillDungeons(template, names, englishNames)
end

--- The invite whisper by the rules above, the Invite box's text at its end,
--- or nil.
function LFGF.InviteWhisperMessage()
	local message = FilledInviteMessage()
	if message == nil then
		return nil
	end
	return AddWhisperAddition("invite", message)
end

-- The loot rules the + button's whisper ends with: a function handed over by
-- core/raidautorespond.lua, which loads after the players list. It answers
-- nil while Auto-respond (the Raid manager: ON / OFF button) is OFF, and a
-- string while ON, "" with no loot rule ticked (LFGF.RaidLootRulesText), so
-- its answer also says which. None until it loads: OFF.
local inviteLootRulesSource

--- Hand over what answers the loot rules for the + button's whisper (a
--- function answering text or nil), or nil for none.
function LFGF.SetInviteLootRulesSource(source)
	inviteLootRulesSource = source
end

--- The whispers the players list's + button sends after inviting, in order,
--- or an empty list for "invite only". The author's rules
--- (.claude/rules/raid-manager.md, "The loot rules on an invite"):
---
---   * the message is FilledInviteMessage()'s, LFGF.InviteWhisperMessage()
---     without the Invite box's text; with none, nothing is whispered, loot
---     rules included: they never start a whisper of their own (IW2);
---   * the Invite box's text (Add to whispers) ends it only while the Raid
---     manager is OFF (the source answers nil). While ON it is left out,
---     even with no loot rule ticked: the loot rules alone end the whisper
---     (.claude/rules/whisper-addition.md, W9-W11);
---   * a message over 255 bytes is not whispered either, loot rules
---     included: the client would refuse it with a Lua error, after the
---     invite. While OFF that counts the Invite box's text: the player is
---     invited and nothing is whispered (A5);
---   * the loot rules (the source's answer, %loot_rules%'s short form while
---     Auto-respond is ON, IW5) go after the message, its own trailing spaces
---     dropped, one space between and no label (IW1);
---   * over 255 bytes together, the message goes alone and the loot rules
---     follow in a whisper of their own, split again at 255 (IW3).
---
--- Read when the + is clicked.
function LFGF.InviteWhispers()
	local max = LFGF.CHAT_MESSAGE_MAX_BYTES
	local message = FilledInviteMessage()
	if message == nil then
		return {}
	end
	local rules = inviteLootRulesSource and inviteLootRulesSource()
	if rules == nil then
		message = AddWhisperAddition("invite", message)
	end
	if #message > max then
		return {}
	end
	if rules == nil or not rules:find("%S") then
		return { message }
	end
	local joined = message:match("^(.-)%s*$") .. " " .. rules
	if #joined <= max then
		return { joined }
	end
	local whispers = { message }
	for _, piece in ipairs(LFGF.ChatMessages(rules)) do
		table.insert(whispers, piece)
	end
	return whispers
end

-------------------------------------------------------
---------- The example of each message
-------------------------------------------------------
-- What the settings page shows under each Message tooltip: the text in the box
-- as the whisper would read, filled in by the same functions the whispers use.
-- Only what the whisper would leave empty, or cannot know yet, is a sample.
-- .claude/rules/role-placeholder.md, "The example under it"

-- Scholomance, the dungeon every example names, by its activity ID
-- (core/activitynames.lua).
local SAMPLE_ACTIVITY_ID = 797

--- `message` with %dungeon% and %dungeon_en% naming the sample dungeon: the
--- client's name for it, the short one when there is one, as Blizzard's list
--- does (LFGUtil_GetActivityInfoName, Blizzard_LFGVanilla_ParentFrame.lua:270-273,
--- which is not there until the Group Finder loads), and the English one by
--- ActivityNames' rule. GetActivityInfoTable MayReturnNothing: the English
--- name then serves for both.
local function FillSampleDungeon(message)
	local english = LFGF.ENGLISH_ACTIVITY_NAMES[SAMPLE_ACTIVITY_ID]
	local info = C_LFGList.GetActivityInfoTable(SAMPLE_ACTIVITY_ID)
	local name = info and (info.shortName ~= "" and info.shortName or info.fullName) or english
	return FillDungeons(message, { name }, { ClientIsEnglish() and name or english })
end

--- Is there a message to show? The same test the whispers make: text that is
--- not blank.
local function HasText(template)
	return type(template) == "string" and template:find("%S") ~= nil
end

--- `template`, the Ask to Join message as typed, as its whisper would read, or
--- nil when it is blank or the class has no word. The talents are read here:
--- the settings page opens without the window, which reads them for the
--- whisper. With no points spent, the class's first tree; with no role
--- ticked, damage. The Add to whispers text is left out: it is not part of
--- this message.
function LFGF.AskToJoinPreview(template)
	if not HasText(template) then
		return nil
	end
	local trees = LFGF.ReadTalentPoints()
	local words, classFilename = PlayerWords(trees)
	if words == nil then
		return nil
	end
	if words.talents == "" then
		words.talents = LFGF.TALENT_TREE_ROLES[classFilename][1]
	end
	if words.talentsClient == "" then
		words.talentsClient = trees and trees[1].name or words.talents
	end
	if words.role == "" then
		words.role, words.roleClient = "dps", DAMAGER
	end
	return FillSampleDungeon(FillPlayerWords(template, words))
end

--- `template`, the Invite message as typed, as its whisper would read, or nil
--- when it is blank. Only the two dungeon placeholders are filled in, as in
--- the whisper, always with the sample dungeon.
function LFGF.InvitePreview(template)
	if not HasText(template) then
		return nil
	end
	return FillSampleDungeon(template)
end
