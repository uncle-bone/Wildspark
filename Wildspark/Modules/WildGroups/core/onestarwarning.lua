-- LFGForever -- core/onestarwarning.lua
--
-- The popup that warns when a player you rated 1 star is in your group,
-- whether they joined you or you joined them. core/recentparty.lua calls
-- LFGF.ShowOneStarWarning for each such join, beside its chat line. The
-- author's decisions are in .claude/rules/one-star-warning-popup.md:
--   * Blizzard's own popup, the one Save new filter and Clear player rating
--     use, with no icon and its own text empty: Send to chat and Okay are its
--     buttons;
--   * above them a frame of ours: what happened, in gold; one page per
--     player, in labelled rows: the class icon and the name in the class's
--     colour, the three rating stars (a click saves a new rating at once),
--     the note; "Don't show this again"; Blizzard's page arrows for several
--     players;
--   * never opened in combat; turned off by its setting, which its checkbox
--     writes;
--   * while it is open, a new 1-star joiner is a new last page, and the pages
--     are a snapshot: a player who leaves keeps theirs. Only the stars follow
--     the saved rating;
--   * once it closes, every player it listed opens it no more until /reload.

local _, root = ...
local LFGF = root.WildGroups

local L = LFGF.L

LFGF.ONE_STAR_WARNING_POPUP = "LFGFOREVER_ONE_STAR_WARNING"

-------------------------------------------------------
---------- The page frame
-------------------------------------------------------
-- The frame Blizzard puts under the popup's own text, the buttons 9 under it
-- (LFGF.ShowPopup's fifth argument, as StaticPopup_Show's; GameDialog.lua,
-- SetupInsertedFrame and SetupElementAnchoring). It is as wide as the two
-- buttons and the gap between them, so its left and right edges are theirs.
-- Everything in it starts at the left edge: the title, a rule, the Player,
-- Rating and Note rows, a rule, then the checkbox with the arrows at the
-- right. It is as tall as its tallest page, so turning a page never moves the
-- buttons.
--
-- Blizzard's buttons are 120 wide at least (Mainline/GameDialog.lua,
-- GetButtonSizeInfo), WildGroups's own popup's 128 (core/popup.lua), both
-- with 10 between. A pair of long translated labels can be wider than the
-- popup's text, so the frame stops at that (GameDialog.lua,
-- GetDesiredTextWidth).
local BUTTON_GAP = 10
local MIN_WIDTH = 120 + BUTTON_GAP + 120
local MAX_WIDTH = 290
local ROW_GAP = 6
local ROW_HEIGHT = 18
local CLASS_ICON_SIZE = 18
local CLASS_ICON_GAP = 6
-- About as high as the text beside them, by the author's decision: smaller
-- than the Player ratings tab's, the same 40 x 36 art (core/ratingstars.lua).
local STAR_WIDTH, STAR_HEIGHT = 14, 13
local LABEL_GAP = 10
-- UI-LFG-DividerLine's own height (AtlasInfo.lua).
local RULE_HEIGHT = 4
-- The checkbox and the arrows, from their templates' 32, so they share a row
-- no taller than the others. Their art starts a little inside them, so they
-- reach past the edges by as much.
local CONTROL_SIZE = 24
local CONTROL_OVERHANG = 3
-- UICheckButtonTemplate's label starts 2 inside the box's right edge
-- (CheckButtonTemplates.xml:54-57).
local CHECK_LABEL_X = -2
-- PagingControlsCenteredTemplate's own spacing (Blizzard_PagingControls.xml).
local PAGER_SPACING = 5

-- Send to chat writes in English, as every message WildGroups sends to other
-- players does (lfgforever-code-style.md, Text), after WildGroups's name, as
-- its chat lines start (LFGF.Print).
local SEND_FORMAT = "%s: I rated %s 1 star."
local SEND_NOTE_PREFIX = " Note: "

