-- LFGForever -- core/onestarwarning.lua
--
-- The popup that warns when a player you rated 1 star is in your group,
-- whether they joined you or you joined them. core/recentparty.lua calls
-- LFGF.ShowOneStarWarning for each such join, beside its chat line. The
-- author's decisions are in .claude/rules/one-star-warning-popup.md:
--   * Blizzard's own popup, the one Save new filter and Clear player rating
--     use, with no icon: "WildGroups" in gold as its first line, Send to
--     chat and Okay as its buttons;
--   * under that line a frame of ours: one sentence per player, the name in
--     red, the note under it; Blizzard's page arrows for several players;
--     "Don't show this again";
--   * never opened in combat; turned off by its setting, which its checkbox
--     writes;
--   * while it is open, a new 1-star joiner is a new last page, and the pages
--     are a snapshot: a player who leaves, or is rated again, keeps theirs;
--   * once it closes, every player it listed opens it no more until /reload.

local _, root = ...
local LFGF = root.WildGroups

local L = LFGF.L

LFGF.ONE_STAR_WARNING_POPUP = "LFGFOREVER_ONE_STAR_WARNING"

-------------------------------------------------------
---------- The page frame
-------------------------------------------------------
-- The frame Blizzard puts right under the popup's first line, the buttons 9
-- under it (LFGF.ShowPopup's fifth argument, as StaticPopup_Show's;
-- GameDialog.lua, SetupInsertedFrame and SetupElementAnchoring), as wide as
-- Blizzard's popup text (GameDialog.lua, GetDesiredTextWidth). From the
-- top: 8, the page (the sentence, 6, the note); 6; the arrows' row when there
-- are two pages or more; the checkbox row at the bottom. It is as tall as its
-- tallest page, so turning a page never moves the buttons.
local PAGE_WIDTH = 290
local TOP_GAP = 8
local NOTE_GAP = 6
local PAGE_GAP = 6
-- The two templates' heights (Blizzard_PagingControls.xml,
-- CheckButtonTemplates.xml:51).
local PAGER_HEIGHT = 32
local CHECK_SIZE = 32
-- UICheckButtonTemplate's label starts 2 inside the box's right edge
-- (CheckButtonTemplates.xml:54-57).
local CHECK_LABEL_X = -2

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
-- The pages, in join order: { key, text, noteLine, sent }, each a snapshot
-- of the player as they joined. Started afresh when the popup opens, right
-- before its first page is added, so never empty once a warning was shown;
-- the arrows keep the current page among them (PagingControlsMixin:SetMaxPages).
local entries = {}
-- The keys of every player a closed popup listed, true each: kept in memory
-- only, so until /reload or logout.
local dismissed = {}

local function CurrentEntry()
	return entries[page.Pager:GetCurrentPage()]
end

--- Show the current page: its sentence, its note (or none), and Send to chat
--- greyed once that player's rating was sent. Blizzard enables the button
--- again for the next popup that takes the frame (GameDialog.lua,
--- SetupButtons).
local function Draw()
	local entry = CurrentEntry()
	page.Text:SetText(entry.text)
	page.Note:SetText(entry.noteLine or "")
	page.Note:SetShown(entry.noteLine ~= nil)
	if openDialog then
		openDialog:GetButton1():SetEnabled(not entry.sent)
	end
end

