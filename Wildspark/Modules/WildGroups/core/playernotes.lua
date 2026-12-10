-- LFGForever -- core/playernotes.lua
--
-- Player notes: a private note per player, beside the Player ratings stars.
-- This file owns what a note is (saved, read, shown) and the one popup that
-- writes it, which every Set Note opens: the Player ratings tab's, the Whispers
-- tab's and the players list's menus, and a star click while "Ask for a note
-- when rating" is on (core/playerratings.lua). The tooltips that show a note
-- call LFGF.PlayerNoteLine. .claude/rules/player-notes.md
local _, root = ...
local LFGF = root.WildGroups
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L

-------------------------------------------------------
---------- Player notes
-------------------------------------------------------
-- THE AUTHOR'S DECISIONS (2026-11-27), .claude/rules/player-notes.md: a
-- private note per player, saved account-wide like the ratings and under the
-- same key (LFGF.PlayerKey), but APART from the rating: a note needs no stars,
-- and Clear player rating keeps it. Saving an empty note deletes it. While the
-- Player ratings setting is off, no note is shown anywhere, and every note is
-- kept.

--- Blizzard's own limit for a Recent Allies note, and a Battle.net friend's
--- (SET_RECENT_ALLY_NOTE and SET_BNFRIENDNOTE, maxLetters = 127,
--- Blizzard_StaticPopup_Game/GameDialogDefs.lua), by the author's choice.
LFGF.PLAYER_NOTE_MAX_LETTERS = 127

-- One UTF-8 character: a lead byte, then its continuation bytes. Lua 5.1
-- patterns have no \x escapes, so the ranges are decimal byte escapes. The
-- forever_notes skill's cut (assets/notes/NoteText.lua, CapLetters).
local UTF8_CHAR = "[%z\1-\127\194-\244][\128-\191]*"

--- `text` cut to `letters` characters, on a character, never inside one.
local function CutToLetters(text, letters)
	local count, cut = 0, #text
	for start, char in string.gmatch(text, "()(" .. UTF8_CHAR .. ")") do
		count = count + 1
		if count > letters then
			cut = start - 1
			break
		end
		cut = start + #char - 1
	end
	return string.sub(text, 1, cut)
end

--- A player's note as it was saved (the edit box's own text), or nil when
--- nobody wrote one. `key` is LFGF.PlayerKey's. Anything else on disk (a hand
--- edit, the boolean of a removed setting) reads as no note.
function LFGF.PlayerNote(key)
	if key == nil then
		return nil
	end
	local notes = LFGF.SavedValue("playerNotes")
	if type(notes) ~= "table" then
		return nil
	end
	local record = notes[key]
	if type(record) ~= "table" or type(record.note) ~= "string" or not string.find(record.note, "%S") then
		return nil
	end
	return record.note
end

--- Save `text` as the note on the player `key` (LFGF.PlayerKey's), with their
--- GUID beside it when it can be read, and the server time: its ends trimmed,
--- cut to LFGF.PLAYER_NOTE_MAX_LETTERS on a character. An empty or blank text
--- DELETES the note. Answers whether it was taken: false, saving nothing, for
--- no key, or no text, or a text that cannot be read. `text` is an edit box's
--- GetText; no type test follows the Readable, which would hide a missing
--- guard (.claude/context/patterns-taint.md).
---
--- SAVED AS TYPED: the edit box hands a typed | back doubled, and what it gave
--- is what is kept. LFGF.ShownNote makes any note safe to show.
function LFGF.SetPlayerNote(key, text, guid)
	if key == nil then
		return false
	end
	text = LFGF.Readable(text, nil)
	if text == nil then
		return false
	end
	text = string.gsub(text, "^%s+", "")
	text = string.gsub(text, "%s+$", "")
	text = string.gsub(CutToLetters(text, LFGF.PLAYER_NOTE_MAX_LETTERS), "%s+$", "")

	local notes = LFGF.SavedValue("playerNotes")
	if text == "" then
		if type(notes) == "table" and notes[key] ~= nil then
			notes[key] = nil
			LFGF.SaveValue("playerNotes", notes)
		end
		return true
	end
	if type(notes) ~= "table" then
		notes = {}
	end
	notes[key] = { note = text, guid = LFGF.Readable(guid, nil), time = GetServerTime() }
	LFGF.SaveValue("playerNotes", notes)
	return true
end

--- The note to SHOW for a player: their saved note while the Player ratings
--- setting is on, by LFGF.PlayerKey (so the link form and a hidden name are
--- handled there), and nothing otherwise. Ready for LFGF.ShownNote.
function LFGF.PlayerNoteFor(name)
	if not LFGF.ShowPlayerRatings() then
		return nil
	end
	return LFGF.PlayerNote(LFGF.PlayerKey(name))
end

--- A note as a font string or a tooltip should be given it. IDEMPOTENT, the
--- forever_notes skill's rule (assets/notes/NoteText.lua, Safe): every || is
--- folded to | first, then every | doubled. A | typed into the edit box comes
--- back from it as || (Blizzard's own login code undoes exactly that,
--- Blizzard_GlueXML/Mainline/AccountLogin.lua:212-213), so typed text shows as
--- typed, and a | from anywhere else (a hand edit) is never read as an escape.
--- Not LFGF.ShownName, which doubles only: that would show a typed | twice.
function LFGF.ShownNote(text)
	local folded = string.gsub(text, "||", "|")
	return (string.gsub(folded, "|", "||"))
end

--- The tooltip line for `name`'s note: a gold "Note:" (Blizzard's NOTE_COLON,
--- in every client language), then the note, for a white line, by the
--- author's decision. Nothing for someone with no note, or while the Player
--- ratings setting is off. The whisper log's, the players list's and the
--- Player ratings tab's tooltips all show this one line.
function LFGF.PlayerNoteLine(name)
	local note = LFGF.PlayerNoteFor(name)
	if note == nil then
		return nil
	end
	return NORMAL_FONT_COLOR:WrapTextInColorCode(L.NOTE_COLON) .. " " .. LFGF.ShownNote(note)