-- Our frame, built on the first warning and handed to every popup.
local page
-- Blizzard's popup showing it, nil while it is closed. Only this popup's own
-- dialog runs its OnHide, so OnHide forgets it whichever it is.
local openDialog
-- The pages, in join order: { key, name, icon, note, guid, sent }, each a
-- snapshot of the player as they joined. Started afresh when the popup opens,
-- right before its first page is added, so never empty once a warning was
-- shown; the arrows keep the current page among them
-- (PagingControlsMixin:SetMaxPages).
local entries = {}
-- The keys of every player a closed popup listed, true each: kept in memory
-- only, so until /reload or logout.
local dismissed = {}
-- The frame's width, and where its rows' values start.
local width = MIN_WIDTH
local valueX

local function CurrentEntry()
	return entries[page.Pager:GetCurrentPage()]
end

--- Light the page's stars at the player's saved rating, none for a cleared
--- one: they show what is saved, not what it was at the join.
local function DrawStars()
	page.Stars.rating = LFGF.PlayerRating(CurrentEntry().key)
	LFGF.LightRatingStars(page.Stars, page.Stars.rating)
end

--- Write a page's note: its words, or "No note" in grey.
local function DrawNote(entry)
	page.Note:SetText(entry.note or "")
	page.Note:SetShown(entry.note ~= nil)
	page.NoNote:SetShown(entry.note == nil)
end

--- Show the current page, and grey Send to chat once that player's rating was
--- sent. Blizzard enables the button again for the next popup that takes the
--- frame (GameDialog.lua, SetupButtons).
local function Draw()
	local entry = CurrentEntry()
	local nameX = valueX
	page.ClassIcon:SetShown(entry.icon ~= nil)
	if entry.icon then
		page.ClassIcon:SetAtlas(entry.icon)
		nameX = nameX + CLASS_ICON_SIZE + CLASS_ICON_GAP
	end
	page.Name:SetPoint("LEFT", page.PlayerRow, "LEFT", nameX, 0)
	LFGF.SetClampedText(page.Name, entry.name, width - nameX)
	DrawStars()
	DrawNote(entry)
	if openDialog then
		openDialog:GetButton1():SetEnabled(not entry.sent)
	end
end

--- Whether the checkbox, its words and the arrows fit on one row.
local function ArrowsFitBesideCheck()
	local check = CONTROL_SIZE + CHECK_LABEL_X + page.DontShow.Text:GetStringWidth()
	local pager = 2 * (CONTROL_SIZE + PAGER_SPACING) + page.Pager.PageText:GetStringWidth()
	return check + LABEL_GAP + pager <= width + 2 * CONTROL_OVERHANG
end

