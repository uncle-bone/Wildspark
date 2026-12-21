-- LFGForever -- core/ratingsexport.lua
--
-- Export and Import ratings and notes: the settings page's two rows in the
-- Player ratings section (core/settings.lua). Export puts every rating and
-- note of the account into one string, shown in a copy box; Import reads such
-- a string from a box and adds the ratings and notes you do not have yet.
-- .claude/rules/ratings-export-import.md
local _, root = ...
local LFGF = root.WildGroups
-- Every word this file shows, from core/locale.lua (loaded first).
local L = LFGF.L

-------------------------------------------------------
---------- The string
-------------------------------------------------------
-- THE AUTHOR'S DECISIONS (2026-12-16), .claude/rules/ratings-export-import.md:
-- a compact string holding ratings AND notes, and only each player's name,
-- stars and note text (no GUID, no time). It is Blizzard's own pipeline on
-- this client, as the cooldown viewer's layouts are shared: the table in CBOR,
-- compressed, then Base64 (C_EncodingUtil, EncodingUtilDocumentation.lua),
-- after "LFGF1:", whose number says how to read the rest. The author's probe
-- (2026-12-16) brought such a string back as the same table, and showed that
-- garbage handed to DecodeBase64, DecompressString or DeserializeCBOR raises
-- an error; so every call goes through pcall, and an answer of nothing
-- (MayReturnNothing) counts as a failure too.

local STRING_PREFIX = "LFGF"
local STRING_VERSION = 1

--- The longest string, in letters (Base64 is ASCII, so bytes): a popup box
--- held 100,000 in the author's probe (2026-12-16). Export refuses a longer
--- string, and Import's box takes no more.
local MAX_LETTERS = 100000

--- The most bytes a string may hold once decompressed. Export refuses more,
--- and Import never reads more: a short string can unpack to a great deal.
local MAX_BYTES = 2000000

--- `fn(...)`'s answer when it is a string, or nil when it raised an error or
--- answered anything else.
local function StringFrom(fn, ...)
	local ok, answer = pcall(fn, ...)
	if ok and type(answer) == "string" then
		return answer
	end
	return nil
end

--- Every rating and note of the account, by LFGF.PlayerRating's and
--- LFGF.PlayerNote's rules, so a record the lists would not read is left out:
--- { [key] = stars }, { [key] = note }, and how many of each.
local function Collected()
	local ratings, notes = {}, {}
	local ratingCount, noteCount = 0, 0
	local savedRatings = LFGF.SavedValue("playerRatings")
	if type(savedRatings) == "table" then
		for key in pairs(savedRatings) do
			local rating = type(key) == "string" and LFGF.PlayerRating(key) or nil
			if rating ~= nil then
				ratings[key] = rating
				ratingCount = ratingCount + 1
			end
		end
	end
	local savedNotes = LFGF.SavedValue("playerNotes")
	if type(savedNotes) == "table" then
		for key in pairs(savedNotes) do
			local note = type(key) == "string" and LFGF.PlayerNote(key) or nil
			if note ~= nil then
				notes[key] = note
				noteCount = noteCount + 1
			end
		end
	end
	return ratings, notes, ratingCount, noteCount
end

--- The string for `ratings` and `notes`, or nil when they do not fit in one
--- (past MAX_BYTES before compressing, or MAX_LETTERS after) or a step fails.
local function ExportString(ratings, notes)
	local cbor = StringFrom(C_EncodingUtil.SerializeCBOR, { r = ratings, n = notes })
	if cbor == nil or #cbor > MAX_BYTES then
		return nil
	end
	-- Zlib, not the default Deflate: its checksum makes a damaged paste fail
	-- to decompress instead of reading as something else.
	local packed = StringFrom(C_EncodingUtil.CompressString, cbor, Enum.CompressionMethod.Zlib)
	if packed == nil then
		return nil
	end
	local encoded = StringFrom(C_EncodingUtil.EncodeBase64, packed)
	if encoded == nil then
		return nil
	end
	local text = STRING_PREFIX .. STRING_VERSION .. ":" .. encoded
	if #text > MAX_LETTERS then
		return nil
	end
	return text
end