end

-------------------------------------------------------
---------- The player note popup
-------------------------------------------------------
-- THE AUTHOR'S DECISIONS (2026-11-27), .claude/rules/player-notes.md: one
-- popup for a player's note, opened by a star click (while "Ask for a note
-- when rating" is on) and by Set Note in all three lists' menus. Built like
-- Clear player rating's (core/playerratings.lua), and like Blizzard's own note popups
-- (SET_RECENT_ALLY_NOTE, Blizzard_StaticPopup_Game/GameDialogDefs.lua): a
-- label naming the player, one box holding the saved note with the cursor in
-- it, Okay and Cancel.
--   * the note is OPTIONAL, so Okay is always on, and an emptied box deletes
--     the note (LFGF.SetPlayerNote);
--   * Okay or Enter saves; Cancel or Escape changes nothing;
--   * no chat line: the popup closing is the answer.
-- Nothing of ours is put on Blizzard's shared buttons: with no reason to give,
-- Okay needs no tooltip (LFGF.HookPopupOkayTooltip).

LFGF.PLAYER_NOTE_POPUP = "LFGFOREVER_PLAYER_NOTE"

-- Blizzard's own note popups' width (SET_RECENT_ALLY_NOTE, SET_BNFRIENDNOTE).
local PLAYER_NOTE_EDITBOX_WIDTH = 350

--- Save what the box holds as the note the popup was opened for.
local function SaveNoteFromPopup(dialog, data)
	LFGF.SetPlayerNote(data.key, dialog:GetEditBox():GetText(), data.guid)
end

-- Defined once, at file scope: StaticPopupDialogs is a shared registry.
--   * text "": the label is formatted HERE, with the name doubled where it
--     holds a |, and handed over as the first argument, which Blizzard then
--     shows as it is (GameDialog.lua, the Default text setup: `if
--     dialogInfo.text == "" then dialog.Text:SetText(text_arg1)`);
--   * maxLetters is required, not decoration: the edit box belongs to the
--     reused frame and keeps the last dialog's limit unless this one sets its
--     own (GameDialog.lua:248-251). countInvisibleLetters as Blizzard's note
--     popups set it;
--   * the cursor goes in the box in OnShow, as Blizzard's note popups do;
--     Blizzard empties the box itself when a popup hides.
StaticPopupDialogs[LFGF.PLAYER_NOTE_POPUP] = {
	text = "",
	button1 = L.OKAY,
	button2 = L.CANCEL,
	hasEditBox = 1,
	maxLetters = LFGF.PLAYER_NOTE_MAX_LETTERS,
	countInvisibleLetters = true,
	editBoxWidth = PLAYER_NOTE_EDITBOX_WIDTH,
	OnShow = function(dialog, data)
		local editBox = dialog:GetEditBox()
		editBox:SetText(LFGF.PlayerNote(data.key) or "")
		editBox:SetFocus()
	end,
	OnAccept = SaveNoteFromPopup,
	EditBoxOnEnterPressed = function(editBox, data)
		local dialog = editBox:GetParent()
		SaveNoteFromPopup(dialog, data)
		dialog:Hide()
	end,
	EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
	hideOnEscape = 1,
	timeout = 0,
	whileDead = 1,
}

--- Open the note popup for the player `key` (LFGF.PlayerKey's), whose GUID,
--- when it can be read, is saved beside the note (LFGF.SetPlayerNote reads it
--- through Readable). Nothing for no key, or while
--- the Player ratings setting is off (notes are hidden then). Opened again
--- while it shows, Blizzard reuses that dialog (StaticPopup_Show ->
--- StaticPopup_FindVisible), so what was typed for the first player is
--- dropped. Works in combat: StaticPopup_Show has no combat check.
function LFGF.ShowPlayerNote(key, guid)
	if key == nil or not LFGF.ShowPlayerRatings() then
		return
	end
	StaticPopup_Show(LFGF.PLAYER_NOTE_POPUP, L.PLAYER_NOTE_PROMPT_FORMAT:format(LFGF.ShownName(key)), nil,
		{ key = key, guid = guid })
end

--- Add Set Note for `name` to a menu: the last entry of the Player ratings
--- tab's and the Whispers tab's menus (Row.OpenMenu's addEntries) and of the
--- players list's (core/listpanel.lua). Blizzard's own word (SET_NOTE, through
--- the language strings). Nothing for a name it cannot read, or while the
--- Player ratings setting is off. The answer is nil, so the menu closes
--- (Menu.lua:2296).
function LFGF.AddSetNoteEntry(rootDescription, name, guid)
	local key = LFGF.PlayerKey(name)
	if key == nil or not LFGF.ShowPlayerRatings() then
		return
	end
	rootDescription:CreateButton(L.SET_NOTE, function()
		LFGF.ShowPlayerNote(key, guid)
	end)
end