--- Size the frame: as wide as `width`, and tall enough for its tallest page,
--- so it keeps one height (and the popup's buttons one place) whichever page
--- shows. Then draw the current one. Every string measured is our own, never
--- a secret.
local function Layout()
	local paged = #entries > 1
	page.Pager:SetMaxPages(#entries)
	page.Pager:SetShown(paged)

	page:SetWidth(width)
	for _, part in ipairs({ page.Title, page.TopRule, page.PlayerRow, page.RatingRow, page.BottomRule }) do
		part:SetWidth(width)
	end
	page.Note:SetWidth(width - valueX)
	page.NoNote:SetWidth(width - valueX)

	local bottom, pagerY = CONTROL_SIZE, 0
	if paged and not ArrowsFitBesideCheck() then
		bottom, pagerY = 2 * CONTROL_SIZE, CONTROL_SIZE
	end
	page.Pager:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", CONTROL_OVERHANG, pagerY)
	page.BottomRule:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, bottom + ROW_GAP)

	local noteHeight = page.NoteLabel:GetStringHeight()
	for _, entry in ipairs(entries) do
		DrawNote(entry)
		local shown = entry.note and page.Note or page.NoNote
		noteHeight = math.max(noteHeight, shown:GetStringHeight())
	end
	page:SetHeight(page.Title:GetStringHeight() + ROW_GAP + RULE_HEIGHT + ROW_GAP
		+ ROW_HEIGHT + ROW_GAP + ROW_HEIGHT + ROW_GAP + noteHeight + ROW_GAP
		+ RULE_HEIGHT + ROW_GAP + bottom)
	Draw()
end

--- Lay the frame out as wide as the open popup's two buttons, which the popup
--- sizes to their labels only as it shows, then the popup around it.
local function FitToButtons()
	local left, right = LFGF.ReadableNumbers(openDialog:GetButton1():GetWidth(),
		openDialog:GetButton2():GetWidth())
	width = MIN_WIDTH
	if left then
		width = math.max(MIN_WIDTH, math.min(MAX_WIDTH, left + BUTTON_GAP + right))
	end
	Layout()
	openDialog:Resize()
end

--- Send the current page's player to party or raid chat: "WildGroups: I rated
--- Arin Vale 1 star." and their note as it is now. Nothing, and a chat line
--- saying why, for a player no longer rated 1 star, solo, or while chat is
--- locked down. Blizzard's popup buttons play no sound of their own.
local function SendCurrent()
	LFGF.PlayClick()
	local entry = CurrentEntry()
	if LFGF.PlayerRating(entry.key) ~= 1 then
		LFGF.Print(L.ONE_STAR_WARNING_NOT_ONE_STAR_FORMAT:format(LFGF.ShownName(entry.key)))
		return
	end
	local chatType = LFGF.GroupChatType()
	if chatType == nil then
		LFGF.Print(L.ONE_STAR_WARNING_SEND_SOLO)
		return
	end
	if LFGF.ChatLockedDown() then
		LFGF.Print(L.ONE_STAR_WARNING_SEND_LOCKED)
		return
	end

	-- A | typed in the note box comes back from it as ||, which is what the
	-- chat box sends for one too (LFGF.ShownNote).
	local message = SEND_FORMAT:format(LFGF.TITLE, entry.key)
	local note = LFGF.PlayerNote(entry.key)
	if note ~= nil then
		message = message .. SEND_NOTE_PREFIX .. LFGF.ShownNote(note)
	end
	for _, piece in ipairs(LFGF.ChatMessages(message)) do
		C_ChatInfo.SendChatMessage(piece, chatType)
	end
	entry.sent = true
	Draw()
end

--- A star clicked: the page's player is rated at once, and the popup stays
--- open. Never the Rate a player popup for a note, which would take this
--- one's place.
local function StarOnClick(star)
	local entry = CurrentEntry()
	LFGF.SetPlayerRating(entry.key, star.index, entry.guid)
	LFGF.PlayClick()
end

--- One of the frame's texts, starting at its left edge.
local function CreateText(font, text)
	local fontString = page:CreateFontString(nil, "ARTWORK", font)
	fontString:SetJustifyH("LEFT")
	fontString:SetText(text or "")
	return fontString
end

--- Blizzard's own section rule, as the Filters tab's (filterpanel_shared.lua).
local function CreateRule()
	local rule = page:CreateTexture(nil, "ARTWORK")
	rule:SetAtlas("UI-LFG-DividerLine", false)
	rule:SetHeight(RULE_HEIGHT)
	return rule
end

--- A row of ROW_HEIGHT under `above`, its gold label at the left edge,
--- centred on what the row holds.
local function CreateRow(above, text)
	local row = CreateFrame("Frame", nil, page)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -ROW_GAP)
	local label = CreateText("GameFontNormal", text)
	label:SetPoint("LEFT", row, "LEFT", 0, 0)
	return row, label
end