--- What a pasted string holds: "ok" and its ratings and notes tables (either
--- may be empty); "newer" for a string from a later WildGroups, not read; or
--- "notOurs". Every space and line break is dropped first, as a paste through
--- chat may carry them.
local function ReadString(text)
	text = string.gsub(text, "%s", "")
	local version, encoded = string.match(text, "^" .. STRING_PREFIX .. "(%d+):(.*)$")
	if version == nil then
		return "notOurs"
	end
	version = tonumber(version)
	if version > STRING_VERSION then
		return "newer"
	end
	if version ~= STRING_VERSION or encoded == "" then
		return "notOurs"
	end
	local packed = StringFrom(C_EncodingUtil.DecodeBase64, encoded)
	if packed == nil then
		return "notOurs"
	end
	local cbor = StringFrom(C_EncodingUtil.DecompressString, packed, Enum.CompressionMethod.Zlib)
	if cbor == nil or #cbor > MAX_BYTES then
		return "notOurs"
	end
	local ok, value = pcall(C_EncodingUtil.DeserializeCBOR, cbor)
	if not ok or type(value) ~= "table" then
		return "notOurs"
	end
	local ratings, notes = value.r, value.n
	if (ratings ~= nil and type(ratings) ~= "table") or (notes ~= nil and type(notes) ~= "table") then
		return "notOurs"
	end
	return "ok", ratings or {}, notes or {}
end