--- Size the frame for its tallest page, so it keeps one height (and the
--- popup's buttons one place) whichever page shows, then draw the current
--- one. Every string measured is our own, never a secret.
local function Layout()
	local paged = #entries > 1
	page.Pager:SetMaxPages(#entries)
	page.Pager:SetShown(paged)

	local tallest = 0
	for _, entry in ipairs(entries) do
		page.Text:SetText(entry.text)
		local height = page.Text:GetStringHeight()
		if entry.noteLine then
			page.Note:SetText(entry.noteLine)
			height = height + NOTE_GAP + page.Note:GetStringHeight()
		end
		tallest = math.max(tallest, height)
	end
	local bottom = CHECK_SIZE
	if paged then
		bottom = bottom + PAGER_HEIGHT
	end
	page:SetHeight(TOP_GAP + tallest + PAGE_GAP + bottom)
	Draw()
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

local function Build()
	page = CreateFrame("Frame")
	page:SetWidth(PAGE_WIDTH)
	page:Hide()

	page.Text = page:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	page.Text:SetWidth(PAGE_WIDTH)
	page.Text:SetPoint("TOP", page, "TOP", 0, -TOP_GAP)

	page.Note = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	page.Note:SetWidth(PAGE_WIDTH)
	page.Note:SetPoint("TOP", page.Text, "BOTTOM", 0, -NOTE_GAP)

	-- Blizzard's paging control, right above the checkbox row. Its
	-- OnPageChanged call (PagingControlsMixin:SetCurrentPage) reaches this
	-- frame, its parent. A plain "1 / 2": the control's own text reads
	-- "Page 1/2".
	page.Pager = CreateFrame("Frame", nil, page, "PagingControlsCenteredTemplate")
	page.Pager:SetPoint("BOTTOM", page, "BOTTOM", 0, CHECK_SIZE)
	page.Pager.currentPageWithMaxText = "%d / %d"
	page.Pager.nextPageSound = SOUNDKIT.IG_ABILITY_PAGE_TURN
	page.Pager.prevPageSound = SOUNDKIT.IG_ABILITY_PAGE_TURN
	page.Pager:UpdateControls()
	page.Pager:Hide()
	function page:OnPageChanged()
		Draw()
	end

	-- The box and its label, centred together at the bottom; the box's click
	-- reaches over its label (SetHitRectInsets, the addon_elements skill's way).
	local check = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
	check.Text:SetText(L.ONE_STAR_WARNING_DONT_SHOW)
	local labelWidth = check.Text:GetStringWidth()
	check:SetHitRectInsets(0, -labelWidth, 0, 0)
	check:SetPoint("BOTTOMLEFT", page, "BOTTOM",
		-math.floor((CHECK_SIZE + CHECK_LABEL_X + labelWidth) / 2), 0)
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
--   * text "": the gold "WildGroups" is handed over as the first argument,
--     which Blizzard shows as it is (GameDialog.lua, the Default text setup);
--   * no icon (no showAlert or customAlertIcon), so the popup is Blizzard's
--     default 320 wide, as Save new filter's (Mainline/GameDialog.lua,
--     GetInitialWidth), and its text 290, our page's width;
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

--- Warn about `name`, a player in your group: open the popup on their page,
--- or add a last page to the open one. Nothing while "Warn about 1-star
--- players" or Player ratings is off, in combat, for a name that cannot be
--- keyed or read, for a player not rated 1 star, for one already listed, or
--- for one a closed popup listed since the last /reload.
function LFGF.ShowOneStarWarning(name)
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
	-- RED_FONT_COLOR is generated at load from the client's colour database,
	-- so it is read here, and a missing one leaves the name plain, as the
	-- chat line's does (core/recentparty.lua).
	local shown = LFGF.ShownName(key)
	if RED_FONT_COLOR then
		shown = RED_FONT_COLOR:WrapTextInColorCode(shown)
	end
	table.insert(entries, {
		key = key,
		text = L.ONE_STAR_WARNING_TEXT_FORMAT:format(shown),
		noteLine = LFGF.PlayerNoteLine(key),
	})
	-- A page arrives only while the setting is on, so the box is unticked,
	-- even one the settings page turned back on while it was ticked.
	page.DontShow:SetChecked(false)
	Layout()
	if openDialog then
		-- The frame may have grown: Blizzard lays the popup out again around
		-- it, as it does after showing one (StaticPopup_Show).
		openDialog:Resize()
	else
		LFGF.ShowPopup(LFGF.ONE_STAR_WARNING_POPUP, NORMAL_FONT_COLOR:WrapTextInColorCode(LFGF.TITLE),
			nil, nil, page)
	end
end