local function Build()
	page = CreateFrame("Frame")
	page:Hide()

	page.Title = CreateText("GameFontNormal", L.ONE_STAR_WARNING_TITLE)
	page.Title:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	page.TopRule = CreateRule()
	page.TopRule:SetPoint("TOPLEFT", page.Title, "BOTTOMLEFT", 0, -ROW_GAP)
	page.BottomRule = CreateRule()

	page.PlayerRow, page.PlayerLabel = CreateRow(page.TopRule, L.ONE_STAR_WARNING_PLAYER)
	page.RatingRow, page.RatingLabel = CreateRow(page.PlayerRow, L.ONE_STAR_WARNING_RATING)
	-- The note can take several lines, so its label sits at its first.
	page.NoteLabel = CreateText("GameFontNormal", L.ONE_STAR_WARNING_NOTE)
	page.NoteLabel:SetPoint("TOPLEFT", page.RatingRow, "BOTTOMLEFT", 0, -ROW_GAP)
	valueX = LABEL_GAP + math.max(page.PlayerLabel:GetStringWidth(),
		page.RatingLabel:GetStringWidth(), page.NoteLabel:GetStringWidth())

	page.ClassIcon = page:CreateTexture(nil, "ARTWORK")
	page.ClassIcon:SetSize(CLASS_ICON_SIZE, CLASS_ICON_SIZE)
	page.ClassIcon:SetPoint("LEFT", page.PlayerRow, "LEFT", valueX, 0)
	page.Name = CreateText("GameFontHighlight")
	page.Name:SetWordWrap(false)

	page.Stars = LFGF.CreateRatingStars(page, StarOnClick, STAR_WIDTH, STAR_HEIGHT)
	page.Stars:SetPoint("LEFT", page.RatingRow, "LEFT", valueX, 0)
	EventRegistry:RegisterCallback(LFGF.EVENT_PLAYER_RATING_CHANGED, DrawStars, page)

	page.Note = CreateText("GameFontHighlight")
	page.Note:SetPoint("TOPLEFT", page.RatingRow, "BOTTOMLEFT", valueX, -ROW_GAP)
	-- A word longer than the column, a web address say, breaks instead of
	-- being cut.
	page.Note:SetNonSpaceWrap(true)
	page.NoNote = CreateText("GameFontDisable", L.ONE_STAR_WARNING_NO_NOTE)
	page.NoNote:SetPoint("TOPLEFT", page.RatingRow, "BOTTOMLEFT", valueX, -ROW_GAP)

	-- Blizzard's paging control. Its OnPageChanged call
	-- (PagingControlsMixin:SetCurrentPage) reaches this frame, its parent. A
	-- plain "1 / 2": the control's own text reads "Page 1/2". UpdateControls
	-- lays it out again at the new sizes.
	page.Pager = CreateFrame("Frame", nil, page, "PagingControlsCenteredTemplate")
	page.Pager.currentPageWithMaxText = "%d / %d"
	page.Pager.nextPageSound = SOUNDKIT.IG_ABILITY_PAGE_TURN
	page.Pager.prevPageSound = SOUNDKIT.IG_ABILITY_PAGE_TURN
	page.Pager.PrevPageButton:SetSize(CONTROL_SIZE, CONTROL_SIZE)
	page.Pager.NextPageButton:SetSize(CONTROL_SIZE, CONTROL_SIZE)
	page.Pager.PageText:SetHeight(CONTROL_SIZE)
	page.Pager:UpdateControls()
	page.Pager:Hide()
	function page:OnPageChanged()
		Draw()
	end

	-- The box's click reaches over its label (SetHitRectInsets, the
	-- addon_elements skill's way).
	local check = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
	check:SetSize(CONTROL_SIZE, CONTROL_SIZE)
	check:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", -CONTROL_OVERHANG, 0)
	check.Text:SetText(L.ONE_STAR_WARNING_DONT_SHOW)
	check:SetHitRectInsets(0, -check.Text:GetStringWidth(), 0, 0)
	check:SetScript("OnClick", function(self)
		LFGF.SaveValue("warnAboutOneStarPlayers", not self:GetChecked())
		LFGF.PlayClick()
	end)
	page.DontShow = check
end