-------------------------------------------------------
---------- What an import adds
-------------------------------------------------------
-- "Keep yours, add the rest" (the author's decision): a player you rated
-- keeps your stars, a player you wrote a note on keeps your note, ratings and
-- notes decided apart. Every entry is checked first, because a string is
-- anyone's text.

--- How many UTF-8 characters `text` holds: every byte that does not continue
--- a character starts one.
local function Letters(text)
	return select(2, string.gsub(text, "[^\128-\191]", ""))
end

--- The key a string's name is saved under, as every list keys it
--- (LFGF.PlayerKey), or nil for a name that cannot be one: not text, blank,
--- holding a | or a control character, or longer than any player's name.
local function ImportKey(name)
	if type(name) ~= "string" or string.find(name, "[%c|]") then
		return nil
	end
	local key = LFGF.PlayerKey(name)
	if key == nil or Letters(key) > LFGF.PLAYER_NAME_MAX_LETTERS then
		return nil
	end
	return key
end

--- The string names of `entries`, sorted, so that of two names keyed alike
--- ("Water Boi" and "Water-Boi") the same one wins whatever order the string
--- lists them in.
local function SortedNames(entries)
	local names = {}
	for name in pairs(entries) do
		if type(name) == "string" then
			table.insert(names, name)
		end
	end
	table.sort(names)
	return names
end

--- What importing `ratings` and `notes` would do, read against what is saved
--- now: the new ratings and notes, by key, and how many are new and how many
--- are kept as yours.
local function ImportPlan(ratings, notes)
	local plan = { ratings = {}, notes = {}, newRatings = 0, newNotes = 0, keptRatings = 0, keptNotes = 0 }

	local seen = {}
	for _, name in ipairs(SortedNames(ratings)) do
		local key, stars = ImportKey(name), ratings[name]
		if key ~= nil and not seen[key] and (stars == 1 or stars == 2 or stars == 3) then
			seen[key] = true
			if LFGF.PlayerRating(key) == nil then
				plan.ratings[key] = stars
				plan.newRatings = plan.newRatings + 1
			else
				plan.keptRatings = plan.keptRatings + 1
			end
		end
	end

	seen = {}
	for _, name in ipairs(SortedNames(notes)) do
		local key, text = ImportKey(name), notes[name]
		local note = key ~= nil and not seen[key] and type(text) == "string" and LFGF.CleanPlayerNote(text) or ""
		if note ~= "" then
			seen[key] = true
			if LFGF.PlayerNote(key) == nil then
				plan.notes[key] = note
				plan.newNotes = plan.newNotes + 1
			else
				plan.keptNotes = plan.keptNotes + 1
			end
		end
	end

	return plan
end

-------------------------------------------------------
---------- Export
-------------------------------------------------------

LFGF.EXPORT_RATINGS_POPUP = "LFGFOREVER_EXPORT_RATINGS"

-- The shared copy box (core/main.lua): the string selected for Ctrl+C,
-- read-only, Close and Escape. Its text is "", so Blizzard shows the first
-- argument as given (GameDialog.lua, the Default text setup) and the counts
-- are formatted here.
StaticPopupDialogs[LFGF.EXPORT_RATINGS_POPUP] = LFGF.CopyBoxDialog("", MAX_LETTERS)

--- Open the Export popup: the string of every rating and note, counted and
--- made afresh, with the counts and the warning that your notes go with it;
--- or, with an empty box, that they are too many for one string. Opens with
--- nothing saved too (0 and 0), and whatever the Player ratings setting says.
--- Works in combat: it only reads the saved table.
function LFGF.ShowExportRatings()
	local ratings, notes, ratingCount, noteCount = Collected()
	local text = ExportString(ratings, notes)
	if text == nil then
		LFGF.ShowPopup(LFGF.EXPORT_RATINGS_POPUP, L.EXPORT_RATINGS_TOO_MANY, nil, "")
		return
	end
	LFGF.ShowPopup(LFGF.EXPORT_RATINGS_POPUP, L.EXPORT_RATINGS_POPUP_FORMAT:format(ratingCount, noteCount), nil, text)
end

-------------------------------------------------------
---------- Import
-------------------------------------------------------
-- Blizzard's popup with one box. The line above the box, the popup's second
-- line (SubText, shown because the dialog defines `subText`), says as you
-- paste what would be added and what kept, or in red why nothing can be; and
-- Import is on only for a string with something new. The line keeps the room
-- of its longest text from the moment the popup opens, so the popup never
-- changes size while you paste: My filters' overwrite warning's way
-- (core/filterpanel_shared.lua, .claude/rules/my-filters.md), Resize before
-- counting and after a change. Import checks the string again, since a rating
-- may have been given meanwhile.
--
-- TAINT: nothing new. With Gamepad UI off, StaticPopup_Show runs from our
-- click, so Blizzard's Init and Resize run in our call for this popup, as for
-- My filters'; with it on, LFGF.ShowPopup shows WildGroups's own popup
-- (core/popup.lua). What we keep about the dialog is in weak tables of ours,
-- never on Blizzard's frame.

LFGF.IMPORT_RATINGS_POPUP = "LFGFOREVER_IMPORT_RATINGS"

local keptLines = setmetatable({}, { __mode = "k" })   -- dialog -> lines kept
local shownLine = setmetatable({}, { __mode = "k" })   -- dialog -> the text last shown

--- Red, Blizzard's error colour, generated at load from the client's colour
--- table; plain text if it is ever missing.
local function Red(text)
	if RED_FONT_COLOR then
		return RED_FONT_COLOR:WrapTextInColorCode(text)
	end
	return text
end

--- How many lines `text` takes on `line`. GetNumLines is
--- SecretWhenAnchoringSecret (SimpleFontStringAPIDocumentation.lua); our own
--- text never is, but an unreadable answer counts as one line.
local function LinesOf(line, text)
	line:SetText(text)
	local lines = LFGF.ReadableNumbers(line:GetNumLines())
	return math.max(lines or 1, 1)
end

--- The new and kept counts, as the line shows them.
local function CountsLine(plan)
	local line = L.IMPORT_RATINGS_NEW_FORMAT:format(plan.newRatings, plan.newNotes)
	if plan.keptRatings + plan.keptNotes > 0 then
		line = line .. "\n" .. L.IMPORT_RATINGS_KEPT_FORMAT:format(plan.keptRatings, plan.keptNotes)
	end
	return line
end

--- What the line says for the box's `text`, nil for a blank box, and whether
--- Import may be clicked.
local function LineFor(text)
	if not string.find(text, "%S") then
		return nil, false
	end
	local state, ratings, notes = ReadString(text)
	if state == "newer" then
		return Red(L.IMPORT_RATINGS_NEWER), false
	end
	if state ~= "ok" then
		return Red(L.IMPORT_RATINGS_NOT_OURS), false
	end
	local plan = ImportPlan(ratings, notes)
	if plan.newRatings + plan.newNotes == 0 then
		return Red(L.IMPORT_RATINGS_NOTHING_NEW), false
	end
	return CountsLine(plan), true
end

--- Count the lines to keep: the most any of the line's texts takes, with the
--- counts at their widest.
local function ReserveLines(dialog)
	local most = 1
	local widest = { newRatings = 99999, newNotes = 99999, keptRatings = 99999, keptNotes = 99999 }
	for _, text in ipairs({
		Red(L.IMPORT_RATINGS_NOT_OURS),
		Red(L.IMPORT_RATINGS_NEWER),
		Red(L.IMPORT_RATINGS_NOTHING_NEW),
		CountsLine(widest),
	}) do
		most = math.max(most, LinesOf(dialog.SubText, text))
	end
	keptLines[dialog] = most
end

--- The line and Import, both following what the box holds. The line is padded
--- to the kept lines; Resize only when it changed.
local function UpdateImport(dialog)
	local line = dialog.SubText
	local said, importable = LineFor(dialog:GetEditBox():GetText())
	local text, used = " ", 1
	if said then
		text, used = said, LinesOf(line, said)
	end
	text = text .. string.rep("\n ", (keptLines[dialog] or 1) - used)
	line:SetText(text)
	if shownLine[dialog] ~= text then
		shownLine[dialog] = text
		dialog:Resize()
	end
	dialog:GetButton1():SetEnabled(importable)
end

--- Add what the box's string holds that you do not have, print how many, and
--- answer false so the popup closes; or, with nothing to add by now, show why
--- and answer true, which keeps it open (StaticPopup_OnClick, StaticPopup.lua).
--- The notes go first, so every rating listener finds both saved.
local function ImportFromPopup(dialog)
	local state, ratings, notes = ReadString(dialog:GetEditBox():GetText())
	local plan = state == "ok" and ImportPlan(ratings, notes) or nil
	if plan == nil or plan.newRatings + plan.newNotes == 0 then
		UpdateImport(dialog)
		return true
	end
	local addedNotes = LFGF.AddPlayerNotes(plan.notes)
	local addedRatings = LFGF.AddPlayerRatings(plan.ratings)
	LFGF.Print(L.RATINGS_IMPORTED_FORMAT:format(addedRatings, addedNotes))
	return false
end

-- maxLetters IS REQUIRED: the box belongs to one of Blizzard's four reused
-- frames and keeps the last dialog's limit otherwise (GameDialog.lua,
-- SetupEditBox). The grey hint is Blizzard's own, shown while the box is
-- empty (editBoxInstructions, GameDialog.lua; SharedTemplates.lua).
StaticPopupDialogs[LFGF.IMPORT_RATINGS_POPUP] = {
	text = L.SETTINGS_IMPORT_RATINGS_LABEL,
	-- A blank: Blizzard then shows and lays out its second line, which holds
	-- the line above the box.
	subText = " ",
	button1 = L.IMPORT,
	button2 = L.CANCEL,
	hasEditBox = 1,
	maxLetters = MAX_LETTERS,
	editBoxWidth = LFGF.COPY_BOX_EDITBOX_WIDTH,
	editBoxInstructions = L.IMPORT_RATINGS_HINT,
	OnShow = function(dialog)
		dialog:Resize()   -- gives the second line its width before counting
		ReserveLines(dialog)
		shownLine[dialog] = nil
		local box = dialog:GetEditBox()
		box:SetText("")
		box:SetFocus()
		UpdateImport(dialog)
	end,
	OnHide = function(dialog)
		keptLines[dialog], shownLine[dialog] = nil, nil
	end,
	OnAccept = function(dialog)
		return ImportFromPopup(dialog)
	end,
	EditBoxOnTextChanged = function(box)
		UpdateImport(box:GetParent())
	end,
	EditBoxOnEnterPressed = function(box)
		local dialog = box:GetParent()
		if not ImportFromPopup(dialog) then
			dialog:Hide()
		end
	end,
	EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
	hideOnEscape = 1,
	timeout = 0,
	whileDead = 1,
}

--- Open the Import popup, its box empty. Works in combat and whatever the
--- Player ratings setting says: Import only writes the saved tables.
function LFGF.ShowImportRatings()
	LFGF.ShowPopup(LFGF.IMPORT_RATINGS_POPUP)
end
