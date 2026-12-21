-- LFGForever -- core/whisperpopup.lua
--
-- The whisper popup: a small box of WildGroups's own to type a whisper in,
-- which Ask to Join (when it does not whisper by itself), the players list's
-- Send Message and the Whisper entry of the Whispers and Player ratings tabs'
-- menus open instead of Blizzard's chat box while "Whisper in a popup" is on.
-- With the option off, they print a clickable name link in chat instead.
-- Blizzard's chat box opened from a click of ours (ChatFrameUtil.SendTell)
-- leaves the chat's active edit box written by our code, and Blizzard's chat
-- then fails on it with "execution tainted by 'LFGForever'" until /reload.
-- Our popup whispers with C_ChatInfo.SendChatMessage and touches no chat
-- frame. .claude/rules/whisper-popup.md

local _, root = ...
local LFGF = root.WildGroups
local L = LFGF.L

LFGF.WHISPER_POPUP = "LFGFOREVER_WHISPER"

-- As wide as the player note popups (core/playernotes.lua).
local WHISPER_POPUP_EDITBOX_WIDTH = 350

--- The box's text with its ends trimmed, or nil when nothing is left.
local function TypedText(dialog)
	local text = dialog:GetEditBox():GetText():match("^%s*(.-)%s*$")
	if text == "" then
		return nil
	end
	return text
end

--- Sends what the box holds to the player the popup was opened for. Answers
--- true to keep the popup open: while chat is locked down (a boss fight, a
--- restricted map) nothing can be sent, so the text stays for a later Send.
--- An empty box sends nothing and lets the popup close. Text past one chat
--- message (255 bytes: a letter outside English takes two or more) goes as
--- several whispers, the words kept whole (LFGF.ChatMessages, core/main.lua).
local function Send(dialog, data)
	local text = TypedText(dialog)
	if text == nil then
		return false
	end
	if LFGF.ChatLockedDown() then
		LFGF.Print(L.WHISPER_POPUP_SEND_LOCKED)
		return true
	end
	for _, piece in ipairs(LFGF.ChatMessages(text)) do
		LFGF.Whisper(data.key, piece)
	end
	return false
end

-- Blizzard's own words: the prompt is the chat box's "Tell <name>: " and the
-- button Blizzard's Send. text = "" has Blizzard show the first argument as it
-- is (GameDialog.lua:121), so the prompt is formatted here, the name's |
-- doubled so it shows as itself.
StaticPopupDialogs[LFGF.WHISPER_POPUP] = {
	text = "",
	button1 = L.WHISPER_POPUP_SEND,
	button2 = L.CANCEL,
	hasEditBox = 1,
	-- One chat message's worth of letters. Set always: the popup frames are
	-- shared, and a dialog with no limit inherits the last one's
	-- (GameDialog.lua:248-251).
	maxLetters = LFGF.CHAT_MESSAGE_MAX_BYTES,
	editBoxWidth = WHISPER_POPUP_EDITBOX_WIDTH,

	-- Runs inside LFGF.ShowPopup: the cursor in the box on every open.
	-- Blizzard has already emptied it, on the last hide (StaticPopup_OnHide,
	-- StaticPopup.lua:647-653), and hides a shown popup of the same kind
	-- before reusing it (:380-384).
	OnShow = function(dialog)
		dialog:GetEditBox():SetFocus()
	end,

	-- Send. Blizzard hides the popup unless this answers true
	-- (StaticPopup.lua:729-731).
	OnAccept = function(dialog, data)
		return Send(dialog, data)
	end,

	-- Enter sends too. Blizzard calls this with the box and the dialog's data
	-- (SharedTemplates.lua:44-52), and hides nothing itself, so the popup is
	-- hidden here, as Blizzard's own dialogs do (GameDialogDefs.lua:229-236).
	EditBoxOnEnterPressed = function(editBox, data)
		local dialog = editBox:GetParent()
		if not Send(dialog, data) then
			dialog:Hide()
		end
	end,

	-- Escape in the box closes the popup -- Blizzard's own helper
	-- (StaticPopup.lua:152-154).
	EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,

	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
}

--- Opens the whisper popup for a player. Answers false, opening nothing, for a
--- name LFGF.PlayerKey cannot key (none, blank, hidden); the whisper goes to
--- the key, so the link form "Firstname-Surname" is whispered as "Firstname
--- Surname". A second popup takes the first one's place (StaticPopup_Show
--- reuses a shown dialog of the same kind; WildGroups's own popup in Gamepad
--- UI shows one at a time).
function LFGF.ShowWhisperPopup(name)
	local key = LFGF.PlayerKey(name)
	if key == nil then
		return false
	end
	-- The chat box's prompt ends in a space before the box; the popup's line
	-- stands alone, so the space is dropped.
	local prompt = L.WHISPER_POPUP_PROMPT_FORMAT:format(LFGF.ShownName(key)):gsub("%s+$", "")
	LFGF.ShowPopup(LFGF.WHISPER_POPUP, prompt, nil, { key = key })
	return true
end

--- Opens a whisper to a player: WildGroups's popup while "Whisper in a popup"
--- is on (LFGF.WhisperInPopup, read on every call), otherwise a clickable name
--- link in chat (LFGF.PrintWhisperLink, core/main.lua), so no chat box opens
--- from our code. Answers false, opening neither, for a name the popup could
--- not key.
function LFGF.OpenWhisper(name)
	if LFGF.PlayerKey(name) == nil then
		return false
	end
	if LFGF.WhisperInPopup() then
		return LFGF.ShowWhisperPopup(name)
	end
	LFGF.PrintWhisperLink(name)
	return true
end