-------------------------------------------------------
---------- The popup
-------------------------------------------------------
-- Defined once, at file scope: StaticPopupDialogs is a shared registry.
--   * text "": Blizzard shows the first argument as it is (GameDialog.lua,
--     the Default text setup), and it is empty too. Blizzard centres its own
--     text, and ours starts at the left edge, so all of it is in the page;
--   * no icon (no showAlert or customAlertIcon), so the popup is Blizzard's
--     default 320 wide, as Save new filter's (Mainline/GameDialog.lua,
--     GetInitialWidth);
--   * OnAccept answers true, so Send to chat keeps the popup open
--     (StaticPopup.lua, StaticPopup_OnClick: `hide = not OnAccept(...)`);
--     Okay has no handler and closes it, as Escape does;
--   * OnHide runs however it closes (StaticPopup.lua, StaticPopup_OnHide), so
--     every player on its pages is remembered there, whichever page showed;
--   * Blizzard plays the popup's open and close sounds (GameDialog.lua,
--     GameDialogMixin:OnShow / OnHide), sizes both buttons to the longer
--     label (GameDialog.lua, Resize), and hides and lets go of the page frame
--     when it closes (StaticPopup.lua, StaticPopup_OnHide).
StaticPopupDialogs[LFGF.ONE_STAR_WARNING_POPUP] = {
	text = "",
	button1 = L.ONE_STAR_WARNING_SEND,
	button2 = L.OKAY,
	OnShow = function(dialog)
		openDialog = dialog
		Draw()
	end,
	OnHide = function()
		openDialog = nil
		for _, entry in ipairs(entries) do
			dismissed[entry.key] = true
		end
	end,
	OnAccept = function()
		SendCurrent()
		return true
	end,
	hideOnEscape = 1,
	timeout = 0,
	whileDead = 1,
}

--- Warn about `name`, a player in your group, of `class` (its file name) and
--- with `guid`, each nil or a secret when not known: open the popup on their
--- page, or add a last page to the open one. Nothing while "Warn about 1-star
--- players" or Player ratings is off, in combat, for a name that cannot be
--- keyed or read, for a player not rated 1 star, for one already listed, or
--- for one a closed popup listed since the last /reload.
function LFGF.ShowOneStarWarning(name, class, guid)
	if not LFGF.WarnAboutOneStarPlayers() or InCombatLockdown() then
		return
	end
	-- PlayerRatingFor answers nil for a nil key, and nothing while Player
	-- ratings is off.
	local key = LFGF.PlayerKey(name)
	if LFGF.PlayerRatingFor(key) ~= 1 or dismissed[key] then
		return
	end
	-- A closed popup keeps no pages, so it opens with this one alone, and
	-- Layout's SetMaxPages(1) brings the arrows back to page 1
	-- (PagingControlsMixin:SetMaxPages).
	if openDialog == nil then
		entries = {}
	end
	for _, entry in ipairs(entries) do
		if entry.key == key then
			return
		end
	end

	if not page then
		Build()
	end
	-- White, the font's own colour, for a class not known.
	local shown = LFGF.ShownName(key)
	local colour = LFGF.ClassColor(class)
	if colour then
		shown = colour:WrapTextInColorCode(shown)
	end
	local note = LFGF.PlayerNoteFor(key)
	table.insert(entries, {
		key = key,
		name = shown,
		icon = LFGF.ClassIconAtlas(class),
		note = note and LFGF.ShownNote(note),
		guid = guid,
	})
	-- A page arrives only while the setting is on, so the box is unticked,
	-- even one the settings page turned back on while it was ticked.
	page.DontShow:SetChecked(false)
	if openDialog == nil then
		-- Blizzard places the popup's parts around the frame as it shows it.
		Layout()
		LFGF.ShowPopup(LFGF.ONE_STAR_WARNING_POPUP, "", nil, nil, page)
	end
	-- Still nil when Blizzard had no popup frame left to show it in.
	if openDialog then
		FitToButtons()
	end
end
